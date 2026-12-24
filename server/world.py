"""Local development world. Only this process opens the character database."""

import argparse
import asyncio
import hashlib
import json
import math
import os
from pathlib import Path
import random
import re
import sqlite3
import time

PORT = 43861
SLOTS = 40
BAY_SIZE = 20
SPIRE = (4.8, -3.95)
FIRST_HIT = 53 / 60
SWING = 1.5
REFILL = 15
LUNAR_ORE_XP = 10
SCHEMA = """
CREATE TABLE IF NOT EXISTS characters (
    id INTEGER PRIMARY KEY, identity TEXT UNIQUE NOT NULL,
    x REAL NOT NULL, z REAL NOT NULL, yaw REAL NOT NULL DEFAULT 0,
    bay INTEGER NOT NULL DEFAULT 0, folded INTEGER NOT NULL DEFAULT 0,
    preferred INTEGER NOT NULL DEFAULT -1
);
CREATE TABLE IF NOT EXISTS inventory (
    owner INTEGER REFERENCES characters(id), slot INTEGER CHECK(slot BETWEEN 0 AND 39),
    item TEXT NOT NULL, amount INTEGER NOT NULL CHECK(amount > 0),
    PRIMARY KEY(owner, slot)
);
CREATE TABLE IF NOT EXISTS vein (
    id INTEGER PRIMARY KEY, remaining INTEGER NOT NULL, returns_at REAL NOT NULL
);
CREATE TABLE IF NOT EXISTS piles (
    id INTEGER PRIMARY KEY AUTOINCREMENT, x REAL NOT NULL, z REAL NOT NULL,
    amount INTEGER NOT NULL CHECK(amount > 0)
);
PRAGMA user_version=1;
"""


def mining_progress(xp):
    # Reaching level L costs (L² + 1) pieces beyond the previous level.
    # Only lifetime XP is stored, so level and progress cannot drift apart.
    level, start = 1, 0
    while True:
        target = start + 10 * ((level + 1) ** 2 + 1)
        if xp < target:
            return dict(xp=xp, level=level, start=start, target=target)
        level, start = level + 1, target


def coordinate(value):
    return type(value) in (float, int) and -15.5 <= value <= 15.5


def slot(value):
    return type(value) is int and 0 <= value < SLOTS


class Player:
    def __init__(self, row, writer):
        self.id, self.x, self.z, self.yaw, self.bay, folded, self.primary, self.mining_xp = row
        self.folded = bool(folded)
        self.slots = [0] * SLOTS
        self.writer = writer
        self.next_hit = None
        self.walk_until = 0
        self.last_move = time.monotonic()
        self.allowance = 0.35
        self.dirty = False

    def send(self, kind, **fields):
        packet = json.dumps(dict(type=kind, **fields), separators=(",", ":"))
        self.writer.write((packet + "\n").encode())

    def pack(self):
        return dict(slots=self.slots, primary=self.primary)

    def position(self):
        return dict(x=self.x, z=self.z, yaw=self.yaw)

    def add(self, amount):
        if self.primary < 0:
            first = self.bay * BAY_SIZE
            self.primary = next(i % SLOTS for i in range(first, first + SLOTS)
                                if self.slots[i % SLOTS] == 0)
        self.slots[self.primary] += amount

    def remove(self, src, amount):
        self.slots[src] -= amount
        if not self.slots[self.primary]:
            self.primary = next((i for i, n in enumerate(self.slots) if n), -1)

    def transfer(self, src, dst, one):
        if not slot(src) or not slot(dst) or src == dst or not self.slots[src]:
            return False
        n = 1 if one else self.slots[src]
        self.slots[src] -= n
        self.slots[dst] += n
        if self.primary == src and not self.slots[src]:
            self.primary = dst
        return True

    def move(self, msg, now):
        x, z, yaw = msg.get("x"), msg.get("z"), msg.get("yaw")
        if not coordinate(x) or not coordinate(z) or not coordinate(yaw):
            return False
        # Bound client-predicted movement, with a small allowance for uneven frames.
        self.allowance = min(1.2, self.allowance + (now - self.last_move) * 3.05)
        self.last_move = now
        distance = math.hypot(x - self.x, z - self.z)
        if distance > self.allowance:
            return False
        self.allowance -= distance
        if distance > 0.0001:
            self.next_hit = None
            self.walk_until = now + 0.12
        self.x, self.z, self.yaw = x, z, yaw
        self.dirty = True
        return True


class World:
    def __init__(self, path):
        self.db = sqlite3.connect(path)
        version = self.db.execute("PRAGMA user_version").fetchone()[0]
        if version not in (0, 1, 2):
            raise RuntimeError("Unrecognized world database version")
        if version:
            # Keep the previous session's state, including any uncheckpointed WAL pages.
            backup = sqlite3.connect(str(path) + ".bak")
            try:
                self.db.backup(backup)
            finally:
                backup.close()
        self.db.execute("PRAGMA foreign_keys=ON")
        self.db.execute("PRAGMA journal_mode=WAL")
        if version == 0:
            self.db.executescript(SCHEMA)
        if version < 2:
            # Existing stacks can include pickups, so every character starts at zero XP.
            self.db.executescript("""
                BEGIN;
                ALTER TABLE characters ADD COLUMN mining_xp INTEGER NOT NULL DEFAULT 0
                    CHECK(mining_xp >= 0);
                PRAGMA user_version=2;
                COMMIT;
            """)
        with self.db:
            self.db.execute("INSERT OR IGNORE INTO vein VALUES(1,?,0)", (random.randint(3, 5),))
        self.left, self.returns = self.db.execute("SELECT remaining,returns_at FROM vein WHERE id=1").fetchone()
        self.online = {}
        self.last_save = time.monotonic()

    def join(self, key, writer, pilot=None):
        if not isinstance(key, str) or not re.fullmatch("[0-9a-f]{64}", key):
            return None
        identity = hashlib.sha256(bytes.fromhex(key)).hexdigest()
        with self.db:
            # Reserve the test pilot number only when creating a brand-new character.
            # A number is never sufficient to load an existing character.
            preferred = pilot if type(pilot) is int and pilot in (1, 2) else None
            if self.db.execute("SELECT 1 FROM characters WHERE id=?", (preferred,)).fetchone():
                preferred = None
            first = self.db.execute("SELECT 1 FROM characters LIMIT 1").fetchone() is None
            start_left = preferred == 1 if preferred else first
            self.db.execute("INSERT OR IGNORE INTO characters(id,identity,x,z,yaw) VALUES(?,?,?,-0.5,?)",
                            (preferred, identity, 0.5 if start_left else 3.4, math.radians(7)))
            row = self.db.execute("SELECT id,x,z,yaw,bay,folded,preferred,mining_xp "
                                  "FROM characters WHERE identity=?",
                                  (identity,)).fetchone()
        if row[0] in self.online:
            return None
        p = Player(row, writer)
        for index, item, amount in self.db.execute("SELECT slot,item,amount FROM inventory WHERE owner=?", (p.id,)):
            if item != "lunar_ore":
                raise ValueError("Unsupported item in saved inventory")
            p.slots[index] = amount
        if (not any(p.slots) and p.primary != -1) or (any(p.slots) and
                (not slot(p.primary) or not p.slots[p.primary])):
            raise ValueError("Invalid saved stack")
        self.online[p.id] = p
        p.send("welcome", id=p.id, **p.position(), **p.pack(), bay=p.bay, folded=p.folded,
               available=self.left > 0, piles=self.piles(), mining=mining_progress(p.mining_xp))
        return p

    def leave(self, p):
        if self.online.pop(p.id, None):
            with self.db:
                self.checkpoint(p)

    def checkpoint(self, p, inventory=False):
        self.db.execute("UPDATE characters SET x=?,z=?,yaw=?,bay=?,folded=?,preferred=?,mining_xp=? WHERE id=?",
                        (p.x, p.z, p.yaw, p.bay, p.folded, p.primary, p.mining_xp, p.id))
        p.dirty = False
        if inventory:
            self.db.execute("DELETE FROM inventory WHERE owner=?", (p.id,))
            self.db.executemany("INSERT INTO inventory VALUES(?,?,'lunar_ore',?)",
                                [(p.id, i, n) for i, n in enumerate(p.slots) if n])

    def piles(self):
        return [dict(id=i, x=x, z=z, amount=n) for i, x, z, n in
                self.db.execute("SELECT id,x,z,amount FROM piles")]

    def broadcast(self, kind, **fields):
        for p in self.online.values():
            p.send(kind, **fields)

    def handle(self, p, msg, now):
        kind = msg.get("type")
        if kind == "move":
            if not p.move(msg, now):
                p.send("correct", **p.position())
        elif kind == "view":
            if type(msg.get("bay")) is int and msg["bay"] in (0, 1) and type(msg.get("folded")) is bool:
                p.bay, p.folded = msg["bay"], msg["folded"]
                with self.db:
                    self.checkpoint(p)
        elif kind == "mine":
            distance = math.hypot(p.x - SPIRE[0], p.z - SPIRE[1])
            if not self.left or not 1.0 <= distance <= 2.5:
                p.send("stop", available=self.left > 0)
            elif p.next_hit is None:
                p.next_hit = now + FIRST_HIT
        elif kind == "stop":
            p.next_hit = None
        elif kind in ("split", "move_stack"):
            with self.db:
                if p.transfer(msg.get("src"), msg.get("dst"), kind == "split"):
                    self.checkpoint(p, True)
            p.send("pack", **p.pack())
        elif kind == "drop":
            self.drop(p, msg)
        elif kind == "take":
            self.take(p, msg.get("id"))
        else:
            p.send("invalid")

    def drop(self, p, msg):
        src, x, z = msg.get("slot"), msg.get("x"), msg.get("z")
        if not slot(src) or not p.slots[src] or type(msg.get("all")) is not bool:
            return
        if not coordinate(x) or not coordinate(z) or math.hypot(x - p.x, z - p.z) > 1.05:
            return
        n = p.slots[src] if msg["all"] else 1
        with self.db:
            p.remove(src, n)
            self.checkpoint(p, True)
            nearby = next((a for a in self.piles() if math.hypot(a["x"] - x, a["z"] - z) < 0.45), None)
            if nearby:
                self.db.execute("UPDATE piles SET amount=amount+? WHERE id=?", (n, nearby["id"]))
            else:
                self.db.execute("INSERT INTO piles(x,z,amount) VALUES(?,?,?)", (x, z, n))
        self.notify_transfer(p, "dropped", n)

    def take(self, p, key):
        if type(key) is not int or not 0 < key < 2**63:
            return
        with self.db:
            row = self.db.execute("SELECT x,z,amount FROM piles WHERE id=?", (key,)).fetchone()
            if not row or math.hypot(p.x - row[0], p.z - row[1]) > 1.3:
                return
            self.db.execute("DELETE FROM piles WHERE id=?", (key,))
            p.add(row[2])
            self.checkpoint(p, True)
        self.notify_transfer(p, "taken", row[2])

    def notify_transfer(self, actor, kind, amount):
        # Update both sides of a transfer in one frame, without sharing a player's pack.
        piles = self.piles()
        actor.send(kind, **actor.pack(), amount=amount, piles=piles)
        for player in self.online.values():
            if player is not actor:
                player.send("piles", piles=piles)

    def tick(self, now, wall):
        if not self.left and wall >= self.returns:
            self.left, self.returns = random.randint(3, 5), 0
            with self.db:
                self.db.execute("UPDATE vein SET remaining=?, returns_at=0 WHERE id=1", (self.left,))
            self.broadcast("vein", available=True)
        for p in self.online.values():
            if p.next_hit is None or now < p.next_hit:
                continue
            with self.db:
                self.left -= 1
                p.add(1)
                p.mining_xp += LUNAR_ORE_XP
                self.checkpoint(p, True)
                if self.left == 0:
                    self.returns = wall + REFILL
                self.db.execute("UPDATE vein SET remaining=?, returns_at=? WHERE id=1",
                                (self.left, self.returns))
            p.send("strike", **p.pack(), available=self.left > 0, mining=mining_progress(p.mining_xp))
            p.next_hit += SWING
            if self.left == 0:
                for miner in self.online.values():
                    miner.next_hit = None
                self.broadcast("vein", available=False)
                break
        if now - self.last_save >= 1.0:
            with self.db:
                for p in self.online.values():
                    if p.dirty:
                        self.checkpoint(p)
            self.last_save = now

    def presence(self, now):
        people = [dict(id=p.id, **p.position(), action="Mine" if p.next_hit is not None
                       else "Walk" if p.walk_until > now else "RESET") for p in self.online.values()]
        self.broadcast("players", players=people)


async def serve(path, port, idle_seconds):
    async def client(reader, writer):
        player = None
        try:
            hello = json.loads(await asyncio.wait_for(reader.readline(), 5))
            if isinstance(hello, dict) and hello.get("type") == "join":
                player = world.join(hello.get("key"), writer, hello.get("pilot"))
            if player is None:
                writer.write(b'{"type":"denied"}\n')
                await writer.drain()
                return
            while True:
                line = await reader.readline()
                if not line:
                    break
                message = json.loads(line)
                if not isinstance(message, dict):
                    break
                world.handle(player, message, time.monotonic())
                await writer.drain()
        except (ValueError, asyncio.TimeoutError, ConnectionError):
            pass
        finally:
            if player is not None:
                world.leave(player)
            writer.close()

    try:
        server = await asyncio.start_server(client, "127.0.0.1", port, limit=4096, reuse_address=False, start_serving=False)
    except OSError as error:
        import errno
        if error.errno == errno.EADDRINUSE:
            return
        raise
    world = World(path)
    async with server:
        await server.start_serving()
        last_active = last_broadcast = time.monotonic()
        while True:
            now = time.monotonic()
            world.tick(now, time.time())
            if world.online:
                last_active = now
                if now - last_broadcast >= 0.05:
                    world.presence(now)
                    last_broadcast = now
            elif idle_seconds and now - last_active > idle_seconds:
                break
            await asyncio.sleep(0.01)
    world.db.close()


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--database", required=True, type=Path)
    parser.add_argument("--port", type=int, default=PORT)
    parser.add_argument("--idle", type=int, default=0)
    args = parser.parse_args()
    os.umask(0o077)
    args.database.parent.mkdir(parents=True, exist_ok=True)
    asyncio.run(serve(args.database, args.port, args.idle))

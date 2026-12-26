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
METEOR = (-6.5, -3.35)
# Permanent ids keep each deposit's depletion and refill state across restarts.
LUNAR_SITES = {1: SPIRE, 3: (4.9, -8.25), 4: (8.43, -6.09), 5: (11.9, -3.7), 6: (10.5, 0.61)}
IRON_SITES = {2: METEOR, 7: (-6.65, -7.5), 8: (-3.36, -9.6), 9: (-10.0, -10.5), 10: (-13.3, -9.35)}
LUNAR = "lunar_ore"
IRON = "meteoric_iron"
LUNAR_BAR = "lunar_bar"
IRON_BAR = "meteoric_iron_bar"
# Left and right conveyors, plus the open charging port between them.
DESKS = {1: (32.12, -76.13), 2: (36.08, -76.13), 3: (34.10, -76.13)}
BAR_SECONDS = 2.0
RECIPES = {
    LUNAR_BAR: dict(ore=LUNAR, cost=2, level=1, xp=15),
    IRON_BAR: dict(ore=IRON, cost=2, level=2, xp=25),
}
FIRST_HIT = 53 / 60
SWING = 1.5
BENCH = (48.0, -20.72)
STARTER = "lunar_pickaxe"
IMPACT = "impact_pickaxe"
PICKAXES = {
    STARTER: dict(level=1, seconds=SWING),
    IMPACT: dict(level=3, seconds=1.25, cost={LUNAR_BAR: 4, IRON_BAR: 3}, xp=25),
}
COUNTER = (-38.0, -34.90)
LOCKER = (-24.5, -37.90)
STORABLE = {LUNAR, IRON, LUNAR_BAR, IRON_BAR, IMPACT}
SHIPMENT = {LUNAR_BAR: 4, IRON_BAR: 2}
REWARD = 125
# Prices from the pilot's perspective. Equipment is never sold from the hand.
MARKET = {
    IMPACT: dict(buy=125, sell=100),
    LUNAR: dict(buy=5, sell=3),
    IRON: dict(buy=8, sell=5),
    LUNAR_BAR: dict(buy=12, sell=8),
    IRON_BAR: dict(buy=20, sell=14),
}
OPENING_STOCK = {IMPACT: 2, LUNAR: 12, IRON: 8, LUNAR_BAR: 6, IRON_BAR: 4}
REFILL = 15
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


class Vein:
    def __init__(self, vein_id, center, item, level, xp):
        self.id = vein_id
        self.center = center
        self.item = item
        self.level = level
        self.xp = xp
        self.left = 0
        self.returns = 0

    def state(self):
        return dict(vein=self.id, available=self.left > 0)


def skill_progress(xp):
    # Reaching level L costs 10 × (L² + 1) XP beyond the previous level.
    # Only lifetime XP is stored, so level and progress cannot drift apart.
    level, start = 1, 0
    while True:
        target = start + 10 * ((level + 1) ** 2 + 1)
        if xp < target:
            return dict(xp=xp, level=level, start=start, target=target)
        level, start = level + 1, target


def coordinate(value, minimum, maximum):
    return type(value) in (float, int) and minimum <= value <= maximum


def on_moon(x, z):
    # Match surface.gd with half a unit of clearance around the rim.
    return coordinate(x, -107.5, 125.5) and coordinate(z, -173.5, 113.5)


def slot(value):
    return type(value) is int and 0 <= value < SLOTS


class Player:
    def __init__(self, row, writer):
        (self.id, self.x, self.z, self.yaw, self.bay, folded, self.primary,
         self.mining_xp, self.refining_xp, self.fabrication_xp, self.equipped, self.credits) = row
        self.folded = bool(folded)
        self.slots = [0] * SLOTS
        self.items = [None] * SLOTS
        self.preferred = {}  # Each ore keeps its own receiving stack.
        self.vein = None
        self.writer = writer
        self.next_hit = None
        self.product = self.desk = self.next_bar = None
        self.walk_until = 0
        self.sprinting = False
        self.last_move = time.monotonic()
        self.allowance = 0.35
        self.dirty = False

    def send(self, kind, **fields):
        packet = json.dumps(dict(type=kind, **fields), separators=(",", ":"))
        self.writer.write((packet + "\n").encode())

    def pack(self):
        return dict(slots=self.slots, items=self.items, primary=self.primary)

    def position(self):
        return dict(x=self.x, z=self.z, yaw=self.yaw)

    def add(self, amount, item=LUNAR):
        if item == STARTER or (item in PICKAXES and amount != 1):
            return False
        # A pick always needs its own slot. Only ore and bars receive more
        # units in an existing stack.
        if item in PICKAXES or item not in self.preferred:
            if 0 not in self.slots:
                return False
            first = self.bay * BAY_SIZE
            dst = next(i % SLOTS for i in range(first, first + SLOTS) if not self.slots[i % SLOTS])
            self.items[dst] = item
            self.preferred[item] = dst
        self.primary = self.preferred[item]
        self.slots[self.primary] += amount
        return True

    def can_receive(self, item, amount):
        if item not in PICKAXES and item in self.preferred:
            return True
        return self.slots.count(0) >= (amount if item in PICKAXES else 1)

    def receive(self, item, amount):
        # Count identical tools together in storage, one per slot in the pack.
        stacks = amount if item in PICKAXES else 1
        for _ in range(stacks):
            if not self.add(amount // stacks, item):
                raise RuntimeError("Planned delivery has no slot")

    def remove(self, src, amount):
        self.slots[src] -= amount
        if self.slots[src]:
            return
        item, self.items[src] = self.items[src], None
        if self.preferred[item] == src:
            if item in self.items:
                self.preferred[item] = self.items.index(item)
            else:
                del self.preferred[item]
        if self.primary == src:
            self.primary = self.preferred.get(item, next(iter(self.preferred.values()), -1))

    def transfer(self, src, dst, one):
        if not slot(src) or not slot(dst) or src == dst or not self.slots[src]:
            return False
        item, other = self.items[src], self.items[dst]
        if item in PICKAXES and item == other:
            return False
        if other and other != item:
            if one:
                return False
            self.items[src], self.items[dst] = other, item
            self.slots[src], self.slots[dst] = self.slots[dst], self.slots[src]
            if self.preferred[other] == dst:
                self.preferred[other] = src
            if self.preferred[item] == src:
                self.preferred[item] = dst
            if self.primary in (src, dst):
                self.primary = dst if self.primary == src else src
        else:
            n = 1 if one else self.slots[src]
            self.items[dst] = item
            self.slots[dst] += n
            if self.slots[src] == n and self.preferred[item] == src:
                self.preferred[item] = dst
                if self.primary == src:
                    self.primary = dst
            self.remove(src, n)
        return True

    def stop_mining(self):
        self.vein = self.next_hit = None

    def stop_refining(self):
        self.product = self.desk = self.next_bar = None

    def inputs(self, costs, product=None, selected=None):
        # Plan across both bays before spending anything. Use small stacks
        # first so a full pack can reuse a slot emptied by the recipe.
        space = product is None or 0 in self.slots or (product not in PICKAXES and product in self.preferred)
        inputs = []
        for kind, need in costs.items():
            stacks = sorted((self.slots[i], i) for i, item in enumerate(self.items) if item == kind)
            if selected is not None:
                # A shop sale starts with the clicked stack or individual tool.
                stacks.sort(key=lambda stack: stack[1] != selected)
            for amount, index in stacks:
                take = min(need, amount)
                space = space or take == amount
                inputs.append((index, take))
                need -= take
                if need == 0:
                    break
            if need:
                return "materials", []
        return (None, inputs) if space else ("full", [])

    def bar_inputs(self, desk, product):
        if type(desk) is not int or desk not in DESKS or math.dist((self.x, self.z), DESKS[desk]) > 0.5:
            return "distance", []
        if not isinstance(product, str) or product not in RECIPES:
            return "recipe", []
        recipe = RECIPES[product]
        if skill_progress(self.refining_xp)["level"] < recipe["level"]:
            return "level", []
        reason, inputs = self.inputs({recipe["ore"]: recipe["cost"]}, product)
        return ("ore" if reason == "materials" else reason), inputs

    def pickaxe_inputs(self, product):
        if math.dist((self.x, self.z), BENCH) > 0.5:
            return "distance", []
        recipe = PICKAXES.get(product) if isinstance(product, str) else None
        if not recipe or "cost" not in recipe:
            return "recipe", []
        if skill_progress(self.mining_xp)["level"] < recipe["level"]:
            return "level", []
        return self.inputs(recipe["cost"], product)

    def convert(self, inputs, product):
        for index, amount in inputs:
            self.remove(index, amount)
        if not self.add(1, product):
            raise RuntimeError("Planned product has no slot")

    def move(self, msg, now):
        x, z, yaw = msg.get("x"), msg.get("z"), msg.get("yaw")
        if not on_moon(x, z) or not coordinate(yaw, -15.5, 15.5):
            return False
        # Bound client-predicted movement, with a small allowance for uneven frames.
        sprint = msg.get("sprint") is True
        speed = 6.1 if sprint else 3.05
        self.allowance = min(0.4 * speed, self.allowance + (now - self.last_move) * speed)
        self.last_move = now
        distance = math.hypot(x - self.x, z - self.z)
        if distance > self.allowance:
            return False
        self.allowance -= distance
        if distance > 0.0001:
            self.stop_mining()
            self.stop_refining()
            self.walk_until = now + 0.12
            self.sprinting = sprint
        self.x, self.z, self.yaw = x, z, yaw
        self.dirty = True
        return True


class World:
    def __init__(self, path):
        self.db = sqlite3.connect(path)
        version = self.db.execute("PRAGMA user_version").fetchone()[0]
        if version not in range(9):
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
        if version < 3:
            self.db.executescript("""
                BEGIN;
                ALTER TABLE piles ADD COLUMN item TEXT NOT NULL DEFAULT 'lunar_ore';
                ALTER TABLE inventory ADD COLUMN receiving INTEGER NOT NULL DEFAULT 0;
                UPDATE inventory SET receiving=1
                    WHERE slot=(SELECT preferred FROM characters WHERE id=inventory.owner);
                PRAGMA user_version=3;
                COMMIT;
            """)
        if version < 4:
            self.db.executescript("""
                BEGIN;
                ALTER TABLE characters ADD COLUMN refining_xp INTEGER NOT NULL DEFAULT 0
                    CHECK(refining_xp >= 0);
                PRAGMA user_version=4;
                COMMIT;
            """)
        if version < 5:
            # Existing pilots already wield the starter. Even a full pack can migrate.
            self.db.executescript("""
                BEGIN;
                ALTER TABLE characters ADD COLUMN equipped TEXT NOT NULL DEFAULT 'lunar_pickaxe';
                PRAGMA user_version=5;
                COMMIT;
            """)
        if version < 6:
            # A pilot may have picked up someone else's tools. Count new crafts only.
            self.db.executescript("""
                BEGIN;
                ALTER TABLE characters ADD COLUMN fabrication_xp INTEGER NOT NULL DEFAULT 0
                    CHECK(fabrication_xp >= 0);
                PRAGMA user_version=6;
                COMMIT;
            """)
        if version < 7:
            with self.db:
                self.db.execute("BEGIN")
                self.db.execute("ALTER TABLE characters ADD COLUMN credits INTEGER NOT NULL "
                                "DEFAULT 0 CHECK(credits >= 0)")
                self.db.execute("CREATE TABLE shop_stock (item TEXT PRIMARY KEY, "
                                "amount INTEGER NOT NULL CHECK(amount >= 0))")
                self.db.executemany("INSERT INTO shop_stock VALUES(?,?)", OPENING_STOCK.items())
                self.db.execute("PRAGMA user_version=7")
        if version < 8:
            self.db.executescript("""
                BEGIN;
                CREATE TABLE storage (
                    owner INTEGER NOT NULL REFERENCES characters(id),
                    item TEXT NOT NULL, amount INTEGER NOT NULL CHECK(amount > 0),
                    PRIMARY KEY(owner, item)
                );
                CREATE TABLE hoot_shipment (
                    owner INTEGER PRIMARY KEY REFERENCES characters(id),
                    status TEXT NOT NULL CHECK(status IN ('active', 'delivered'))
                );
                PRAGMA user_version=8;
                COMMIT;
            """)
        self.veins = {i: Vein(i, pos, LUNAR, 1, 10) for i, pos in LUNAR_SITES.items()}
        self.veins.update({i: Vein(i, pos, IRON, 2, 15) for i, pos in IRON_SITES.items()})
        with self.db:
            for v in self.veins.values():
                self.db.execute("INSERT OR IGNORE INTO vein VALUES(?,?,0)", (v.id, random.randint(3, 5)))
                v.left, v.returns = self.db.execute("SELECT remaining,returns_at FROM vein WHERE id=?",
                                                   (v.id,)).fetchone()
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
            row = self.db.execute("SELECT id,x,z,yaw,bay,folded,preferred,mining_xp,refining_xp,"
                                  "fabrication_xp,equipped,credits FROM characters WHERE identity=?",
                                  (identity,)).fetchone()
        if row[0] in self.online:
            return None
        p = Player(row, writer)
        if p.equipped not in PICKAXES:
            raise ValueError("Unknown equipped tool")
        for index, item, amount, receiving in self.db.execute(
                "SELECT slot,item,amount,receiving FROM inventory WHERE owner=?", (p.id,)):
            if item in PICKAXES:
                if amount != 1 or (item == STARTER and (p.equipped == STARTER or STARTER in p.items)):
                    raise ValueError("Invalid saved pickaxe")
            elif item not in (LUNAR, IRON) and item not in RECIPES:
                raise ValueError("Unsupported item in saved inventory")
            p.slots[index], p.items[index] = amount, item
            if receiving:
                p.preferred[item] = index
        if set(p.preferred) != set(p.items) - {None}:
            raise ValueError("Missing receiving stack")
        if (not any(p.slots) and p.primary != -1) or (any(p.slots) and
                p.primary not in p.preferred.values()):
            raise ValueError("Invalid saved stack")
        self.online[p.id] = p
        p.send("welcome", id=p.id, **p.position(), **p.pack(), bay=p.bay, folded=p.folded,
               veins=[v.state() for v in self.veins.values()], piles=self.piles(),
               mining=skill_progress(p.mining_xp), refining=skill_progress(p.refining_xp),
               fabrication=skill_progress(p.fabrication_xp),
               credits=p.credits, market=MARKET, stock=self.stock(),
               storage=self.storage(p), shipment=self.shipment(p),
               recipes=RECIPES, bar_seconds=BAR_SECONDS, pickaxes=PICKAXES, equipped=p.equipped)
        return p

    def leave(self, p):
        if self.online.pop(p.id, None):
            with self.db:
                self.checkpoint(p)

    def checkpoint(self, p, inventory=False):
        self.db.execute("UPDATE characters SET x=?,z=?,yaw=?,bay=?,folded=?,preferred=?,"
                        "mining_xp=?,refining_xp=?,fabrication_xp=?,equipped=?,credits=? WHERE id=?",
                        (p.x, p.z, p.yaw, p.bay, p.folded, p.primary, p.mining_xp, p.refining_xp,
                         p.fabrication_xp, p.equipped, p.credits, p.id))
        p.dirty = False
        if inventory:
            self.db.execute("DELETE FROM inventory WHERE owner=?", (p.id,))
            self.db.executemany("INSERT INTO inventory(owner,slot,item,amount,receiving) VALUES(?,?,?,?,?)",
                                [(p.id, i, p.items[i], n, p.preferred[p.items[i]] == i)
                                 for i, n in enumerate(p.slots) if n])

    def piles(self):
        return [dict(id=i, x=x, z=z, amount=n, item=item) for i, x, z, n, item in
                self.db.execute("SELECT id,x,z,amount,item FROM piles")]

    def broadcast(self, kind, **fields):
        for p in self.online.values():
            p.send(kind, **fields)

    def handle(self, p, msg, now):
        kind = msg.get("type")
        if kind == "move":
            if not p.move(msg, now):
                p.stop_refining()
                p.send("correct", **p.position())
        elif kind == "view":
            if type(msg.get("bay")) is int and msg["bay"] in (0, 1) and type(msg.get("folded")) is bool:
                p.bay, p.folded = msg["bay"], msg["folded"]
                with self.db:
                    self.checkpoint(p)
        elif kind == "mine":
            p.stop_refining()
            key = msg.get("vein", 1)
            vein = self.veins.get(key) if type(key) is int else None
            if not vein or not vein.left or not 1.0 <= math.dist((p.x, p.z), vein.center) <= 2.5:
                p.stop_mining()
                p.send("stop", **(vein.state() if vein else {}))
            elif skill_progress(p.mining_xp)["level"] < vein.level:
                p.stop_mining()
                p.send("stop", required=vein.level, **vein.state())
            elif p.vein is not vein:
                p.vein = vein
                p.next_hit = now + FIRST_HIT * (PICKAXES[p.equipped]["seconds"] / SWING)
        elif kind == "craft":
            product = msg.get("product")
            reason, inputs = p.pickaxe_inputs(product)
            if reason:
                p.send("craft_denied", reason=reason)
                return
            p.stop_mining()
            p.stop_refining()
            with self.db:
                p.convert(inputs, product)
                p.fabrication_xp += PICKAXES[product]["xp"]
                self.checkpoint(p, True)
            p.send("crafted", product=product, **p.pack(), fabrication=skill_progress(p.fabrication_xp))
        elif kind == "equip":
            self.equip(p, msg.get("slot"), msg.get("item"))
        elif kind == "trade":
            self.trade(p, msg.get("side"), msg.get("item"), msg.get("amount"), msg.get("slot"))
        elif kind == "storage":
            self.transfer_storage(p, msg.get("side"), msg.get("item"), msg.get("amount"), msg.get("slot"))
        elif kind == "shipment":
            self.handle_shipment(p, msg.get("action"))
        elif kind == "refine":
            desk, product = msg.get("desk"), msg.get("product")
            p.stop_mining()
            reason, _ = p.bar_inputs(desk, product)
            if reason:
                p.stop_refining()
                p.send("refine_stopped", reason=reason)
            elif (desk, product) != (p.desk, p.product):
                p.desk, p.product = desk, product
                p.next_bar = now + BAR_SECONDS
                p.send("refining", product=product)
        elif kind == "stop":
            p.stop_mining()
            p.stop_refining()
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

    def stock(self):
        return dict(self.db.execute("SELECT item,amount FROM shop_stock"))

    def storage(self, p):
        return dict(self.db.execute("SELECT item,amount FROM storage WHERE owner=?", (p.id,)))

    def transfer_storage(self, p, side, item, amount, selected):
        if abs(p.x - LOCKER[0]) > 1.2 or abs(p.z - LOCKER[1]) > 0.5:
            return p.send("storage_denied", reason="distance")
        if (side not in ("deposit", "withdraw") or not isinstance(item, str) or item not in STORABLE
                or type(amount) is not int or amount <= 0):
            return p.send("storage_denied", reason="item")
        count = self.storage(p).get(item, 0)
        if side == "deposit":
            if not slot(selected) or p.items[selected] != item or amount > p.slots[selected]:
                return p.send("storage_denied", reason="pack")
            count += amount
        else:
            if amount > count:
                return p.send("storage_denied", reason="stock", storage=self.storage(p))
            if not p.can_receive(item, amount):
                return p.send("storage_denied", reason="full")
            count -= amount
        with self.db:
            if side == "deposit":
                p.remove(selected, amount)
            else:
                p.receive(item, amount)
            if count:
                self.db.execute("INSERT OR REPLACE INTO storage VALUES(?,?,?)", (p.id, item, count))
            else:
                self.db.execute("DELETE FROM storage WHERE owner=? AND item=?", (p.id, item))
            self.checkpoint(p, True)
        p.send("stored", side=side, item=item, amount=amount, storage=self.storage(p), **p.pack())

    def at_counter(self, p):
        return abs(p.x - COUNTER[0]) <= 1.2 and abs(p.z - COUNTER[1]) <= 0.5

    def shipment(self, p):
        row = self.db.execute("SELECT status FROM hoot_shipment WHERE owner=?", (p.id,)).fetchone()
        return dict(status=row[0] if row else "offered", cost=SHIPMENT, reward=REWARD)

    def handle_shipment(self, p, action):
        job = self.shipment(p)
        if not self.at_counter(p):
            return p.send("shipment_denied", reason="distance", shipment=job)
        if action == "accept" and job["status"] == "offered":
            with self.db:
                self.db.execute("INSERT INTO hoot_shipment VALUES(?, 'active')", (p.id,))
                self.checkpoint(p)
        elif action == "deliver" and job["status"] == "active":
            reason, inputs = p.inputs(SHIPMENT)
            if reason:
                return p.send("shipment_denied", reason="materials", shipment=job)
            # A shipment leaves the outpost. It never enters shared shop stock.
            with self.db:
                self.db.execute("UPDATE hoot_shipment SET status='delivered' WHERE owner=?", (p.id,))
                for src, amount in inputs:
                    p.remove(src, amount)
                p.credits += REWARD
                self.checkpoint(p, True)
        else:
            return p.send("shipment_denied", reason="status", shipment=job)
        p.send("shipment", shipment=self.shipment(p), credits=p.credits, **p.pack())

    def trade(self, p, side, item, amount, selected=None):
        # The world processes one request at a time. Recheck stock and pack
        # here, since either may have changed since the pilot saw the quote.
        # Both visitors can trade side by side along the front of HOOT's counter.
        if not self.at_counter(p):
            return p.send("trade_denied", reason="distance")
        if (side not in ("buy", "sell") or not isinstance(item, str) or item not in MARKET
                or type(amount) is not int or amount <= 0):
            return p.send("trade_denied", reason="offer")
        total = MARKET[item][side] * amount
        if side == "buy":
            stock = self.stock()
            if amount > stock[item]:
                return p.send("trade_denied", reason="stock", stock=stock)
            if total > p.credits:
                return p.send("trade_denied", reason="credits")
            if not p.can_receive(item, amount):
                return p.send("trade_denied", reason="full")
        else:
            if selected is not None and (not slot(selected) or p.items[selected] != item):
                return p.send("trade_denied", reason="pack")
            reason, inputs = p.inputs({item: amount}, selected=selected)
            if reason:
                return p.send("trade_denied", reason="pack")

        with self.db:
            if side == "buy":
                p.receive(item, amount)
                p.credits -= total
            else:
                for index, count in inputs:
                    p.remove(index, count)
                p.credits += total
            self.db.execute("UPDATE shop_stock SET amount=amount+? WHERE item=?",
                            (amount if side == "sell" else -amount, item))
            self.checkpoint(p, True)
        stock = self.stock()
        p.send("traded", side=side, item=item, amount=amount, total=total, credits=p.credits,
               stock=stock, **p.pack())
        for other in self.online.values():
            if other is not p:
                other.send("stock", stock=stock)

    def equip(self, p, src, item):
        # Match both slot and identity. A repeated click cannot swap back.
        if (not slot(src) or p.items[src] != item or not isinstance(item, str) or item == p.equipped
                or item not in PICKAXES or skill_progress(p.mining_xp)["level"] < PICKAXES[item]["level"]):
            p.send("equip_denied", **p.pack(), equipped=p.equipped)
            return
        p.stop_mining()
        with self.db:
            # Removing one copy retains the receiving slot for any spares.
            was_primary = p.primary == src
            p.remove(src, 1)
            old, p.equipped = p.equipped, item
            p.items[src], p.slots[src] = old, 1
            if was_primary:
                p.primary = src
                p.preferred[old] = src
            else:
                p.preferred.setdefault(old, src)
            self.checkpoint(p, True)
        p.send("equipped", **p.pack(), equipped=p.equipped)

    def drop(self, p, msg):
        src, x, z = msg.get("slot"), msg.get("x"), msg.get("z")
        if not slot(src) or not p.slots[src] or type(msg.get("all")) is not bool:
            return
        if not on_moon(x, z) or math.hypot(x - p.x, z - p.z) > 1.05:
            return
        item = p.items[src]
        if item == STARTER:
            return
        n = p.slots[src] if msg["all"] else 1
        nearby = next((a for a in self.piles() if math.hypot(a["x"] - x, a["z"] - z) < 0.45), None)
        if nearby and (nearby["item"] != item or item in PICKAXES):
            p.send("blocked")
            return
        with self.db:
            p.remove(src, n)
            self.checkpoint(p, True)
            if nearby:
                self.db.execute("UPDATE piles SET amount=amount+? WHERE id=?", (n, nearby["id"]))
            else:
                self.db.execute("INSERT INTO piles(x,z,amount,item) VALUES(?,?,?,?)", (x, z, n, item))
        self.notify_transfer(p, "dropped", n, item)

    def take(self, p, key):
        if type(key) is not int or not 0 < key < 2**63:
            return
        with self.db:
            row = self.db.execute("SELECT x,z,amount,item FROM piles WHERE id=?", (key,)).fetchone()
            if not row or math.hypot(p.x - row[0], p.z - row[1]) > 1.3:
                return
            if not p.add(row[2], row[3]):
                p.send("full")
                return
            self.db.execute("DELETE FROM piles WHERE id=?", (key,))
            self.checkpoint(p, True)
        self.notify_transfer(p, "taken", row[2], row[3])

    def notify_transfer(self, actor, kind, amount, item):
        # Update both sides of a transfer in one frame, without sharing a player's pack.
        piles = self.piles()
        actor.send(kind, **actor.pack(), item=item, amount=amount, piles=piles)
        for player in self.online.values():
            if player is not actor:
                player.send("piles", piles=piles)

    def finish_bar(self, p, now):
        # No reservation on start. A stop or disconnect leaves raw ore intact.
        product = p.product
        reason, inputs = p.bar_inputs(p.desk, product)
        if reason:
            p.stop_refining()
            p.send("refine_stopped", reason=reason)
            return
        with self.db:
            p.convert(inputs, product)
            p.refining_xp += RECIPES[product]["xp"]
            self.checkpoint(p, True)
        reason, _ = p.bar_inputs(p.desk, product)
        if reason:
            p.stop_refining()
        else:
            p.next_bar = now + BAR_SECONDS
        p.send("bar", product=product, **p.pack(), refining=skill_progress(p.refining_xp), reason=reason)

    def tick(self, now, wall):
        for vein in self.veins.values():
            if not vein.left and wall >= vein.returns:
                vein.left, vein.returns = random.randint(3, 5), 0
                with self.db:
                    self.db.execute("UPDATE vein SET remaining=?, returns_at=0 WHERE id=?", (vein.left, vein.id))
                self.broadcast("vein", **vein.state())
        for p in self.online.values():
            if p.next_bar is not None and now >= p.next_bar:
                self.finish_bar(p, now)
            if p.next_hit is None or now < p.next_hit:
                continue
            vein = p.vein
            with self.db:
                if not p.add(1, vein.item):
                    p.stop_mining()
                    p.send("full", **vein.state())
                    continue
                vein.left -= 1
                p.mining_xp += vein.xp
                self.checkpoint(p, True)
                if vein.left == 0:
                    vein.returns = wall + REFILL
                self.db.execute("UPDATE vein SET remaining=?, returns_at=? WHERE id=?",
                                (vein.left, vein.returns, vein.id))
            p.send("strike", **p.pack(), **vein.state(), mining=skill_progress(p.mining_xp))
            p.next_hit += PICKAXES[p.equipped]["seconds"]
            if vein.left == 0:
                for miner in self.online.values():
                    if miner.vein is vein:
                        miner.stop_mining()
                self.broadcast("vein", **vein.state())
        if now - self.last_save >= 1.0:
            with self.db:
                for p in self.online.values():
                    if p.dirty:
                        self.checkpoint(p)
            self.last_save = now

    def presence(self, now):
        people = [dict(id=p.id, **p.position(), equipped=p.equipped, action="Mine" if p.next_hit is not None
                       else "Refine" if p.next_bar is not None
                       else ("Sprint" if p.sprinting else "Walk") if p.walk_until > now else "RESET")
                  for p in self.online.values()]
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

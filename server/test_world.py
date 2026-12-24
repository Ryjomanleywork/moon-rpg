"""Run with python3 -B -m unittest discover -s server."""

import json
from pathlib import Path
import sqlite3
import tempfile
import time
import unittest

from world import FIRST_HIT, REFILL, SPIRE, SWING, World


class Inbox:
    def __init__(self):
        self.messages = []

    def write(self, data):
        self.messages.append(json.loads(data))


class WorldTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.path = Path(self.tmp.name) / "test.sqlite3"
        self.world = World(self.path)
        self.addCleanup(lambda: self.world.db.close())
        self.a = self.world.join("a" * 64, Inbox())
        self.b = self.world.join("b" * 64, Inbox())
        self.now = time.monotonic()
        self.wall = time.time()

    def act(self, player, kind, **fields):
        self.world.handle(player, dict(type=kind, **fields), self.now)

    def advance(self, delta):
        self.now += delta
        self.wall += delta
        self.world.tick(self.now, self.wall)

    def restart(self):
        self.world.db.close()
        self.world = World(self.path)
        self.b = self.world.join("b" * 64, Inbox())
        self.a = self.world.join("a" * 64, Inbox())

    def test_shared_last_piece_and_refill(self):
        initial = self.world.left = 3  # Two miners will compete for exactly one final piece.
        for player in (self.a, self.b):
            player.x, player.z = SPIRE[0] - 1.8, SPIRE[1]
            self.act(player, "mine")
            self.act(player, "mine")
        self.advance(FIRST_HIT - 0.1)
        self.assertEqual(self.world.left, initial)
        self.advance(0.2)
        self.assertEqual(self.world.left, initial - 2)
        self.advance(SWING)
        self.advance(SWING)
        self.assertEqual(self.world.left, 0)
        self.assertEqual(sum(self.a.slots + self.b.slots), initial)
        for p in (self.a, self.b):
            self.assertIsNone(p.next_hit)
            self.assertEqual(p.writer.messages[-1], {"type": "vein", "available": False})
        self.restart()
        self.assertEqual(sum(self.a.slots + self.b.slots), initial)
        self.assertFalse(self.a.writer.messages[0]["available"])
        self.advance(REFILL)
        self.assertIn(self.world.left, (3, 4, 5))
        self.assertEqual(self.b.writer.messages[-1], {"type": "vein", "available": True})

    def test_saved_layout_and_pile_claimed_once(self):
        self.b.x = -1.5  # Put both pilots in reach of the drop.
        self.world.checkpoint(self.b)
        self.a.add(6)
        self.act(self.a, "split", src=0, dst=39)
        self.act(self.a, "move_stack", src=0, dst=12)
        self.act(self.a, "view", bay=1, folded=True)
        self.act(self.a, "drop", slot=12, all=False, x=-0.45, z=-0.5)
        self.act(self.a, "drop", slot=12, all=False, x=-0.45, z=-0.5)
        self.restart()
        backup = sqlite3.connect(str(self.path) + ".bak")
        try:
            self.assertEqual(backup.execute("SELECT SUM(amount) FROM inventory").fetchone(), (4,))
        finally:
            backup.close()
        self.assertEqual((self.a.primary, self.a.bay, self.a.folded), (12, 1, True))
        self.assertEqual((self.a.slots[12], self.a.slots[39]), (3, 1))
        self.assertEqual(sum(self.b.slots), 0)
        pile, = self.world.piles()
        self.assertEqual(pile["amount"], 2)
        self.act(self.b, "take", id=pile["id"])
        self.act(self.a, "take", id=pile["id"])
        self.act(self.b, "take", id=pile["id"])
        self.restart()
        self.assertEqual((sum(self.a.slots), sum(self.b.slots)), (4, 2))
        self.assertEqual(self.world.piles(), [])
        self.act(self.a, "drop", slot=12, all=True, x=0.5, z=0)
        self.assertEqual(self.a.primary, 39)

    def test_identity_validation_and_cancel(self):
        self.assertIsNone(self.world.join("a" * 64, Inbox()))
        self.assertIsNone(self.world.join("", Inbox()))
        self.act(self.a, "save", slots=[100] * 40)
        self.act(self.a, "strike", amount=50)
        self.act(self.a, "move", x=4.8, z=-2, yaw=0)
        self.assertEqual(self.a.writer.messages[-1]["type"], "correct")
        self.act(self.a, "mine")
        self.assertIsNone(self.a.next_hit)
        self.a.x, self.a.z = 4.8, -2
        self.act(self.a, "mine")
        self.act(self.a, "stop")
        self.advance(2)
        self.assertEqual(sum(self.a.slots), 0)
        self.a.add(1)
        self.act(self.a, "split", src=0, dst=-1)
        self.act(self.a, "drop", slot=0, all=True, x=-1.5, z=-0.5)
        self.assertEqual(self.a.slots[0], 1)
        self.act(self.a, "drop", slot=0, all=True, x=4.8, z=-2)
        self.act(self.b, "take", id=self.world.piles()[0]["id"])
        self.assertEqual(sum(self.b.slots), 0)

    def test_second_window_opens_first(self):
        world = World(Path(self.tmp.name) / "fresh.sqlite3")
        self.addCleanup(world.db.close)
        b = world.join("b" * 64, Inbox(), 2)
        a = world.join("a" * 64, Inbox(), 1)
        self.assertEqual((a.id, b.id), (1, 2))
        self.assertNotEqual(a.x, b.x)
        world.leave(b)
        other = world.join("c" * 64, Inbox(), 2)
        self.assertNotEqual(other.id, b.id)
        self.assertEqual(world.join("b" * 64, Inbox(), 1).id, b.id)

    def test_checkpoint_and_disconnect(self):
        self.advance(1)
        self.act(self.a, "move", x=1.2, z=-0.3, yaw=0.7)
        self.advance(1.1)
        with sqlite3.connect(self.path) as db:
            self.assertEqual(db.execute("SELECT x,z,yaw FROM characters WHERE id=?",
                                        (self.a.id,)).fetchone(), (1.2, -0.3, 0.7))
        self.act(self.b, "move", x=3.1, z=-0.2, yaw=-0.2)
        self.world.leave(self.b)
        self.world.presence(self.now)
        self.assertEqual(len(self.a.writer.messages[-1]["players"]), 1)
        self.restart()
        self.assertEqual(self.b.position(), dict(x=3.1, z=-0.2, yaw=-0.2))
        self.assertEqual(self.a.position(), dict(x=1.2, z=-0.3, yaw=0.7))

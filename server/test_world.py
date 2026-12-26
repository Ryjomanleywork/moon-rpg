"""Run with python3 -B -m unittest discover -s server."""

import json
from pathlib import Path
import sqlite3
import tempfile
import time
import unittest

from world import (BAR_SECONDS, BENCH, COUNTER, LOCKER, DESKS, FIRST_HIT, IMPACT, IRON, IRON_BAR, LUNAR, LUNAR_BAR,
                   MARKET, METEOR, OPENING_STOCK, REFILL, SCHEMA, SPIRE, STARTER, SWING, World, skill_progress)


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

    def test_level_thresholds(self):
        for level, start, target in [(1, 0, 50), (2, 50, 150), (3, 150, 320),
                                     (4, 320, 580), (5, 580, 950)]:
            for xp in (start, target - 1):
                self.assertEqual(skill_progress(xp),
                                 dict(level=level, xp=xp, start=start, target=target))

    def test_upgrade_keeps_existing_ore_and_position(self):
        path = Path(self.tmp.name) / "old.sqlite3"
        old = sqlite3.connect(path)
        old.executescript(SCHEMA)
        identity, = self.world.db.execute("SELECT identity FROM characters WHERE id=?", (self.a.id,)).fetchone()
        with old:
            old.execute("INSERT INTO characters VALUES(1,?,3,-4,0.5,1,1,39)", (identity,))
            old.execute("INSERT INTO inventory VALUES(1,39,'lunar_ore',17)")
            old.execute("INSERT INTO piles(x,z,amount) VALUES(3,-3.5,4)")
        old.close()
        upgraded = World(path)
        self.addCleanup(upgraded.db.close)
        pilot = upgraded.join("a" * 64, Inbox())
        self.assertEqual((pilot.x, pilot.z, pilot.yaw), (3, -4, 0.5))
        self.assertEqual((pilot.bay, pilot.folded, pilot.primary, pilot.slots[39]), (1, True, 39, 17))
        self.assertEqual(pilot.preferred, {LUNAR: 39})
        self.assertEqual(upgraded.piles(), [dict(id=1, x=3, z=-3.5, amount=4, item=LUNAR)])
        self.assertEqual(pilot.writer.messages[0]["mining"], skill_progress(0))
        self.assertEqual(pilot.writer.messages[0]["refining"], skill_progress(0))
        self.assertEqual(pilot.writer.messages[0]["fabrication"], skill_progress(0))
        self.assertEqual(pilot.equipped, STARTER)
        self.assertEqual(upgraded.db.execute("PRAGMA user_version").fetchone(), (8,))
        self.assertEqual(pilot.credits, 0)
        self.assertEqual(upgraded.stock(), OPENING_STOCK)

    def test_depot_is_private_and_keeps_spares_separate_on_withdrawal(self):
        a = self.a
        a.add(23, LUNAR)
        a.add(1, IMPACT)
        a.add(1, IMPACT)
        self.act(a, "storage", side="deposit", item=LUNAR, amount=7, slot=0)
        self.assertEqual(self.world.storage(a), {})
        a.x, a.z = LOCKER
        for n in [-2, 0, True, 24, 1.5]:
            self.act(a, "storage", side="deposit", item=LUNAR, amount=n, slot=0)
        self.assertEqual(a.slots[0], 23)
        for index, item, count in [(0, LUNAR, 7), (1, IMPACT, 1), (2, IMPACT, 1)]:
            self.act(a, "storage", side="deposit", item=item, slot=index, amount=count)
        self.assertEqual(a.slots[:3], [16, 0, 0])
        self.restart()
        self.assertEqual(self.a.writer.messages[0]["storage"], {LUNAR: 7, IMPACT: 2})
        self.b.x, self.b.z = LOCKER
        self.act(self.b, "storage", side="withdraw", item=IMPACT, amount=1, owner=self.a.id)
        self.assertEqual(self.world.storage(self.b), {})
        self.assertNotIn(IMPACT, self.b.items)
        for item, n in [(IMPACT, 2), (LUNAR, 7)]:
            self.act(self.a, "storage", side="withdraw", item=item, amount=n)
        self.restart()
        self.assertEqual(self.a.slots[:3], [23, 1, 1])
        self.assertEqual(self.world.storage(self.a), {})

    def test_depot_protects_starter_and_does_not_lose_cargo_on_full_pack(self):
        a = self.a
        a.x, a.z = LOCKER
        a.mining_xp = 150
        a.add(1, IMPACT)
        self.act(a, "equip", item=IMPACT, slot=0)
        for item in (STARTER, IMPACT):
            self.act(a, "storage", side="deposit", item=item, amount=1, slot=0)
        self.assertEqual(self.world.storage(a), {})
        self.assertEqual((a.equipped, a.items[0]), (IMPACT, STARTER))
        a.add(2, IRON)
        self.act(a, "storage", side="deposit", item=IRON, amount=2, slot=1)
        for _ in range(39):
            self.assertTrue(a.add(1, IMPACT))
        self.act(a, "storage", side="withdraw", item=IRON, amount=2)
        self.assertEqual(a.writer.messages[-1]["reason"], "full")
        self.assertEqual(self.world.storage(a), {IRON: 2})

    def test_hoot_shipment_across_bays_pays_once_per_pilot(self):
        a = self.a
        self.act(a, "shipment", action="accept")
        self.assertEqual(self.world.shipment(a)["status"], "offered")
        a.x, a.z = COUNTER
        self.act(a, "shipment", action="deliver")
        self.assertEqual(a.writer.messages[-1]["reason"], "status")
        self.act(a, "shipment", action="accept")
        self.restart()
        a = self.a
        self.assertEqual(a.writer.messages[0]["shipment"]["status"], "active")
        a.add(9, LUNAR_BAR)
        a.transfer(0, 23, True)
        a.add(1, IRON_BAR)
        self.act(a, "shipment", action="deliver")
        self.assertEqual((a.credits, sum(a.slots)), (0, 10))
        a.add(4, IRON_BAR)
        a.x, a.z = LOCKER
        self.act(a, "shipment", action="deliver")
        self.assertEqual(a.credits, 0)
        a.x, a.z = COUNTER
        self.act(a, "shipment", action="deliver", reward=9000)
        self.assertEqual(a.slots[23], 0)
        self.restart()
        self.act(self.a, "shipment", action="accept")
        self.act(self.a, "shipment", action="deliver")
        self.assertEqual((self.a.credits, sum(self.a.slots)), (125, 8))
        self.assertEqual(self.world.shipment(self.a)["status"], "delivered")
        self.assertEqual(self.world.shipment(self.b)["status"], "offered")
        self.assertEqual(self.world.stock(), OPENING_STOCK)

    def test_sell_spare_and_buy_back_after_restart(self):
        a = self.a
        a.x, a.z = COUNTER
        a.mining_xp = 150
        a.fabrication_xp = 50
        a.add(1, IMPACT)
        self.act(a, "equip", slot=0, item=IMPACT)
        a.bay = 1
        a.add(1, IMPACT)
        a.add(5, IRON)
        a.transfer(21, 4, True)
        self.act(a, "trade", side="sell", item=IMPACT, amount=1, price=9999, credits=777)
        self.assertEqual((a.credits, a.equipped, a.items[0], a.items[20]), (100, IMPACT, STARTER, None))
        self.assertEqual(a.writer.messages[-1]["total"], 100)
        self.assertEqual(self.b.writer.messages[-1], dict(type="stock", stock=self.world.stock()))
        self.assertEqual(self.world.stock()[IMPACT], 3)
        for item in (IMPACT, STARTER):
            self.act(a, "trade", side="sell", item=item, amount=1)
            self.assertEqual(a.writer.messages[-1]["type"], "trade_denied")
        self.act(a, "trade", side="buy", item=IMPACT, amount=1, price=0)
        self.assertEqual(a.writer.messages[-1]["reason"], "credits")
        self.act(a, "trade", side="sell", item=IRON, amount=5)
        self.restart()
        self.assertEqual(self.a.writer.messages[0]["credits"], 125)
        self.assertEqual(self.a.writer.messages[0]["stock"][IRON], OPENING_STOCK[IRON] + 5)
        self.act(self.a, "trade", side="buy", item=IMPACT, amount=1)
        self.restart()
        self.assertEqual((self.a.credits, self.a.equipped, self.a.items[0]), (0, IMPACT, STARTER))
        self.assertEqual(self.a.items[20], IMPACT)
        self.assertEqual((self.a.fabrication_xp, self.b.credits), (50, 0))
        self.assertEqual(self.world.stock()[IMPACT], 2)

    def test_trader_rechecks_distance_inventory_and_requests(self):
        p = self.a
        p.add(2, LUNAR)
        self.act(p, "trade", side="sell", item=LUNAR, amount=1, x=COUNTER[0], z=COUNTER[1])
        self.assertEqual(p.writer.messages[-1]["reason"], "distance")
        p.x, p.z = COUNTER
        for amount in (True, 0, -1, 1.5, "1", 3, 2**85):
            self.act(p, "trade", side="sell", item=LUNAR, amount=amount)
            self.assertEqual(p.writer.messages[-1]["type"], "trade_denied")
        for item in (None, [], "xyz", STARTER):
            self.act(p, "trade", side="buy", item=item, amount=1)
            self.assertEqual(p.writer.messages[-1]["reason"], "offer")
        self.assertEqual((p.credits, p.slots[0], self.world.stock()), (0, 2, OPENING_STOCK))

    def test_sale_starts_with_clicked_slot_and_rejects_stale_selections(self):
        p = self.a
        p.x, p.z = COUNTER
        p.add(1, IMPACT)
        p.add(1, IMPACT)
        p.add(8, IRON)
        p.transfer(2, 21, True)
        for index in (False, -1, 40, 21):
            self.act(p, "trade", side="sell", item=IMPACT, amount=1, slot=index)
            self.assertEqual(p.writer.messages[-1]["type"], "trade_denied")
        self.act(p, "trade", side="sell", item=IMPACT, amount=1, slot=1)
        self.act(p, "trade", side="sell", item=IMPACT, amount=1, slot=1)
        self.assertEqual((p.credits, p.items[0], p.items[1]), (100, IMPACT, None))
        self.act(p, "trade", side="sell", item=IRON, amount=5, slot=2)
        self.assertEqual((p.slots[2], p.slots[21]), (2, 1))
        self.act(p, "trade", side="sell", item=IRON, amount=3, slot=21)
        self.restart()
        self.assertEqual((self.a.credits, self.a.items[0], sum(self.a.slots)), (140, IMPACT, 1))

    def test_trader_shared_last_stock_and_full_pack(self):
        for p in (self.a, self.b):
            p.x, p.z = COUNTER
            p.credits = 1000
        a, b = self.a, self.b
        a.add(39, LUNAR)
        for i in range(1, 39):
            a.transfer(0, i, True)
        self.act(a, "trade", side="buy", item=IMPACT, amount=2)
        self.assertEqual(a.writer.messages[-1]["reason"], "full")
        self.assertEqual((a.credits, self.world.stock()[IMPACT]), (1000, 2))
        self.act(b, "trade", side="buy", item=IMPACT, amount=2)
        self.assertEqual((b.credits, b.items[:2], b.slots[:2]), (750, [IMPACT, IMPACT], [1, 1]))
        self.act(a, "trade", side="buy", item=IMPACT, amount=1)
        self.assertEqual(a.writer.messages[-1]["reason"], "stock")
        a.add(1, IRON)
        self.act(a, "trade", side="buy", item=IRON_BAR, amount=1)
        self.assertEqual(a.writer.messages[-1]["reason"], "full")
        self.act(a, "trade", side="buy", item=IRON, amount=2)
        self.assertEqual((a.credits, a.slots[39]), (1000 - 2 * MARKET[IRON]["buy"], 3))
        self.restart()
        self.assertEqual(self.world.stock()[IMPACT], 0)
        self.assertEqual(self.b.items.count(IMPACT), 2)

    def test_fabrication_rewards_only_the_crafter_and_survives_restart(self):
        a, b = self.a, self.b
        a.x, a.z = b.x, b.z = BENCH
        a.mining_xp, a.refining_xp = 150, 75
        a.add(8, LUNAR_BAR)
        a.add(6, IRON_BAR)
        self.assertEqual(a.writer.messages[0]["pickaxes"][IMPACT]["xp"], 25)
        self.act(a, "craft", product=IMPACT, xp=999, fabrication_xp=999)
        self.assertEqual(a.writer.messages[-1]["fabrication"], skill_progress(25))
        self.act(a, "equip", slot=2, item=IMPACT)
        self.act(a, "craft", product=IMPACT)
        self.assertEqual(a.writer.messages[-1]["fabrication"], skill_progress(50))
        self.assertFalse(any("fabrication" in m for m in b.writer.messages[1:]))
        self.restart()
        self.assertEqual(self.a.writer.messages[0]["fabrication"], dict(level=2, xp=50, start=50, target=150))
        self.assertEqual((self.a.mining_xp, self.a.refining_xp), (150, 75))
        self.assertEqual((self.a.equipped, self.a.items.count(IMPACT)), (IMPACT, 1))
        self.assertEqual(sum(self.a.slots), 2)
        self.b.x, self.b.z = BENCH
        self.act(self.a, "drop", slot=self.a.items.index(IMPACT), all=True, x=self.a.x, z=self.a.z)
        self.act(self.b, "take", id=self.world.piles()[0]["id"])
        self.assertIn(IMPACT, self.b.items)
        self.assertEqual((self.a.fabrication_xp, self.b.fabrication_xp), (50, 0))

    def test_craft_then_swap_picks_across_restarts(self):
        a = self.a
        a.mining_xp = 150
        a.x, a.z = BENCH
        a.add(8, LUNAR_BAR)
        a.add(6, IRON_BAR)
        a.transfer(0, 35, True)
        a.transfer(1, 32, True)
        a.bay = 1
        self.act(a, "craft", product=IMPACT, cost={})
        self.assertEqual((a.equipped, a.items[20], a.slots[:2]), (STARTER, IMPACT, [4, 3]))
        self.assertEqual(sum(a.slots), 8)
        self.act(a, "move_stack", src=20, dst=0)
        self.restart()
        self.assertEqual(self.a.items[0], IMPACT)
        self.act(self.a, "equip", slot=0, item=IMPACT)
        self.act(self.a, "equip", slot=0, item=IMPACT)
        self.assertEqual(self.a.writer.messages[-1]["type"], "equip_denied")
        self.act(self.a, "drop", slot=0, all=True, x=a.x, z=a.z)
        self.assertFalse(self.world.piles())
        self.act(self.a, "craft", product=IMPACT)
        self.assertEqual(self.a.writer.messages[-1]["type"], "crafted")
        self.restart()
        self.assertEqual((self.a.equipped, self.a.items[0]), (IMPACT, STARTER))
        self.assertEqual(self.b.equipped, STARTER)
        self.assertEqual(self.a.items.count(IMPACT), 1)
        self.assertEqual(sum(self.a.slots), 2)
        self.world.presence(self.now)
        other = next(p for p in self.b.writer.messages[-1]["players"] if p["id"] == self.a.id)
        self.assertEqual(other["equipped"], IMPACT)
        self.assertNotIn("items", other)
        self.a.x, self.a.z = SPIRE[0] - 1.8, SPIRE[1]
        self.act(self.a, "mine")
        self.advance(FIRST_HIT / 1.2 - 0.01)
        self.assertEqual(self.a.mining_xp, 150)
        self.advance(0.02)
        self.assertEqual(self.a.mining_xp, 160)
        self.advance(1.23)
        self.assertEqual(self.a.mining_xp, 160)
        self.advance(0.02)
        self.assertEqual(self.a.mining_xp, 170)
        self.act(self.a, "equip", slot=0, item=STARTER)
        self.assertIsNone(self.a.next_hit)
        self.assertEqual((self.a.equipped, self.a.items[0]), (STARTER, IMPACT))
        self.act(self.a, "mine", seconds=0.1, equipped=IMPACT)
        self.assertAlmostEqual(self.a.next_hit, self.now + FIRST_HIT)

    def test_spares_never_merge_or_replace_an_equipped_pick(self):
        a = self.a
        a.x, a.z = BENCH
        a.mining_xp = 150
        a.add(12, LUNAR_BAR)
        a.add(9, IRON_BAR)
        self.act(a, "craft", product=IMPACT)
        self.act(a, "craft", product=IMPACT)
        self.assertEqual(a.items[2:4], [IMPACT, IMPACT])
        self.assertFalse(a.transfer(2, 3, False))
        self.assertFalse(a.transfer(3, 2, True))
        self.assertTrue(a.transfer(3, 30, False))
        self.act(a, "equip", slot=2, item=IMPACT)
        self.act(a, "craft", product=IMPACT)
        self.assertEqual((a.equipped, a.items.count(IMPACT)), (IMPACT, 2))
        self.act(a, "craft", product=IMPACT)
        self.assertEqual(a.writer.messages[-1]["reason"], "materials")
        self.act(a, "equip", slot=2, item=STARTER)
        self.restart()
        self.assertEqual(self.a.equipped, STARTER)
        self.assertEqual([i for i, item in enumerate(self.a.items) if item == IMPACT], [0, 2, 30])
        self.assertEqual(sum(self.a.slots), 3)
        self.act(self.a, "equip", slot=0, item=IMPACT)
        self.restart()
        self.assertEqual((self.a.equipped, self.a.items[0], self.a.items.count(IMPACT)), (IMPACT, STARTER, 2))

    def test_dropped_picks_are_individual_and_can_change_hands(self):
        a = self.a
        a.x, a.z = self.b.x, self.b.z
        a.add(1, IMPACT)
        a.add(1, IMPACT)
        self.act(a, "drop", slot=0, all=False, x=a.x, z=a.z)
        self.act(a, "drop", slot=1, all=True, x=a.x, z=a.z)
        self.assertEqual((a.writer.messages[-1]["type"], a.items[1]), ("blocked", IMPACT))
        self.act(a, "drop", slot=1, all=True, x=a.x + 0.8, z=a.z)
        self.restart()
        one, two = self.world.piles()
        self.assertEqual((one["amount"], two["amount"]), (1, 1))
        self.act(self.b, "take", id=one["id"])
        self.act(self.a, "take", id=one["id"])
        self.assertEqual(self.a.items.count(IMPACT), 0)
        self.act(self.b, "equip", slot=0, item=IMPACT)
        self.assertEqual((self.b.equipped, self.b.items[0]), (STARTER, IMPACT))
        self.act(self.b, "take", id=two["id"])
        self.assertEqual(self.b.items[:2], [IMPACT, IMPACT])
        self.assertFalse(self.world.piles())
        self.b.mining_xp = 150
        self.act(self.b, "equip", slot=1, item=IMPACT)
        self.restart()
        self.assertEqual((self.b.equipped, self.b.items[:2]), (IMPACT, [IMPACT, STARTER]))

    def test_craft_rejections_and_reusing_a_slot_in_a_full_pack(self):
        a = self.a
        a.add(5, LUNAR_BAR)
        a.add(2, IRON_BAR)
        a.x, a.z = DESKS[3]
        self.act(a, "craft", product=IMPACT)
        self.assertEqual(a.writer.messages[-1]["reason"], "distance")
        a.x, a.z = BENCH
        a.mining_xp = 149
        self.act(a, "craft", product=IMPACT, level=99)
        self.assertEqual(a.writer.messages[-1]["reason"], "level")
        a.mining_xp = 150
        self.act(a, "craft", product=IMPACT)
        self.assertEqual(a.writer.messages[-1]["reason"], "materials")
        self.act(a, "craft", product=[])
        self.act(a, "craft", product=STARTER)
        self.act(a, "equip", slot=0, item=IMPACT)
        self.assertEqual((a.slots[:2], a.equipped), ([5, 2], STARTER))
        a.add(2, IRON_BAR)
        a.add(37, LUNAR)
        a.add(1, IMPACT)
        for i in range(4, 40):
            a.transfer(2, i, True)
        self.assertFalse(a.add(1, IMPACT))
        self.act(a, "craft", product=IMPACT)
        self.assertEqual(a.writer.messages[-1]["reason"], "full")
        self.assertEqual(a.slots[:2], [5, 4])
        self.assertEqual(a.fabrication_xp, 0)
        a.remove(0, 1)
        self.act(a, "craft", product=IMPACT)
        self.assertEqual(a.fabrication_xp, 25)
        self.assertEqual((a.items[0], a.slots[0], a.slots[1]), (IMPACT, 1, 1))
        self.act(a, "equip", slot=0, item=IMPACT)
        self.assertEqual(a.items[0], STARTER)
        self.assertEqual(a.items[3], IMPACT)
        self.assertNotIn(0, a.slots)
        self.act(a, "equip", slot=0, item=STARTER)
        self.restart()
        self.assertEqual(self.a.items.count(IMPACT), 2)
        self.assertNotIn(0, self.a.slots)

    def test_fifth_hit_levels_only_the_miner_and_survives_restart(self):
        self.world.veins[1].left = 5
        self.a.x, self.a.z = SPIRE[0] - 1.8, SPIRE[1]
        self.act(self.a, "mine", mining_xp=999)
        self.advance(FIRST_HIT - 0.1)
        self.assertEqual(self.a.mining_xp, 0)
        self.advance(0.2)
        for _ in range(4):
            self.advance(SWING)
        strikes = [m["mining"] for m in self.a.writer.messages if m["type"] == "strike"]
        self.assertEqual(strikes, [skill_progress(xp) for xp in (10, 20, 30, 40, 50)])
        self.assertFalse(any("mining" in m for m in self.b.writer.messages[1:]))
        self.restart()
        self.assertEqual(self.a.writer.messages[0]["mining"], dict(level=2, xp=50, start=50, target=150))
        self.assertEqual(self.b.mining_xp, 0)
        self.assertEqual(sum(self.a.slots), 5)

    def test_shared_last_piece_and_refill(self):
        initial = self.world.veins[1].left = 3  # Two miners will compete for exactly one final piece.
        for player in (self.a, self.b):
            player.x, player.z = SPIRE[0] - 1.8, SPIRE[1]
            self.act(player, "mine")
            self.act(player, "mine")
        self.advance(FIRST_HIT - 0.1)
        self.assertEqual(self.world.veins[1].left, initial)
        self.advance(0.2)
        self.assertEqual(self.world.veins[1].left, initial - 2)
        self.advance(SWING)
        self.advance(SWING)
        self.assertEqual(self.world.veins[1].left, 0)
        self.assertEqual(sum(self.a.slots + self.b.slots), initial)
        for p in (self.a, self.b):
            self.assertEqual(p.mining_xp, sum(p.slots) * 10)
            self.assertIsNone(p.next_hit)
            self.assertEqual(p.writer.messages[-1], {"type": "vein", "vein": 1, "available": False})
        self.restart()
        self.assertEqual(sum(self.a.slots + self.b.slots), initial)
        self.assertFalse(self.a.writer.messages[0]["veins"][0]["available"])
        self.advance(REFILL)
        self.assertIn(self.world.veins[1].left, (3, 4, 5))
        self.assertEqual(self.b.writer.messages[-1], {"type": "vein", "vein": 1, "available": True})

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
        self.assertEqual((self.a.mining_xp, self.b.mining_xp), (0, 0))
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
        self.assertEqual(self.a.mining_xp, 0)
        self.assertEqual(sum(self.a.slots), 0)
        self.a.add(1)
        self.act(self.a, "split", src=0, dst=-1)
        self.act(self.a, "drop", slot=0, all=True, x=-1.5, z=-0.5)
        self.assertEqual(self.a.slots[0], 1)
        self.act(self.a, "drop", slot=0, all=True, x=4.8, z=-2)
        self.act(self.b, "take", id=self.world.piles()[0]["id"])
        self.assertEqual(sum(self.b.slots), 0)

    def test_iron_unlock_and_independent_refill(self):
        iron, lunar = self.world.veins[2], self.world.veins[1]
        self.a.x, self.a.z = METEOR[0], METEOR[1] + 1.8
        self.b.x, self.b.z = SPIRE[0], SPIRE[1] + 1.8
        self.act(self.a, "mine", vein=2, level=99, mining_xp=9999)
        self.assertIsNone(self.a.next_hit)
        self.assertEqual(self.a.writer.messages[-1]["required"], 2)
        self.act(self.b, "mine", vein=2)
        self.assertIsNone(self.b.next_hit)
        self.a.mining_xp = 50
        iron.left, lunar.left = 1, 4
        self.act(self.a, "mine", vein=2)
        self.act(self.b, "mine", vein=1)
        self.advance(FIRST_HIT + 0.1)
        self.assertEqual((self.a.mining_xp, self.b.mining_xp), (65, 10))
        self.assertEqual((self.a.items[0], self.b.items[0]), (IRON, LUNAR))
        self.assertEqual((iron.left, lunar.left), (0, 3))
        self.assertIsNone(self.a.next_hit)
        self.assertIsNotNone(self.b.next_hit)
        self.advance(SWING)
        self.restart()
        self.assertEqual(self.world.veins[1].left, 2)
        self.assertEqual(self.world.veins[2].left, 0)
        self.assertEqual(self.a.mining_xp, 65)
        self.advance(REFILL)
        self.assertGreater(self.world.veins[2].left, 0)
        self.assertEqual(self.world.veins[1].left, 2)

    def test_mixed_stacks_swaps_and_pickups(self):
        self.a.add(4, LUNAR)
        self.a.add(3, IRON)
        self.act(self.a, "split", src=1, dst=0)
        self.assertEqual(self.a.slots[:2], [4, 3])
        self.act(self.a, "split", src=1, dst=39)
        self.act(self.a, "move_stack", src=0, dst=1)
        self.assertEqual(self.a.items[:2], [IRON, LUNAR])
        self.assertEqual(self.a.slots[:2], [2, 4])
        self.act(self.a, "move_stack", src=0, dst=20)
        self.act(self.a, "move_stack", src=1, dst=7)
        self.restart()
        self.assertEqual(self.a.preferred, {IRON: 20, LUNAR: 7})
        self.a.add(1, LUNAR)
        self.a.add(1, IRON)
        self.assertEqual((self.a.slots[20], self.a.slots[7], self.a.slots[39]), (3, 5, 1))
        self.act(self.a, "drop", slot=20, all=True, x=1, z=-0.5)
        self.act(self.a, "drop", slot=7, all=True, x=1, z=-0.5)
        self.assertEqual(self.a.slots[7], 5)
        self.assertEqual(self.a.primary, 39)
        self.restart()
        pile, = self.world.piles()
        self.assertEqual((pile["item"], pile["amount"]), (IRON, 3))
        self.b.x, self.b.z = 1, -0.5
        self.act(self.b, "take", id=pile["id"])
        self.restart()
        self.assertEqual((self.b.items[0], self.b.slots[0], self.b.mining_xp), (IRON, 3, 0))
        self.assertEqual(self.world.piles(), [])

    def test_full_pack_keeps_iron_in_the_rock(self):
        self.a.x, self.a.z = METEOR[0] + 1.8, METEOR[1]
        self.a.mining_xp = 50
        self.a.add(40)
        for dst in range(1, 40):
            self.a.transfer(0, dst, True)
        left = self.world.veins[2].left
        self.act(self.a, "mine", vein=2)
        self.advance(FIRST_HIT + 0.1)
        self.assertEqual((self.a.mining_xp, self.world.veins[2].left), (50, left))
        self.assertIsNone(self.a.next_hit)
        self.assertTrue(self.a.add(1, LUNAR))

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

    def test_refine_in_order_from_split_stacks_and_restore(self):
        a = self.a
        a.x, a.z = DESKS[1]
        a.mining_xp = 465
        a.add(9)
        a.transfer(0, 39, True)
        a.add(3, IRON)
        self.act(a, "refine", desk=1, product=IRON_BAR, level=10)
        self.assertEqual(a.writer.messages[-1]["reason"], "level")
        self.act(a, "refine", desk=1, product=LUNAR_BAR, xp=1000, cost=1)
        self.advance(BAR_SECONDS - 0.1)
        self.assertEqual((a.refining_xp, a.slots[39]), (0, 1))
        self.act(a, "refine", desk=1, product=LUNAR_BAR)
        self.advance(0.11)
        self.assertEqual((a.refining_xp, a.slots[39], a.slots[0]), (15, 0, 7))
        for n in range(2, 5):
            self.advance(BAR_SECONDS)
            self.assertEqual((a.refining_xp, a.slots[a.preferred[LUNAR_BAR]]), (15*n, n))
        self.assertEqual(a.writer.messages[-1]["refining"]["level"], 2)
        self.assertIsNone(a.next_bar)
        self.assertEqual(a.slots[0], 1)
        self.act(a, "refine", desk=1, product=IRON_BAR)
        self.advance(BAR_SECONDS)
        self.advance(10)
        self.restart()
        self.assertEqual((self.a.refining_xp, self.a.mining_xp), (85, 465))
        self.assertEqual(self.a.writer.messages[0]["refining"], skill_progress(85))
        self.assertEqual({k: self.a.slots[i] for k, i in self.a.preferred.items()},
                         {LUNAR: 1, IRON: 1, LUNAR_BAR: 4, IRON_BAR: 1})
        self.assertIsNone(self.a.next_bar)

    def test_refining_requires_presence_and_can_be_cancelled(self):
        a = self.a
        a.add(8)
        self.act(a, "refine", desk=1, product=LUNAR_BAR)
        self.assertEqual(a.writer.messages[-1]["reason"], "distance")
        a.x, a.z = DESKS[2]
        for desk, product in [(1, LUNAR_BAR), (True, LUNAR_BAR), (2, []), (2, LUNAR)]:
            self.act(a, "refine", desk=desk, product=product)
            self.assertIsNone(a.next_bar)
        for kind in ["stop", "move"]:
            self.act(a, "refine", desk=2, product=LUNAR_BAR)
            self.advance(BAR_SECONDS / 2)
            self.act(a, kind, x=a.x, z=a.z+0.1, yaw=0)
            self.advance(BAR_SECONDS)
            self.assertEqual((a.refining_xp, a.slots[0]), (0, 8))
        self.act(a, "refine", desk=2, product=LUNAR_BAR)
        self.advance(BAR_SECONDS)
        self.world.leave(a)
        self.advance(60)
        self.restart()
        self.assertEqual((self.a.refining_xp, self.a.slots[0]), (15, 6))
        self.assertIsNone(self.a.next_bar)

    def test_full_pack_and_changed_ingredients(self):
        a = self.a
        a.x, a.z = DESKS[1]
        a.add(3)
        a.add(39, IRON)
        for slot in range(2, 40):
            a.transfer(1, slot, True)
        self.act(a, "refine", desk=1, product=LUNAR_BAR)
        self.assertEqual(a.writer.messages[-1]["reason"], "full")
        self.assertEqual(a.slots[0], 3)
        a.remove(0, 1)
        self.act(a, "refine", desk=1, product=LUNAR_BAR)
        self.advance(BAR_SECONDS)
        self.assertEqual((a.items[0], a.slots[0], a.refining_xp), (LUNAR_BAR, 1, 15))
        a.remove(1, 1)
        a.add(2)
        self.act(a, "refine", desk=1, product=LUNAR_BAR)
        self.act(a, "drop", slot=1, all=True, x=a.x, z=a.z+0.5)
        self.advance(BAR_SECONDS)
        self.assertEqual((a.slots[0], a.refining_xp), (1, 15))
        self.assertEqual(a.writer.messages[-1]["reason"], "ore")

    def test_central_furnace_requires_arrival(self):
        self.a.add(2)
        self.a.x, self.a.z = DESKS[1]
        self.act(self.a, "refine", desk=3, product=LUNAR_BAR)
        self.assertEqual(self.a.writer.messages[-1]["reason"], "distance")
        self.a.x, self.a.z = DESKS[3]
        self.act(self.a, "refine", desk=3, product=LUNAR_BAR)
        self.advance(BAR_SECONDS)
        self.assertEqual((self.a.refining_xp, self.a.items[self.a.primary]), (15, LUNAR_BAR))

    def test_simultaneous_refining_and_trading_dropped_bars(self):
        for i, pilot in enumerate([self.a, self.b], 1):
            pilot.x, pilot.z = DESKS[i]
            pilot.add(2*i)
            self.act(pilot, "refine", desk=i, product=LUNAR_BAR)
        self.advance(BAR_SECONDS)
        self.advance(BAR_SECONDS)
        self.act(self.a, "drop", slot=self.a.primary, all=True, x=self.a.x, z=self.a.z)
        self.restart()
        pile, = self.world.piles()
        self.assertEqual(pile["item"], LUNAR_BAR)
        self.b.x, self.b.z = DESKS[1]
        self.act(self.b, "take", id=pile["id"])
        self.assertEqual((self.a.refining_xp, self.b.refining_xp), (15, 30))
        self.assertEqual(self.b.slots[self.b.preferred[LUNAR_BAR]], 3)

    def test_refinery_aisle_and_north_boundary(self):
        self.a.x, self.a.z = 37.9, -76.4
        self.advance(1.0)
        self.act(self.a, "move", x=37.9, z=-77.3, yaw=0)
        self.assertEqual(self.a.z, -77.3)
        self.a.add(2)
        self.act(self.a, "drop", slot=0, all=True, x=38.6, z=-77.3)
        self.restart()
        self.assertEqual(self.a.z, -77.3)
        pile, = self.world.piles()
        self.act(self.a, "take", id=pile["id"])
        self.assertEqual(self.a.slots[0], 2)
        self.a.z = -173.4
        self.advance(1.0)
        self.act(self.a, "move", x=37.9, z=-173.6, yaw=0)
        self.assertEqual(self.a.z, -173.4)
        self.act(self.a, "drop", slot=0, all=True, x=37.9, z=-173.6)
        self.assertEqual(self.world.piles(), [])

    def test_outer_trails_and_map_bounds(self):
        for x, z, dx, dz in [(-107.5, -14, -1, 0), (125.5, -14, 1, 0), (2, 113.5, 0, 1), (2, -173.5, 0, -1)]:
            self.a.x, self.a.z = x - dx, z - dz
            self.advance(1)
            self.act(self.a, "move", x=x, z=z, yaw=0)
            self.assertEqual((self.a.x, self.a.z), (x, z))
            self.advance(1)
            self.act(self.a, "move", x=x + dx * 0.05, z=z + dz * 0.05, yaw=0)
            self.assertEqual(self.a.writer.messages[-1]["type"], "correct")
            self.assertEqual((self.a.x, self.a.z), (x, z))

    def test_sprint_speed_and_presence(self):
        def action():
            self.world.presence(self.now)
            return next(p["action"] for p in self.b.writer.messages[-1]["players"] if p["id"] == self.a.id)

        start = self.a.x
        self.advance(0.3)
        self.act(self.a, "move", x=start + 1.8, z=self.a.z, yaw=0, sprint="yes")
        self.assertEqual(self.a.x, start)
        self.advance(0.3)
        self.act(self.a, "move", x=start + 1.8, z=self.a.z, yaw=0, sprint=True)
        self.assertEqual(action(), "Sprint")
        self.act(self.a, "move", x=start + 3.6, z=self.a.z, yaw=0, sprint=True)
        self.assertEqual(self.a.x, start + 1.8)
        self.advance(0.1)
        self.act(self.a, "move", x=start + 2.1, z=self.a.z, yaw=0)
        self.assertEqual(action(), "Walk")
        self.advance(0.25)
        self.assertEqual(action(), "RESET")

    def test_crater_mine_sites_have_independent_shared_state(self):
        sites = self.world.veins
        self.assertEqual(len(sites), 10)
        self.assertEqual(sum(v.item == IRON for v in sites.values()), 5)
        self.a.mining_xp = 50
        for site in sites.values():
            self.assertEqual(set(site.state()), {"vein", "available"})
            self.a.x, self.a.z = site.center[0] + 1.8, site.center[1]
            self.act(self.a, "mine", vein=site.id)
            self.assertIs(self.a.vein, site)
        site.left = 1
        self.advance(FIRST_HIT + 0.01)
        self.assertEqual(self.b.writer.messages[-1], {"type": "vein", "vein": site.id, "available": False})
        self.restart()
        self.assertEqual(self.world.veins[site.id].left, 0)
        self.assertEqual(sum(v.left > 0 for v in self.world.veins.values()), 9)
        self.advance(REFILL + 0.1)
        self.assertTrue(all(v.left > 0 for v in self.world.veins.values()))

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

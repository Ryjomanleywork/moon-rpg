extends SceneTree
## Run with godot --headless --script res://tests/fabrication_test.gd

const Moon := preload("res://moon/movement.gd")
const Cargo := Moon.Cargo

class Session extends "res://net/client.gd":
	var sent: Array[Dictionary] = []

	func send(packet: Dictionary) -> void:
		sent.append(packet)

	func send_position() -> void:
		pass


var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var moon: Moon = load("res://moon/moon.tscn").instantiate()
	root.add_child(moon)
	var session := Session.new()
	moon._session = session
	moon.add_child(session)
	session.set_process(false)
	var slots := []
	var items := []
	slots.resize(Cargo.CAPACITY)
	slots.fill(0)
	items.resize(Cargo.CAPACITY)
	slots[3] = 8
	items[3] = "lunar_bar"
	slots[21] = 6
	items[21] = "meteoric_iron_bar"
	var state := {"slots": slots, "items": items, "primary": 3}
	var welcome := state.duplicate(true)
	welcome.merge({
		"type": "welcome", "x": 44.1, "z": -22.35, "yaw": 0.0, "bay": 0, "folded": true,
		"mining": {"xp": 149, "level": 2, "start": 50, "target": 150},
		"refining": {"xp": 340, "level": 4, "start": 320, "target": 580},
		"fabrication": {"xp": 0, "level": 1, "start": 0, "target": 50},
		"recipes": {}, "bar_seconds": 2.0, "equipped": "lunar_pickaxe",
		"pickaxes": {
			"lunar_pickaxe": {"level": 1, "seconds": 1.5},
			"impact_pickaxe": {"level": 3, "seconds": 1.25, "xp": 25, "cost": {"lunar_bar": 4, "meteoric_iron_bar": 3}}
		}
	})
	moon._on_message(welcome)
	moon.set_process(false)
	await process_frame
	var pack := moon._pack
	var panel := moon._fabrication
	var hud := moon._fabrication_hud
	_check(not hud.visible and hud._gain == 0, "Joining never shows a Fabrication reward.")
	moon._refining_hud.begin()
	moon._refining_hud.finish()
	var bench := root.get_camera_3d().unproject_position(moon._workbench.position + Vector3.UP * 1.12)
	_check(moon._refinery._roof.visible and not moon._refinery._inside, "Craft outdoors with the refinery closed.")
	_click(bench)
	_check(moon._desk == Moon.Workbench.ID and not panel.visible, "Walk first.")
	for i in 150:
		moon._process(1.0 / 60)
	_check(panel.visible and panel._craft.disabled, "Refining level cannot unlock pickaxes.")
	_check(hud.visible and hud.skill == "Fabrication" and not moon._refining_hud.visible,
			"Show Fabrication in place of a lingering Refining tracker.")
	_check(Vector2(moon._player.position.x, moon._player.position.z).distance_to(Vector2(48, -20.72)) < 0.01, "Reach the workbench.")
	moon._mining_hud.restore({"xp": 150, "level": 3, "start": 150, "target": 320})
	panel.open(moon._mining_hud.level)
	_check(not panel._craft.disabled, "Count bars in both bays.")
	_click(panel._craft.get_global_rect().get_center())
	_check(session.sent.back() == {"type": "craft", "product": "impact_pickaxe"}, "Request one pick.")
	_check(panel._craft.disabled and pack.ore_count(Cargo.LUNAR_BAR) == 8, "Wait for the server.")
	moon._on_message({"type": "craft_denied", "reason": "full"})
	_check(not panel._craft.disabled and hud.xp == 0, "A rejected craft awards no XP and can be retried.")
	_click(panel._craft.get_global_rect().get_center())
	state.merge({"type": "crafted", "product": "impact_pickaxe", "primary": 22}, true)
	state.fabrication = {"xp": 25, "level": 1, "start": 0, "target": 50}
	slots[3] = 4
	slots[21] = 3
	slots[22] = 1
	items[22] = "impact_pickaxe"
	moon._on_message(state)
	_check(hud.xp == 25 and hud._gain == 25 and is_equal_approx(hud._fraction, 0.5), "First craft is halfway to Level 2.")
	_check(pack._case.visible and pack._bay == 1, "Reveal the new tool's bay.")
	_check(pack.equipped == Cargo.LUNAR_PICK and not panel._craft.disabled, "Craft again with one in the pack.")
	var point := pack.global_position + pack._slot_rect(22).get_center()
	_click(point)
	_check(session.sent.back() == {"type": "equip", "item": "impact_pickaxe", "slot": 22},
			"A click requests the spare, without equipping it locally.")
	state.type = "equipped"
	state.equipped = "impact_pickaxe"
	items[22] = "lunar_pickaxe"
	moon._on_message(state)
	_check(pack.cargo.item_at(22) == Cargo.LUNAR_PICK and is_equal_approx(moon._swing_speed, 1.2),
			"The old pick is still in the pack and swing rate is 20% higher.")
	_check(moon._pickaxe.get_surface_override_material(2) != null, "Change this pilot's pick head.")
	_check(not panel._craft.disabled, "Craft again with one equipped.")
	_click(panel._craft.get_global_rect().get_center())
	_check(session.sent.back().type == "craft", "Request another pickaxe.")
	state.type = "crafted"
	state.fabrication = {"xp": 50, "level": 2, "start": 50, "target": 150}
	state.primary = 21
	slots[3] = 0
	items[3] = null
	slots[21] = 1
	items[21] = "impact_pickaxe"
	moon._on_message(state)
	_check(hud._level_up and hud.level == 2 and moon._message.text.contains("Fabrication level 2"),
			"Crafting a spare while equipped can level up Fabrication.")
	_check(moon._mining_hud.xp == 150 and moon._refining_hud.xp == 340, "Other skills stay unchanged.")
	_check(panel._craft.disabled and pack.equipped == Cargo.IMPACT_PICK, "Out of bars, equipment unchanged.")
	_check(pack.ore_count(Cargo.IMPACT_PICK) == 1 and pack.ore_count(Cargo.LUNAR_PICK) == 1, "A separate spare.")
	_click(point, MOUSE_BUTTON_RIGHT)
	await process_frame
	var equip := moon._ore_menu.get_node("Rows/Equip") as Button
	_check(equip.is_visible_in_tree() and not moon._ore_menu.get_node("Rows/Drop").visible, "Pickaxe actions.")
	_click(equip.get_global_rect().get_center())
	_check(session.sent.back().item == "lunar_pickaxe", "Equip via the context menu.")
	state.type = "equipped"
	state.equipped = "lunar_pickaxe"
	items[22] = "impact_pickaxe"
	moon._on_message(state)
	_check(moon._pickaxe.get_surface_override_material(2) == null and moon._swing_speed == 1.0,
			"The starter restores its own materials and swing rate.")
	_check(pack.ore_count(Cargo.IMPACT_PICK) == 2 and not pack.cargo.move_stack(21, 22)
			and not pack.cargo.place_one(22, 21), "Identical picks cannot merge or split into one slot.")
	_click(point, MOUSE_BUTTON_RIGHT)
	await process_frame
	var drop := moon._ore_menu.get_node("Rows/Drop") as Button
	_check(drop.is_visible_in_tree() and not moon._ore_menu.get_node("Rows/DropAll").visible,
			"Offer a single drop for crafted tools.")
	_click(drop.get_global_rect().get_center())
	_check(session.sent.back().type == "drop" and session.sent.back().slot == 22, "Drop the chosen copy.")
	moon._session = null
	moon._drop_ore(21)
	moon._drop_ore(22)
	_check(moon._drops.get_child_count() == 2, "Dropped pickaxes stay separate.")
	for pile in moon._drops.get_children():
		_check(pile.amount == 1 and pile.item == Cargo.IMPACT_PICK, "Each ground item holds one pickaxe.")
		moon._take_ore(Vector2.ZERO, pile)
	_check(pack.ore_count(Cargo.IMPACT_PICK) == 2 and pack.cargo.used_slots() == 2, "Recover both separately.")
	_check(hud.xp == 50, "Dropping and recovering tools gives no XP.")
	moon._session = session
	_click(panel._close.get_global_rect().get_center())
	_check(not panel.visible and not moon._desk, "Close the bench.")
	hud._process(5.0)
	_check(not hud.visible and not hud.is_processing(), "The Fabrication tracker fades after leaving.")
	quit(_failures)


func _click(point: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.button_index = button
	for down in [true, false]:
		event.pressed = down
		event.button_mask = (1 << (button - 1)) if down else 0
		root.push_input(event, true)


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failures += 1
		push_error(message)

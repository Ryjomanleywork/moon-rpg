extends SceneTree
## Run with godot --headless --script res://tests/refining_test.gd

const Moon := preload("res://moon/movement.gd")
const Cargo := preload("res://pack/cargo.gd")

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
	var start := _inventory(10, 0)
	start.merge({
		"type": "welcome", "x": 34.1, "z": -73.55, "yaw": 0.0, "bay": 0, "folded": false,
		"mining": {"xp": 90, "level": 2, "start": 50, "target": 150},
		"refining": {"xp": 45, "level": 1, "start": 0, "target": 50},
		"fabrication": {"xp": 100, "level": 2, "start": 50, "target": 150},
		"bar_seconds": 2.0,
		"recipes": {
			"lunar_bar": {"ore": "lunar_ore", "cost": 2, "level": 1, "xp": 15},
			"meteoric_iron_bar": {"ore": "meteoric_iron", "cost": 2, "level": 2, "xp": 25}
		}
	})
	moon._on_message(start)
	moon.set_process(false)
	var panel := moon._panel
	var cargo := moon._pack.cargo
	await process_frame

	# The hot chamber, hood and loading ledge all lead straight to the middle.
	var camera := root.get_camera_3d()
	for yaw in [-42, 0, 42]:
		moon._rig.rotation_degrees.y = yaw
		moon._process(1.0 / 60)
		for target: Vector3 in [Vector3(0, 1.23, -1.36), Vector3(0, 2.44, -1.37), Vector3(0, 0.96, -0.22)]:
			var pixel := camera.unproject_position(moon._refinery.position + target)
			_check(moon._pick(pixel).get("desk") == 3, "The furnace itself opens refining.")
	moon._rig.rotation_degrees.y = 0
	moon._process(1.0 / 60)
	for desk in [1, 2, 3]:
		var stand := moon._refinery.desk_position(desk)
		var point := camera.unproject_position(Vector3(stand.x, 1.3, moon._refinery.position.z - 0.75))
		_click(point)
		_check(moon._desk == desk and not panel.visible, "Approach the selected part of the furnace first.")
		_check(moon._marker._color == Moon.ClickMarker.INTERACT_COLOR, "Red click on the controls.")
		for frame in 120:
			moon._process(1.0 / 60)
		_check(panel.visible and moon._refining_hud.visible, "Show recipes after arrival.")
		_check(panel._buttons["meteoric_iron_bar"].disabled, "Mining level cannot unlock refining.")
		if desk != 3:
			_click(panel._close.get_global_rect().get_center())
			_check(not panel.visible and not moon._desk, "Close without consuming items.")
			moon._restore_position(start)

	_click(panel._buttons["lunar_bar"].get_global_rect().get_center())
	_check(session.sent.back() == {"type": "refine", "desk": 3, "product": "lunar_bar"}, "Request recipe.")
	moon._on_message({"type": "refining", "product": "lunar_bar"})
	_check(moon._animation.current_animation == "console/Refine", "Work the furnace.")
	panel._process(5.0)
	_check(cargo.count(Cargo.LUNAR_ORE) == 10 and moon._refining_hud.xp == 45, "The gauge cannot award bars.")
	var bar := _inventory(8, 1)
	bar.merge({"type": "bar", "product": "lunar_bar", "reason": null,
			"refining": {"xp": 60, "level": 2, "start": 50, "target": 150}})
	moon._on_message(bar)
	_check(cargo.count(Cargo.LUNAR_BAR) == 1 and moon._mining_hud.xp == 90 and moon._fabrication_hud.xp == 100,
			"Only Refining gains XP.")
	_check(moon._refining_hud.level == 2 and panel._made == 1, "The batch carries on after level up.")
	_click(panel._stop.get_global_rect().get_center())
	_check(panel.visible and session.sent.back().type == "stop", "Stop returns to the recipes.")
	_check(not panel._buttons["meteoric_iron_bar"].disabled, "Iron unlocks.")
	_click(panel._buttons["meteoric_iron_bar"].get_global_rect().get_center())
	_check(session.sent.back().product == "meteoric_iron_bar", "Switch to iron.")
	moon._walk_to(Vector2.ZERO, Vector2(start.x, start.z))
	_check(not panel.visible and session.sent.back().type == "stop", "Walking cancels the batch.")
	var route := moon._route.duplicate()
	var last := _inventory(8, 1)
	last.slots[1] = 1
	last.items[1] = "meteoric_iron_bar"
	last.primary = 1
	last.merge({"type": "bar", "product": "meteoric_iron_bar", "reason": "ore",
			"refining": {"xp": 85, "level": 2, "start": 50, "target": 150}})
	moon._open_ore_options(Vector2(200, 200), 1)
	moon._on_message(last)
	_check(not moon._ore_menu.visible, "Close ore actions when a bar replaces the stack.")
	_check(not panel.visible and moon._route == route, "A late reward cannot interrupt a walk.")
	_check(cargo.item_at(1) == Cargo.IRON_BAR and cargo.item_at(2) == Cargo.LUNAR_BAR, "Separate stacks.")
	moon._session = null
	moon._drop_ore(1)
	var pile := moon._drops.get_child(0) as Moon.OrePile
	_check(pile.item == Cargo.IRON_BAR, "The dropped item remains a bar.")
	moon._collect(pile)
	_check(cargo.count(Cargo.IRON_BAR) == 1 and moon._refining_hud.xp == 85, "Recover without new XP.")
	quit(_failures)


func _inventory(ore: int, bars: int) -> Dictionary:
	var slots := []
	var items := []
	slots.resize(Cargo.CAPACITY)
	slots.fill(0)
	items.resize(Cargo.CAPACITY)
	slots[0] = ore
	items[0] = "lunar_ore"
	slots[1] = 2
	items[1] = "meteoric_iron"
	if bars:
		slots[2] = bars
		items[2] = "lunar_bar"
	return {"slots": slots, "items": items, "primary": 2 if bars else 0}


func _click(point: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = point
	for down in [true, false]:
		event.pressed = down
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		root.push_input(event, true)


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failures += 1
		push_error(message)

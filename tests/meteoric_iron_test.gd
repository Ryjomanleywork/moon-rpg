extends SceneTree
## Run with godot --headless --script res://tests/meteoric_iron_test.gd

const Moon := preload("res://moon/movement.gd")
const Cargo := preload("res://pack/cargo.gd")
const Marker := preload("res://moon/click_marker.gd")
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var moon: Moon = load("res://moon/moon.tscn").instantiate()
	root.add_child(moon)
	moon.set_process(false)
	moon._animation.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	await process_frame
	var rock := moon.get_node("Meteor") as Moon.Boulder
	var lunar := moon.get_node("Spire") as Moon.Boulder
	var pack := moon._pack
	var hud := moon._mining_hud
	var pos := root.get_camera_3d().unproject_position(rock.position + Vector3.UP)
	var route := PackedVector2Array([Vector2(0.5, -1.0)])
	moon._route = route.duplicate()
	_click(pos)
	_check(moon._mining_target == null and moon._route == route
			and moon._marker._color == Marker.INTERACT_COLOR
			and moon._message.text.contains("Mining level 2"), "Level 1 gets a red X and the requirement without rerouting.")
	hud.restore({"level": 1, "xp": 40, "start": 0, "target": 50})
	moon._on_message({"type": "strike", "vein": 1, "available": true,
			"mining": {"level": 2, "xp": 50, "start": 50, "target": 150}})
	_check(moon._message.text.contains("meteoric iron"), "Level 2 announces the unlock.")
	moon._open_options(pos)
	_check(moon._menu.get_node("Rows/Mine").text == "Mine meteoric iron", "Right-click identifies the deposit.")
	moon._menu.hide()
	_click(pos)
	_check(moon._mining_target == rock and not moon._route.is_empty(), "Level 2 can mine iron.")
	moon._on_message({"type": "vein", "vein": 1, "available": false})
	_check(moon._mining_target == rock and lunar.is_depleted() and rock.has_ore(),
			"A shared lunar depletion leaves the iron approach alone.")
	for step in 210:
		moon._process(1.0 / 60.0)
		moon._animation.advance(1.0 / 60.0)
		if pack.ore_count(Cargo.METEORIC_IRON) > 0:
			break
	_check(pack.ore_count(Cargo.METEORIC_IRON) == 1 and pack.ore_count() == 0,
			"An iron strike produces the correct item.")
	moon._cancel_route()
	pack.store_ore(5)
	moon._drop_ore(0)
	moon._drop_ore(1)
	_check(moon._drops.get_child_count() == 2, "Mixed drops stay separate.")
	for pile in moon._drops.get_children():
		moon._collect(pile)
	_check(pack.ore_count(Cargo.METEORIC_IRON) == 1 and pack.ore_count() == 5,
			"Both kinds survive recovery.")
	var slots := []
	var items := []
	slots.resize(Cargo.CAPACITY)
	items.resize(Cargo.CAPACITY)
	slots.fill(0)
	slots[0] = 6
	slots[38] = 2
	items[0] = "lunar_ore"
	items[38] = "meteoric_iron"
	var state := {"slots": slots, "items": items, "primary": 38}
	_check(pack.apply_server_pack(state) and pack.cargo.item_at(38) == Cargo.METEORIC_IRON,
			"Restore item identities across both bays.")
	_check(not pack.cargo.place_one(38, 0), "A split cannot mix two kinds in one stack.")
	_check(pack.cargo.move_stack(0, 38) and pack.cargo.item_at(0) == Cargo.METEORIC_IRON
			and pack.cargo.item_at(38) == Cargo.LUNAR_ORE, "Dragging unlike stacks swaps them.")
	items[38] = "unrecognized"
	_check(not pack.apply_server_pack(state) and pack.cargo.count_at(0) == 2, "Reject malformed item lists atomically.")
	quit(_failures)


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

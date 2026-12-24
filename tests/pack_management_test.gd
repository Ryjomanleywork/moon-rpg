extends SceneTree
## Run with godot --headless --script res://tests/pack_management_test.gd

const Moon := preload("res://moon/movement.gd")
const Cargo := preload("res://pack/cargo.gd")
const Ore := preload("res://moon/ore_pile.gd")
const ITEM := Cargo.LUNAR_ORE

var _moon: Moon
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_slots()
	_moon = load("res://moon/moon.tscn").instantiate()
	var rock := _moon.get_node("Spire") as Moon.Boulder
	rock.ore_yield = Vector2i(3, 3)
	root.add_child(_moon)
	_moon.set_process(false)
	_moon._animation.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	await process_frame
	var pack := _moon._pack
	var cargo := pack.cargo
	var menu := _moon._ore_menu
	var camera := root.get_camera_3d()
	var tab_a := pack._tabs[0].get_global_rect().get_center()
	var tab_b := pack._tabs[1].get_global_rect().get_center()
	var slot := pack.global_position + Vector2(37, 131)
	var other := slot + Vector2(98, 49)
	var last := slot + Vector2(196, 161)
	_click(slot, MOUSE_BUTTON_RIGHT)
	_check(not menu.visible and not _moon._menu.visible, "No options on empty slots.")

	_click(camera.unproject_position(rock.position + Vector3.UP))
	_advance(152)
	_check(cargo.count(ITEM) == 1, "First piece of ore landed.")
	_button(slot, true)
	_motion(other)
	_check(pack._ghost.visible and pack._destination == 7, "Drag previews the new slot.")
	_advance(90)
	_button(other, false)
	_check(cargo.slot_of(ITEM) == 7 and cargo.count(ITEM) == 2 and pack._latest == 7,
			"Moving a stack includes ore mined mid-drag.")
	_button(other, true)
	_motion(tab_b)
	_check(pack._bay == 1 and pack._ghost.visible, "Drag across the tab to reveal Bay B.")
	_motion(last)
	_button(last, false)
	_check(cargo.slot_of(ITEM) == 39 and pack._latest == 39, "Move to the last slot of Bay B.")
	_click(last, MOUSE_BUTTON_RIGHT)
	await process_frame
	_check(menu.visible and root.get_visible_rect().encloses(menu.get_global_rect()),
			"Menu stays on screen at the last slot.")
	_choose("Examine")
	_check(not menu.visible and _moon._message.text.contains("Lunar ore")
			and cargo.count(ITEM) == 2 and _moon._mining_target == rock, "Examine keeps mining.")
	_click(last, MOUSE_BUTTON_RIGHT)
	_advance(120)
	_check(menu.visible and menu.get_node("Rows/Heading").text == "Lunar ore × 3",
			"An open menu reflects the hit that landed while reading it.")
	_choose("Cancel")
	_check(cargo.count(ITEM) == 3 and cargo.slot_of(ITEM) == 39, "New hits follow the stack.")

	_button(last, true)
	_motion(tab_a)
	_motion(Vector2(350, 280))
	_button(Vector2(350, 280), false)
	_check(pack._bay == 1 and cargo.slot_of(ITEM) == 39 and _moon._route.is_empty(),
			"Releasing off the pack cancels, without walking.")
	_button(last, true)
	_motion(tab_a)
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	root.push_input(escape, true)
	_button(tab_a, false)
	_check(pack._bay == 1 and cargo.slot_of(ITEM) == 39 and not pack._ghost.visible,
			"Escape cancels the move and restores the source drawer.")
	_button(last, true)
	_motion(tab_a)
	_button(tab_a, false)
	_check(pack._bay == 0 and cargo.slot_of(ITEM) == 0, "Release on the tab to transfer.")

	_button(slot, true, MOUSE_BUTTON_LEFT, true)
	_button(slot, false, MOUSE_BUTTON_LEFT, true)
	_check(menu.visible and not pack._ghost.visible, "Control-click opens ore options on Mac.")
	_choose("Cancel")
	_check(cargo.count(ITEM) == 3 and _moon._drops.get_child_count() == 0, "Cancel keeps ore.")
	_click(slot, MOUSE_BUTTON_RIGHT)
	_click(Vector2(350, 280))
	_check(not menu.visible and _moon._route.is_empty(), "Outside click only dismisses options.")
	_click(slot, MOUSE_BUTTON_RIGHT)
	_choose("Drop")
	_check(cargo.count(ITEM) == 2 and cargo.slot_of(ITEM) == 0, "Drop one keeps the slot.")
	_click(slot, MOUSE_BUTTON_RIGHT)
	_choose("DropAll")
	_check(cargo.count(ITEM) == 0, "Drop all removes the remaining stack.")
	_check(cargo.used_slots() == 0 and pack._latest == -1 and pack._quick.size.x == 54,
			"Last drop clears the slot and folded counter.")
	_check(_moon._drops.get_child_count() == 1, "Nearby drops form one pile.")
	if _moon._drops.get_child_count() == 1:
		var pile := _moon._drops.get_child(0) as Ore
		_check(pile.amount == 3, "All dropped ore is present.")
		_click(camera.unproject_position(pile.position + Ore.CENTER))
		_check(cargo.count(ITEM) == 3 and _moon._drops.get_child_count() == 0,
				"Pick up the whole pile at your feet.")
		_click(slot, MOUSE_BUTTON_RIGHT)
		_choose("Drop")
		_moon._place_player(Vector2(0.5, -0.5))
		_advance(2)
		pile = _moon._drops.get_child(0) as Ore
		var point := camera.unproject_position(pile.position + Ore.CENTER)
		_click(point)
		_check(_moon._pickup_target == pile and cargo.count(ITEM) == 2, "Walk to distant ore.")
		_click(camera.unproject_position(Vector3(-2.5, 0, -2.5)))
		_check(_moon._pickup_target == null and cargo.count(ITEM) == 2, "Cancel pickup by walking.")
		_click(point)
		_advance(240)
		_check(cargo.count(ITEM) == 3 and _moon._drops.get_child_count() == 0,
				"Arrival restores the stack exactly once.")
	quit(_failures)


func _test_slots() -> void:
	var cargo := Cargo.new()
	cargo.add(ITEM, 0, 4)
	cargo.add(&"Sample", 1)
	_check(not cargo.move_stack(-1, 1) and not cargo.move_stack(0, 40)
			and not cargo.move_stack(1, 2), "Reject invalid moves.")
	_check(cargo.move_stack(0, 20) and cargo.slot_of(&"Sample") == 0 and cargo.slot_of(ITEM) == 20
			and cargo.count(ITEM) == 4, "Swap occupied slots without changing quantities.")
	_check(not cargo.remove(ITEM, 5) and not cargo.remove(ITEM, -1)
			and cargo.count(ITEM) == 4, "Reject invalid quantities.")


func _choose(action: String) -> void:
	var button := _moon._ore_menu.get_node("Rows/" + action) as Button
	_click(button.get_global_rect().get_center())


func _motion(point: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = point
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(event, true)


func _click(point: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	_button(point, true, button)
	_button(point, false, button)


func _button(point: Vector2, down: bool, button := MOUSE_BUTTON_LEFT, ctrl := false) -> void:
	var event := InputEventMouseButton.new()
	event.ctrl_pressed = ctrl
	event.button_index = button
	event.button_mask = (1 << (button - 1)) if down else 0
	event.position = point
	event.pressed = down
	root.push_input(event, true)


func _advance(frames: int) -> void:
	for i in frames:
		_moon._process(1.0 / 60.0)
		_moon._animation.advance(1.0 / 60.0)


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failures += 1
		push_error(message)

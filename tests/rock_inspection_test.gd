extends SceneTree
## Run with godot --headless --script res://tests/rock_inspection_test.gd

const Moon := preload("res://moon/movement.gd")
const Marker := preload("res://moon/click_marker.gd")
var _moon: Moon
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_moon = load("res://moon/moon.tscn").instantiate()
	root.add_child(_moon)
	_moon.set_process(false)
	var camera := root.get_camera_3d()
	var spire := _moon.get_node("Spire") as MeshInstance3D
	var point := camera.unproject_position(spire.position + Vector3.UP)
	var menu := _moon._menu
	_move(point, Vector2.ZERO)
	_check(not menu.visible and not _moon._message.visible, "Hover leaves the view clear.")

	_button(point, MOUSE_BUTTON_RIGHT, true)
	_check(not menu.visible, "Wait for right release.")
	var drag := Vector2(24, 0)
	_move(point + drag, drag, MOUSE_BUTTON_MASK_RIGHT)
	_check(not is_zero_approx(_moon._rig.rotation.y), "Right drag rotates the camera.")
	_move(point, -drag, MOUSE_BUTTON_MASK_RIGHT)
	_button(point, MOUSE_BUTTON_RIGHT, false)
	_check(not menu.visible, "Even a drag back to the starting pixel stays a drag.")

	_click(point, MOUSE_BUTTON_RIGHT)
	await process_frame
	_check(menu.visible and _moon._route.is_empty(), "Open choices without moving.")
	_choose("Cancel")
	_check(not menu.visible and _moon._route.is_empty(), "Cancel doesn't walk.")
	_click(point)
	_check(_moon._mining_target == spire and not menu.visible, "Left-click mines directly.")
	_check(_moon._marker.visible and _moon._marker._color == Marker.INTERACT_COLOR
			and _moon._marker.position == point.round(), "Red X at the clicked rock face.")
	var hit := _moon._pick(point)
	var goal := Vector2(hit.position.x, hit.position.z)
	var start := _moon._player.position
	var walk := _moon._navigation.path(Vector2(start.x, start.z), goal)
	_click(point, MOUSE_BUTTON_RIGHT)
	_choose("Walk")
	_check(_moon._route == walk and _moon._mining_target == null, "Walk here overrides mining.")
	_check(_moon._marker._color == Marker.WALK_COLOR, "Walk here still flashes blue.")

	var shelf := _moon.get_node("Shelf") as MeshInstance3D
	_click(camera.unproject_position(shelf.position + Vector3.UP))
	_check(_moon._mining_target == null and _moon._marker._color == Marker.WALK_COLOR
			and _moon._route != walk, "Left-click still walks to an ordinary rock.")

	# Pick an unrelated destination and examine the rock while moving toward it.
	_click(camera.unproject_position(Vector3(-2.5, 0, -2.5)))
	var route := _moon._route.duplicate()
	_click(point, MOUSE_BUTTON_RIGHT)
	_moon._process(0.1)
	var before := _moon._player.transform
	_choose("Examine")
	_check(not menu.visible and _moon._message.visible, "Description appears immediately.")
	_check(_moon._message.text == spire.get("description"), "Show the chosen rock's description.")
	_check(_moon._marker._color == Marker.INTERACT_COLOR, "Examine flashes red.")
	_check(_moon._player.transform == before and _moon._route == route, "Keep walking unchanged.")
	for i in 150:
		_moon._process(1.0 / 60.0)
	var pos := _moon._player.position
	_check(Vector2(pos.x, pos.z).is_equal_approx(route[-1]), "Reach the original destination.")
	quit(_failures)


func _choose(row: String) -> void:
	var button := _moon._menu.get_node("Rows/" + row) as Button
	_click(button.get_global_rect().get_center())


func _click(point: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	_button(point, button, true)
	_button(point, button, false)


func _button(point: Vector2, button: MouseButton, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.button_mask = (1 << (button - 1)) if pressed else 0
	event.position = point
	event.pressed = pressed
	root.push_input(event, true)


func _move(point: Vector2, delta: Vector2, mask := 0) -> void:
	var event := InputEventMouseMotion.new()
	event.position = point
	event.relative = delta
	event.button_mask = mask
	root.push_input(event, true)


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failures += 1
		push_error(message)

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
	var camera := root.get_camera_3d()
	var spire := _moon.get_node("Spire") as MeshInstance3D
	var point := camera.unproject_position(spire.position + Vector3.UP)
	var hover := InputEventMouseMotion.new()
	hover.position = point
	root.push_input(hover, true)
	_advance(1)
	_check(_moon._hint.visible, "Hover shows the action.")
	_moon._rig.rotation.y = PI
	_advance(1)
	_check(not _moon._hint.visible, "Turning away clears hover under a stationary mouse.")
	_moon._rig.rotation.y = 0.0

	_click(point)
	_check(_moon._marker._color == Marker.INTERACT_COLOR, "Inspection flashes red.")
	_advance(15)
	_check(not _moon._message.visible and not _moon._hint.visible, "Wait for arrival.")
	var cancel := InputEventKey.new()
	cancel.physical_keycode = KEY_W
	cancel.pressed = true
	root.push_input(cancel, true)
	_advance(150)
	_check(_moon._route.is_empty() and not _moon._message.visible, "WASD cancels inspection.")

	_click(camera.unproject_position(spire.position + Vector3.UP))
	var shelf := _moon.get_node("Shelf") as MeshInstance3D
	_click(camera.unproject_position(shelf.position + Vector3.UP * 0.5))
	_check(_moon._marker._color == Marker.WALK_COLOR, "The ordinary rock still flashes blue.")
	_advance(180)
	_check(not _moon._message.visible and _moon._inspection == null, "Walking replaces inspection.")

	_click(camera.unproject_position(spire.position + Vector3.UP))
	_advance(240)
	var stop := _moon._player.position
	var toward := spire.position - stop
	var facing := _moon._player.rotation.y - Moon.MODEL_YAW
	_check(_moon._message.visible and not _moon._message.text.is_empty(), "Read on arrival.")
	_check(absf(angle_difference(facing, atan2(toward.x, toward.z))) < 0.001, "Face the rock.")
	_check(stop.distance_to(spire.position) < 2.0 and stop.x < spire.position.x, "Stop nearby.")
	_click(camera.unproject_position(spire.position + Vector3.UP))
	_advance(2)
	_check(_moon._player.position.is_equal_approx(stop), "Re-inspecting keeps the same stance.")
	_check(_moon._message.visible, "Re-inspecting shows the message again.")
	quit(_failures)


func _advance(frames: int) -> void:
	for i in frames:
		_moon._process(1.0 / 60.0)


func _click(point: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = point
	event.pressed = true
	root.push_input(event, true)
	event.pressed = false
	root.push_input(event, true)


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failures += 1
		push_error(message)

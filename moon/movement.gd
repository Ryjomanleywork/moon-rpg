extends Node3D
## Move to a clicked point on the moon or steer directly with WASD.

const Boulder := preload("res://moon/boulder.gd")
const RockNavigation := preload("res://moon/rock_navigation.gd")
const SPEED := 3.0  # World units per second.
const STRIDE_LENGTH := 2.0  # Two steps per loop, measured in world units.
const TURN_RATE := deg_to_rad(900.0)
# In the relaxed Blender pose the torso faces 26 degrees left of local +Z.
const MODEL_YAW := deg_to_rad(26.0)
const BOOT_INSET := 0.018  # Rest the soles just below the terrain at the pivot.
const EDGE_MARGIN := 0.5  # Keep the colonist's boots inside the terrain.
const LIMIT := preload("res://moon/surface.gd").HALF_SIZE - EDGE_MARGIN

var _navigation := RockNavigation.new()
var _click_mesh := TriangleMesh.new()
var _route := PackedVector2Array()

@onready var _player: Node3D = $Colonist
@onready var _animation: AnimationPlayer = $Colonist/AnimationPlayer
@onready var _rig: Node3D = $CameraRig
@onready var _marker := $ClickMarker
@onready var _ground: TriangleMesh = $Surface.mesh.generate_triangle_mesh()
@onready var _facing := _player.rotation.y


func _ready() -> void:
	# Pick the visible surface of each rock instead of the ground behind it.
	var faces: PackedVector3Array = $Surface.mesh.get_faces()
	for child in get_children():
		if child is Boulder:
			var rock_faces: PackedVector3Array = child.transform * child.mesh.get_faces()
			_navigation.add_rock(rock_faces)
			faces.append_array(rock_faces)
	_navigation.build()
	_click_mesh.create_from_faces(faces)

	# Use this frame's camera yaw, even while turning and walking together.
	process_priority = _rig.process_priority + 1
	_marker.process_priority = process_priority + 1
	_animation.process_priority = process_priority + 1
	_animation.play(&"RESET", 0.0, 0.0)
	_place_player(Vector2(_player.position.x, _player.position.z))
	_rig.position = _player.position


func _unhandled_input(event: InputEvent) -> void:
	# Even a tap between frames cancels the trip.
	if event is InputEventKey and event.pressed:
		if event.physical_keycode in [KEY_W, KEY_A, KEY_S, KEY_D]:
			_cancel_route()
		return
	if not event is InputEventMouseButton or not event.pressed:
		return
	if event.button_index != MOUSE_BUTTON_LEFT or event.alt_pressed or event.ctrl_pressed:
		return
	if event.button_mask & (MOUSE_BUTTON_MASK_MIDDLE | MOUSE_BUTTON_MASK_RIGHT):
		return

	# Pick once on press so turning the camera doesn't change the destination.
	var camera := get_viewport().get_camera_3d()
	var origin := to_local(camera.project_ray_origin(event.position))
	var ray := global_basis.inverse() * camera.project_ray_normal(event.position)
	var hit := _click_mesh.intersect_ray(origin, ray)
	if hit.is_empty():
		return
	var goal := Vector2(hit.position.x, hit.position.z).clampf(-LIMIT, LIMIT)
	_route = _navigation.path(Vector2(_player.position.x, _player.position.z), goal)
	# The final point may be on the edge of a rock or at the map boundary.
	if not _route.is_empty():
		var destination := _ground_at(_route[-1])
		if not destination.is_empty():
			_marker.flash(to_global(destination.position))
	get_viewport().set_input_as_handled()


func _cancel_route() -> void:
	_route.clear()
	_marker.clear()


func _process(delta: float) -> void:
	var x := int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A))
	var z := int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W))
	var input := Vector2(x, z)
	var current := Vector2(_player.position.x, _player.position.z)
	var next_point := current
	var distance := SPEED * delta
	if input != Vector2.ZERO:
		_cancel_route()
		var direction := input.normalized().rotated(-_rig.rotation.y)
		next_point = _navigation.slide(current, direction * distance).clampf(-LIMIT, LIMIT)
	elif not _route.is_empty():
		next_point = _follow_route(current, distance)

	var motion := next_point - current
	var moving := not motion.is_zero_approx()
	if moving:
		_place_player(next_point)
		_facing = atan2(motion.x, motion.y) + MODEL_YAW

	# Slow the stride to match the part of the input that slides along a face.
	_animation.speed_scale = 1.0
	if moving and input != Vector2.ZERO:
		_animation.speed_scale = minf(motion.length() / distance, 1.0)
	_update_walk(moving)
	var yaw := rotate_toward(_player.rotation.y, _facing, TURN_RATE * delta)
	_player.rotation.y = wrapf(yaw, -PI, PI)
	# Keep the player centered horizontally and soften height changes at crater rims.
	_rig.position.x = _player.position.x
	_rig.position.z = _player.position.z
	_rig.position.y = lerpf(_rig.position.y, _player.position.y, 1.0 - exp(-12.0 * delta))


func _follow_route(point: Vector2, remaining: float) -> Vector2:
	# Carry unused distance around corners so short segments don't slow the walk.
	while not _route.is_empty():
		var distance := point.distance_to(_route[0])
		if distance > remaining:
			return point.move_toward(_route[0], remaining)
		remaining -= distance
		point = _route[0]
		_route.remove_at(0)
	return point


func _update_walk(moving: bool) -> void:
	if moving == (_animation.current_animation == &"Walk"):
		return
	if moving:
		var duration := _animation.get_animation(&"Walk").length
		_animation.play(&"Walk", 0.10, SPEED * duration / STRIDE_LENGTH)
		# Start with the right boot planted, matching the relaxed stance.
		_animation.seek(0.65 * duration)
	else:
		_animation.play(&"RESET", 0.10, 0.0)


func _ground_at(point: Vector2) -> Dictionary:
	# Sample the actual triangles, including the sloping sides of both craters.
	return _ground.intersect_ray(Vector3(point.x, 5.0, point.y), Vector3.DOWN)


func _place_player(point: Vector2) -> void:
	var hit := _ground_at(point)
	if not hit.is_empty():
		_player.position = hit.position - Vector3.UP * BOOT_INSET

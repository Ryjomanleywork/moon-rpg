extends Node3D
## Free movement in the camera's horizontal plane, with a short settle on release.

const SPEED := 3.0  # One world unit per tile.
const SETTLE_TIME := 0.16
const TURN_RATE := deg_to_rad(900.0)
# In the relaxed Blender pose the torso faces 26 degrees left of local +Z.
const MODEL_YAW := deg_to_rad(26.0)
const BOOT_INSET := 0.018  # Rest the soles just below the terrain at the pivot.
const LIMIT := preload("res://moon/surface.gd").HALF_SIZE - 0.5

@onready var _player: Node3D = $Colonist
@onready var _rig: Node3D = $CameraRig
@onready var _ground: TriangleMesh = $Surface.mesh.generate_triangle_mesh()
@onready var _facing := _player.rotation.y

var _release_point := Vector2.ZERO
var _settle_time := SETTLE_TIME


func _ready() -> void:
	# Use this frame's camera yaw, even while turning and walking together.
	process_priority = _rig.process_priority + 1
	_place_player(Vector2(_player.position.x, _player.position.z))
	_rig.position = _player.position


func _process(delta: float) -> void:
	var x := int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A))
	var z := int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W))
	var input := Vector2(x, z)
	if input != Vector2.ZERO:
		var direction := input.normalized().rotated(-_rig.rotation.y)
		var current := Vector2(_player.position.x, _player.position.z)
		_release_point = (current + direction * SPEED * delta).clampf(-LIMIT, LIMIT)
		_settle_time = 0.0
		_facing = atan2(direction.x, direction.y) + MODEL_YAW
		_place_player(_release_point)
	elif _settle_time < SETTLE_TIME:
		# The terrain spans -16 to +16. Tile centers run from -15.5 to +15.5.
		var center := _release_point.floor() + Vector2(0.5, 0.5)
		_settle_time = minf(_settle_time + delta, SETTLE_TIME)
		var weight := smoothstep(0.0, SETTLE_TIME, _settle_time)
		_place_player(_release_point.lerp(center, weight))

	var yaw := rotate_toward(_player.rotation.y, _facing, TURN_RATE * delta)
	_player.rotation.y = wrapf(yaw, -PI, PI)
	# Keep the player centered horizontally and soften height changes at crater rims.
	_rig.position.x = _player.position.x
	_rig.position.z = _player.position.z
	_rig.position.y = lerpf(_rig.position.y, _player.position.y, 1.0 - exp(-12.0 * delta))


func _place_player(point: Vector2) -> void:
	# Sample the actual triangles, including the sloping sides of both craters.
	var hit := _ground.intersect_ray(Vector3(point.x, 5.0, point.y), Vector3.DOWN)
	if not hit.is_empty():
		_player.position = hit.position - Vector3.UP * BOOT_INSET

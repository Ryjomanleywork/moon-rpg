extends Node3D
## A visual proxy only. Its animations never award items or drive the camera.

const COLONIST := preload("res://characters/colonist.glb")
const FONT := preload("res://fonts/Jersey10-Regular.ttf")
const Pickaxe := preload("res://characters/pickaxe.gd")

var _model: Node3D = COLONIST.instantiate()
var _animation: AnimationPlayer
var _pick: MeshInstance3D
var _pickaxes: Dictionary
var _equipped := ""
var _swing_speed := 1.0
var _tag := Label.new()
var _ground: TriangleMesh
var _goal := Vector2.INF
var _yaw := 0.0
var _action := ""


func setup(id: int, ground: TriangleMesh, pickaxes: Dictionary) -> void:
	_ground = ground
	_pickaxes = pickaxes
	add_child(_model)
	_animation = _model.get_node("AnimationPlayer")
	_animation.add_animation_library(&"console", preload("res://characters/console.tres"))
	_animation.add_animation_library(&"run", preload("res://characters/sprint.tres"))
	_pick = _model.get_node("Rig/Skeleton3D/LunarPick")
	_tag.text = "Pilot %d" % id
	_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tag.z_index = -1  # Keep nameplates behind the pack and option menus.
	_tag.add_theme_font_override("font", FONT)
	_tag.add_theme_font_size_override("font_size", 20)
	_tag.add_theme_color_override("font_color", Color("95d6eb"))
	_tag.add_theme_color_override("font_outline_color", Color("080f19"))
	_tag.add_theme_constant_override("outline_size", 4)
	add_child(_tag)


func update_pose(state: Dictionary) -> void:
	var first := _goal == Vector2.INF
	_goal = Vector2(state.x, state.z)
	_yaw = state.yaw
	if first:
		_place(_goal)
		rotation.y = _yaw
	var tool: String = state.get("equipped", "")
	var changed := _equipped != tool
	if changed:
		_equipped = tool
		Pickaxe.fit(_pick, tool)
		_swing_speed = _pickaxes.lunar_pickaxe.seconds / _pickaxes[tool].seconds
	if _action == state.action and not (changed and _action == "Mine"):
		return
	_action = state.action
	_pick.visible = _action == "Mine"
	match _action:
		"Sprint":
			_animation.play(&"run/Sprint", 0.10)
		"Walk":
			_animation.play(&"Walk", 0.10, 1.5 * _animation.get_animation(&"Walk").length)
		"Mine":
			_animation.play(&"Mine", 0.10, _swing_speed)
		"Refine":
			_animation.play(&"console/Refine", 0.16)
		_:
			_animation.play(&"RESET", 0.10, 0.0)


func _process(delta: float) -> void:
	var here := Vector2(position.x, position.z)
	if here != _goal:
		_place(here.move_toward(_goal, delta * (6.2 if _action == "Sprint" else 3.1)))
	rotation.y = rotate_toward(rotation.y, _yaw, delta * deg_to_rad(900))
	if _action == "Mine" and not _animation.is_playing():
		_animation.play(&"Mine", 0.0, _swing_speed)
	var camera := get_viewport().get_camera_3d()
	var head := global_position + Vector3.UP * 2.05
	_tag.visible = not camera.is_position_behind(head)
	_tag.position = (camera.unproject_position(head) - _tag.size * Vector2(0.5, 1)).round()


func _place(point: Vector2) -> void:
	var hit := _ground.intersect_ray(Vector3(point.x, 5.0, point.y), Vector3.DOWN)
	if not hit.is_empty():
		position = hit.position - Vector3.UP * 0.018

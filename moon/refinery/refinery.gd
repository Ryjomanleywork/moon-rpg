@tool
extends "res://moon/building.gd"

const Model := preload("res://moon/refinery/refinery_model.gd")
const W := Model.HALF_WIDTH
const D := Model.HALF_DEPTH
const BOUNDS := Rect2(-W, -D, 2 * W, 2 * D)
# Solid envelopes keep a line of sight through gaps in the pipes from
# repeatedly bringing the whole structure back during an orbit.
const SHELL := AABB(Vector3(-W, 0, -D), Vector3(2 * W, 4.68, 2 * D))
const CANOPY := AABB(Vector3(-2.88, 2.22, 5.0), Vector3(5.76, 1.65, 0.9))
const EXHAUST := AABB(Vector3(-5.13, 4.19, -4.0), Vector3(10.26, 5.55, 3.28))

var _plant: MeshInstance3D


func _ready() -> void:
	_build_shell(Model, SHELL, [CANOPY, EXHAUST])
	_plant = _section("Kiln", Model.machinery())
	_entrance_sign("REFINERY", Vector3(0, 3.25, 5.80), 0.012)
	_lamp(Vector3(0, 2.07, 5.36), Color("9bddff"), 3.35, 1.5)
	_lamp(Vector3(0, 1.54, 0.1), Color("ff7726"), 3.7, 3.8)
	# Keep the loading area legible under the fixed roof shadow.
	var work_light := SpotLight3D.new()
	work_light.position = Vector3(0, 3.25, 1.9)
	work_light.rotation_degrees.x = -90
	work_light.light_color = Color("d6e5ff")
	work_light.light_energy = 4.0
	work_light.spot_angle = 70.0
	work_light.spot_range = 6.0
	add_child(work_light)


func add_barriers(nav: Navigation) -> void:
	super(nav)
	_barrier(nav, Model.PLANT)


func desk_position(desk: int) -> Vector2:
	var offset := -1.98 if desk == 1 else (1.98 if desk == 2 else 0.0)
	return Vector2(position.x + offset, position.z + 0.42)


func _desk_at(part: MeshInstance3D, point: Vector3) -> int:
	if _roof.visible or part != _plant:
		return 0
	return 3 if absf(point.x) <= Model.MOUTH else (1 if point.x < 0 else 2)

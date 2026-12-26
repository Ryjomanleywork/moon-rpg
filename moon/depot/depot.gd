@tool
extends "res://moon/building.gd"

const Model := preload("res://moon/depot/depot_model.gd")
const ID := 6
const W := Model.HALF_WIDTH
const D := Model.HALF_DEPTH
const SHELL := AABB(Vector3(-W, 0, -D), Vector3(2 * W, 4.05, 2 * D))
const AWNING := AABB(Vector3(-2.75, 2.68, D), Vector3(5.50, 1.15, 0.98))

var _lockers: MeshInstance3D


func _ready() -> void:
	_build_shell(Model, SHELL, [AWNING])
	_entrance_sign("CARGO DEPOT", Vector3(0, 3.25, 4.41), 0.009)
	_lockers = _section("Lockers", Model.lockers())
	_lamp(Vector3(0, 2.55, -0.25), Model.ICE, 4.7, 2.3)
	_lamp(Vector3(0, 2.36, D + 0.44), Model.ICE, 3.1, 1.3)


func add_barriers(nav: Navigation) -> void:
	super(nav)
	_barrier(nav, Model.BANK)


func stand(pilot_id := 0) -> Vector2:
	var x := 0.0 if not pilot_id else (-0.72 if pilot_id % 2 else 0.72)
	return Vector2(position.x + x, position.z + Model.BANK.end.y + 0.6)


func _desk_at(part: MeshInstance3D, _point: Vector3) -> int:
	return ID if part == _lockers and not _roof.visible else 0

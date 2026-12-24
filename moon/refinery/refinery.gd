@tool
extends Node3D
## A single shared room. Only the local view changes as a pilot enters.

const Model := preload("res://moon/refinery/refinery_model.gd")
const Navigation := preload("res://moon/rock_navigation.gd")
const FONT := preload("res://fonts/Jersey10-Regular.ttf")
const W := Model.HALF_WIDTH
const D := Model.HALF_DEPTH
const DOOR := Model.DOOR
const T := Model.WALL
const BOUNDS := Rect2(-W, -D, 2 * W, 2 * D)
const SHELL := AABB(Vector3(-W, 0, -D), Vector3(2 * W, 3.85, 2 * D))
const ENTRY := Vector3(0, Model.DECK, D - 2.0)
const EXIT := Vector3(0, 0, D + 2.0)

var _metal := ShaderMaterial.new()
var _roof: MeshInstance3D
var _walls: Array[MeshInstance3D] = []
var _base: MeshInstance3D
var _plant: MeshInstance3D
var _surfaces: Dictionary[MeshInstance3D, TriangleMesh] = {}
var _inside := false


func _ready() -> void:
	_metal.shader = preload("res://moon/refinery/metal.gdshader")
	_section("Floor", Model.floor_plate(), false)
	_section("Footing", Model.sill())
	_base = _section("KilnBase", Model.machinery(false))
	_plant = _section("Kiln", Model.machinery(true))
	for side in 4:
		_walls.append(_section(["Front", "East", "Back", "West"][side], Model.wall(side)))
	_roof = _section("Roof", Model.roof())
	var sign := Label3D.new()
	sign.name = "Sign"
	sign.text = "REFINERY"
	sign.font = FONT
	sign.font_size = 96
	sign.pixel_size = 0.012
	sign.position = Vector3(0, 3.25, 5.80)
	sign.outline_size = 0
	sign.modulate = Color("ffdf9a")
	sign.shaded = false
	_roof.add_child(sign)
	_lamp(_roof, Vector3(0, 2.07, 5.36), Color("9bddff"), 3.35, 1.5)
	_lamp(self, Vector3(0, 1.53, 0.16), Color("ff6d20"), 3.55, 2.9)


func _lamp(parent: Node3D, at: Vector3, tint: Color, radius: float, energy: float) -> void:
	var light := OmniLight3D.new()
	light.position = at
	light.omni_range = radius
	light.light_energy = energy
	light.light_color = tint
	parent.add_child(light)


func _section(title: String, mesh: ArrayMesh, pickable := true) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = title
	part.mesh = mesh
	part.material_override = _metal
	add_child(part)
	if pickable and not Engine.is_editor_hint():
		_surfaces[part] = mesh.generate_triangle_mesh()
	return part


func add_barriers(nav: Navigation) -> void:
	var origin := Vector2(position.x, position.z)
	for rect: Rect2 in [Rect2(-W, -D, 2 * W, T), Rect2(-W, -D, T, 2 * D), Rect2(W - T, -D, T, 2 * D),
			Rect2(-W, D - T, W - DOOR, T), Rect2(DOOR, D - T, W - DOOR, T),
			Rect2(-DOOR - 0.7, D - 0.2, 0.7, 0.66), Rect2(DOOR, D - 0.2, 0.7, 0.66), Model.PLANT]:
		nav.add_barrier(Rect2(origin + rect.position, rect.size))


func deck_faces() -> PackedVector3Array:
	# Use the same deck height for boots, dropped items, picking and remote pilots.
	var faces := PackedVector3Array()
	for r: Rect2 in [BOUNDS, Rect2(-1.84, 4.56, 3.68, 1.64)]:
		var a := Vector3(r.position.x, Model.DECK, r.position.y)
		var b := Vector3(r.end.x, Model.DECK, r.position.y)
		var c := Vector3(r.end.x, Model.DECK, r.end.y)
		var d := Vector3(r.position.x, Model.DECK, r.end.y)
		faces.append_array([a, b, c, a, c, d])
	return transform * faces


func update_view(pilot: Vector3, camera: Vector3) -> void:
	var feet := pilot - position
	var eye := camera - position
	var p := Vector2(feet.x, feet.z)
	# Hysteresis keeps the canopy from flickering at the threshold.
	_inside = BOUNDS.has_point(p) or (absf(p.x) < DOOR and feet.z >= D
			and feet.z < D + (1.04 if _inside else 0.52))
	var target := feet + Vector3.UP * 0.42
	# A high orbit can clear the walls but still pass through an exhaust stack.
	var cut := _inside or SHELL.grow(0.25).intersects_segment(target, eye) != null
	_roof.visible = not (cut or _blocks(_roof, feet, eye) or _blocks(_walls[0], feet, eye))
	for i in 4:
		var out := Vector3.BACK.rotated(Vector3.UP, i * PI / 2)
		# Include wall liners and pipes when the camera is close to the pilot.
		var inner := (D if i % 2 == 0 else W) - T - 0.3
		_walls[i].visible = _roof.visible or (out.dot(eye) < inner and out.dot(feet) < inner)
	_plant.visible = _roof.visible or not _blocks(_plant, feet, eye)


func _blocks(part: MeshInstance3D, feet: Vector3, eye: Vector3) -> bool:
	if part.get_aabb().grow(0.35).intersects_segment(feet + Vector3.UP * 0.4, eye) == null:
		return false
	var across := (eye - feet).cross(Vector3.UP).normalized() * 0.24
	for offset: Vector3 in [Vector3.ZERO, across, -across]:
		if _surfaces[part].intersect_segment(eye, feet + Vector3.UP * 0.42 + offset):
			return true
	return not _surfaces[part].intersect_segment(eye, feet + Vector3.UP * 1.7).is_empty()


func desk_position(desk: int) -> Vector2:
	return Vector2(position.x + (-1.98 if desk == 1 else 1.98), position.z + 0.42)


func pick(origin: Vector3, ray: Vector3, world_hit: Dictionary) -> Dictionary:
	var nearest := origin.distance_squared_to(world_hit.position) if world_hit else INF
	var best := world_hit
	for part in _surfaces:
		if not part.visible:
			continue
		var hit := _surfaces[part].intersect_ray(origin - position, ray)
		if hit.is_empty():
			continue
		var point: Vector3 = hit.position + position
		if origin.distance_squared_to(point) < nearest:
			nearest = origin.distance_squared_to(point)
			best = {"position": point, "face_index": -1}
			if _inside and part in [_plant, _base]:
				best["desk"] = 1 if point.x < position.x else 2
	if best:
		# The lit apron is a generous target in either direction.
		var p: Vector3 = best.position - position
		if _inside and absf(p.x) < DOOR and p.z >= D and p.z <= D + 1.21:
			best["destination"] = EXIT + position
		elif not _inside and absf(p.x) < DOOR + 0.32 and p.z >= D - 2.1 and p.z <= D + 1.21:
			best["destination"] = ENTRY + position
	return best

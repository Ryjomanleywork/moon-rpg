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
# Solid envelopes keep a line of sight through gaps in the pipes from
# repeatedly bringing the whole structure back during an orbit.
const SHELL := AABB(Vector3(-W, 0, -D), Vector3(2 * W, 4.68, 2 * D))
const CANOPY := AABB(Vector3(-2.88, 2.22, 5.0), Vector3(5.76, 1.65, 0.9))
const EXHAUST := AABB(Vector3(-5.13, 4.19, -4.0), Vector3(10.26, 5.55, 3.28))
const CLEARANCE := 0.30
const RETURN_MARGIN := 0.28
const ENTRY := Vector3(0, Model.DECK, D - 2.0)
const EXIT := Vector3(0, 0, D + 2.0)

var _metal := ShaderMaterial.new()
var _roof: MeshInstance3D
var _walls: Array[MeshInstance3D] = []
var _corners: Array[MeshInstance3D] = []
var _wall_bounds: Array[AABB] = []
var _plant: MeshInstance3D
var _surfaces: Dictionary[MeshInstance3D, TriangleMesh] = {}
var _inside := false


func _ready() -> void:
	_metal.shader = preload("res://moon/refinery/metal.gdshader")
	_section("Floor", Model.floor_plate(), false)
	_section("Footing", Model.sill())
	# The entire furnace stays solid. Only the building shell cuts away.
	_plant = _section("Kiln", Model.machinery())
	for side in 4:
		_walls.append(_shell_section(["Front", "East", "Back", "West"][side], Model.wall(side)))
		_corners.append(_shell_section("Corner%d" % side, Model.corner(side)))
	# A sightline through a post must cut away both of its adjoining walls.
	for i in 4:
		var bounds := _walls[i].get_aabb().merge(_corners[i - 1].get_aabb())
		_wall_bounds.append(bounds.merge(_corners[i].get_aabb()))
	_roof = _shell_section("Roof", Model.roof())
	_entrance_sign()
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


func _entrance_sign() -> void:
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


func _lamp(at: Vector3, tint: Color, radius: float, energy: float) -> void:
	var light := OmniLight3D.new()
	light.position = at
	light.omni_range = radius
	light.light_energy = energy
	light.light_color = tint
	add_child(light)


func _shell_section(title: String, mesh: ArrayMesh) -> MeshInstance3D:
	# Cutaways must not switch sunlight on and off across the floor. Share the
	# same mesh between the removable surface and a permanent shadow caster.
	var part := _section(title, mesh)
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shadow := MeshInstance3D.new()
	shadow.name = title + "Shadow"
	shadow.mesh = mesh
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	add_child(shadow)
	return part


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
	var margin := CLEARANCE if _roof.visible else CLEARANCE + RETURN_MARGIN
	# Leave the roof up when walking alongside the building looking inward.
	var shell_pad := clampf(maxf(absf(p.x) - W, absf(p.y) - D) - 0.02, CLEARANCE, margin)
	_roof.visible = not (_inside or SHELL.grow(shell_pad).intersects_segment(target, eye) != null
			or CANOPY.grow(margin).intersects_segment(target, eye) != null
			or EXHAUST.grow(margin).intersects_segment(target, eye) != null)
	for i in 4:
		var out := Vector3.BACK.rotated(Vector3.UP, i * PI / 2)
		# Include wall liners and pipes when the camera is close to the pilot.
		var inner := (D if i % 2 == 0 else W) - T - 0.3
		if _roof.visible:
			_walls[i].show()
		elif _inside:
			if not _walls[i].visible:
				inner -= RETURN_MARGIN
			_walls[i].visible = out.dot(eye) < inner and out.dot(feet) < inner
		else:
			# Outside, only cut walls actually between the camera and pilot.
			var clearance := CLEARANCE if _walls[i].visible else CLEARANCE + RETURN_MARGIN
			_walls[i].visible = _wall_bounds[i].grow(clearance).intersects_segment(target, eye) == null
	# Keep the same end post in place when either adjoining wall cuts away.
	for i in 4:
		_corners[i].visible = _walls[i].visible or _walls[(i + 1) % 4].visible


func desk_position(desk: int) -> Vector2:
	var offset := -1.98 if desk == 1 else (1.98 if desk == 2 else 0.0)
	return Vector2(position.x + offset, position.z + 0.42)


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
			if not _roof.visible and part == _plant:
				var x := point.x - position.x
				best["desk"] = 3 if absf(x) <= Model.MOUTH else (1 if x < 0 else 2)
	if best:
		# The lit apron is a generous target in either direction.
		var p: Vector3 = best.position - position
		if _inside and absf(p.x) < DOOR and p.z >= D and p.z <= D + 1.21:
			best["destination"] = EXIT + position
		elif not _inside and absf(p.x) < DOOR + 0.32 and p.z >= D - 2.1 and p.z <= D + 1.21:
			best["destination"] = ENTRY + position
	return best

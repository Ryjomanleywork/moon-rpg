@tool
extends Node3D
## Common entrance, collision and camera cutaway for a walk-in lunar building.
## Rooms face +Z. Each supplies its own shell meshes, fixtures and click targets.

const Navigation := preload("res://moon/rock_navigation.gd")
const FONT := preload("res://fonts/Jersey10-Regular.ttf")
const CLEARANCE := 0.30
const RETURN_MARGIN := 0.28

var _bounds: Rect2
var _door: float
var _thickness: float
var _deck: float
var _shell: AABB
var _overhangs: Array[AABB]
var _metal := ShaderMaterial.new()
var _roof: MeshInstance3D
var _walls: Array[MeshInstance3D] = []
var _corners: Array[MeshInstance3D] = []
var _wall_bounds: Array[AABB] = []
var _surfaces: Dictionary[MeshInstance3D, TriangleMesh] = {}
var _inside := false


func _build_shell(model: GDScript, shell: AABB, overhangs: Array[AABB]) -> void:
	_shell = shell
	_overhangs = overhangs
	_bounds = Rect2(shell.position.x, shell.position.z, shell.size.x, shell.size.z)
	_door = model.DOOR
	_thickness = model.WALL
	_deck = model.DECK
	_metal.shader = preload("res://moon/refinery/metal.gdshader")
	_section("Floor", model.floor_plate(), false)
	_section("Footing", model.sill())
	for side in 4:
		_walls.append(_shell_section(["Front", "East", "Back", "West"][side], model.wall(side)))
		_corners.append(_shell_section("Corner%d" % side, model.corner(side)))
	# A sightline through a post must cut away both of its adjoining walls.
	for i in 4:
		var bounds := _walls[i].get_aabb().merge(_corners[i - 1].get_aabb())
		_wall_bounds.append(bounds.merge(_corners[i].get_aabb()))
	_roof = _shell_section("Roof", model.roof())


func _entrance_sign(title: String, at: Vector3, scale_per_pixel: float) -> void:
	var sign := Label3D.new()
	sign.name = "Sign"
	sign.text = title
	sign.font = FONT
	sign.font_size = 96
	sign.pixel_size = scale_per_pixel
	sign.position = at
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
	var w := _bounds.end.x
	var d := _bounds.end.y
	var t := _thickness
	for rect: Rect2 in [Rect2(-w, -d, 2 * w, t), Rect2(-w, -d, t, 2 * d), Rect2(w - t, -d, t, 2 * d),
			Rect2(-w, d - t, w - _door, t), Rect2(_door, d - t, w - _door, t),
			Rect2(-_door - 0.7, d - 0.2, 0.7, 0.66), Rect2(_door, d - 0.2, 0.7, 0.66)]:
		_barrier(nav, rect)


func _barrier(nav: Navigation, rect: Rect2) -> void:
	nav.add_barrier(Rect2(Vector2(position.x, position.z) + rect.position, rect.size))


func deck_faces() -> PackedVector3Array:
	# Use the same deck height for boots, dropped items, picking and remote pilots.
	var faces := PackedVector3Array()
	for r: Rect2 in [_bounds, Rect2(-_door - 0.04, _bounds.end.y - 0.44, _door * 2 + 0.08, 1.64)]:
		var a := Vector3(r.position.x, _deck, r.position.y)
		var b := Vector3(r.end.x, _deck, r.position.y)
		var c := Vector3(r.end.x, _deck, r.end.y)
		var d := Vector3(r.position.x, _deck, r.end.y)
		faces.append_array([a, b, c, a, c, d])
	return transform * faces


func update_view(pilot: Vector3, camera: Vector3) -> void:
	var w := _bounds.end.x
	var d := _bounds.end.y
	var feet := pilot - position
	var eye := camera - position
	var p := Vector2(feet.x, feet.z)
	# Hysteresis keeps the canopy from flickering at the threshold.
	_inside = _bounds.has_point(p) or (absf(p.x) < _door and feet.z >= d
			and feet.z < d + (1.04 if _inside else 0.52))
	var target := feet + Vector3.UP * 0.42
	var margin := CLEARANCE if _roof.visible else CLEARANCE + RETURN_MARGIN
	# Leave the roof up when walking alongside the building looking inward.
	var shell_pad := clampf(maxf(absf(p.x) - w, absf(p.y) - d) - 0.02, CLEARANCE, margin)
	_roof.visible = not (_inside or _shell.grow(shell_pad).intersects_segment(target, eye) != null)
	for box in _overhangs:
		if box.grow(margin).intersects_segment(target, eye) != null:
			_roof.hide()
			break
	for i in 4:
		var out := Vector3.BACK.rotated(Vector3.UP, i * PI / 2)
		# Include wall liners and pipes when the camera is close to the pilot.
		var inner := (d if i % 2 == 0 else w) - _thickness - 0.3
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


func _desk_at(_part: MeshInstance3D, _point: Vector3) -> int:
	return 0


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
			var desk := _desk_at(part, point - position)
			if desk:
				best["desk"] = desk
	if best:
		# Clicking the sign or lit threshold leads through the opening.
		var p: Vector3 = best.position - position
		var d := _bounds.end.y
		if _inside and absf(p.x) < _door and p.z >= d and p.z <= d + 1.21:
			best["destination"] = position + Vector3(0, 0, d + 2.0)
		elif not _inside and absf(p.x) < _door + 0.32 and p.z >= d - 2.1 and p.z <= d + 1.21:
			best["destination"] = position + Vector3(0, _deck, d - 2.0)
	return best

@tool
extends MeshInstance3D

const Boulder := preload("res://moon/boulder.gd")

# A broad basin bounded by escarpments, with the mine near the landing site.
const BOUNDS := Rect2(-108, -174, 234, 288)
const BASINS: Array[Vector3] = [
	Vector3(-11.5, -4.2, 2.85), Vector3(3.28, 1.7, 1.73), Vector3(10.8, -11.4, 1.9),
	Vector3(-15, -16, 3.1), Vector3(3.4, -36, 11.2), Vector3(19.8, -28.7, 2.3),
	Vector3(28.6, -5.4, 5.75), Vector3(54, -35.5, 4.8), Vector3(57.4, -14, 2.1),
	Vector3(-47.3, -23, 4.2), Vector3(-30.5, -9.7, 6.2), Vector3(-35, -48, 5.5),
	Vector3(5, -74, 7.4), Vector3(17, -81, 2.0), Vector3(53.5, -72.8, 4.3),
	Vector3(44, -87.6, 2.4), Vector3(82, -65, 12), Vector3(78, -43, 2.5),
	Vector3(-70, -101, 17), Vector3(-42, -119, 4.5), Vector3(-27, -87, 8.7),
	Vector3(45, -135, 15.6), Vector3(12, -145, 4.4), Vector3(97, -139, 7),
	Vector3(-65, 40, 13.1), Vector3(-81, 22, 3.0), Vector3(-22, 76, 9.2),
	Vector3(19, 31, 6.8), Vector3(70, 51, 18.6), Vector3(99, 22, 5.6),
	Vector3(-6, 19.7, 2.9), Vector3(3, 89, 3.8), Vector3(-76, -16, 7.2)
]
# Follow the rim to the ridge, with paths branching off at different heights.
const TRAILS := [
	[Vector2(0.5, -1), Vector2(-0.7, -6), Vector2(1.7, -13.3), Vector2(-4, -18.8),
		Vector2(-11, -21.6), Vector2(-17.3, -27.2), Vector2(-26.8, -29), Vector2(-31.5, -27.3), Vector2(-38, -30.4)],
	[Vector2(-26.8, -29), Vector2(-24.2, -31.1), Vector2(-24.5, -33.5)],
	[Vector2(-24.2, -31.1), Vector2(-29.7, -31.6), Vector2(-34.5, -30), Vector2(-38, -30.4)],
	[Vector2(-17.3, -27.2), Vector2(-18.5, -34.3), Vector2(-16, -40.5), Vector2(-16.6, -47),
		Vector2(-7, -55), Vector2(2.3, -54.6), Vector2(12, -59.6), Vector2(23, -58), Vector2(32, -63),
		Vector2(34.1, -70.6)],
	[Vector2(23, -58), Vector2(26.5, -50.6), Vector2(33.7, -45), Vector2(36.8, -32),
		Vector2(42.7, -25), Vector2(43, -21.5), Vector2(48, -20.7)],
	[Vector2(1.7, -13.3), Vector2(8, -16.8), Vector2(16, -14), Vector2(25, -15),
		Vector2(32, -19.9), Vector2(39, -19.5), Vector2(43, -21.5)],
	[Vector2(-5, -2.8), Vector2(0.3, -2), Vector2(3.5, -3.1)],
]
const PADS := [Rect2(25, -84, 18, 15), Rect2(-44, -41, 12, 13), Rect2(-29.6, -43, 10.2, 11.8), Rect2(43.5, -26.2, 9, 9)]
const RINGS: Array[float] = [0.27, 0.53, 0.74, 0.92, 1.04, 1.16, 1.38]
const PROFILE: Array[float] = [-0.145, -0.139, -0.112, 0.009, 0.102, 0.103, 0.061, 0.0]

var chart: ArrayMesh


# Keep generated geometry out of the scene file when saving in the editor.
func _validate_property(property: Dictionary) -> void:
	if property.name == "mesh":
		property.usage &= ~PROPERTY_USAGE_STORAGE


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3201
	var points := _sample_ground(rng)
	for basin in BASINS:
		_add_rings(points, basin, rng)
	var faces := Geometry2D.triangulate_delaunay(points)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var positions := PackedVector3Array()
	var colors := PackedColorArray()
	for p in points:
		var trail := _trail_distance(p)
		var height := _elevation(p, trail)
		positions.append(Vector3(p.x, height, p.y))
		colors.append(_dust_color(p, height, trail))

	# The minimap uses the exact same crater rims and regolith as the ground.
	if not Engine.is_editor_hint():
		var data := []
		data.resize(Mesh.ARRAY_MAX)
		data[Mesh.ARRAY_VERTEX] = points
		data[Mesh.ARRAY_INDEX] = faces
		data[Mesh.ARRAY_COLOR] = colors
		chart = ArrayMesh.new()
		chart.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)

	# Delaunay returns mixed windings. Face all triangles up.
	for i in range(0, faces.size(), 3):
		var a := faces[i]
		var b := faces[i + 1]
		var c := faces[i + 2]
		var normal := (positions[c] - positions[a]).cross(positions[b] - positions[a]).normalized()
		if normal.y < 0.0:
			var temp := c
			c = b
			b = temp
			normal = -normal
		var shade := rng.randf_range(-0.028, 0.028)
		surface.set_normal(normal)
		for index in [a, b, c]:
			surface.set_color(colors[index].lightened(shade))
			surface.add_vertex(positions[index])
		if rng.randf() < 0.155:
			_add_flecks(surface, rng, positions[a], positions[b], positions[c], colors[a])
	mesh = surface.commit()


# Ejecta gathers in short fans beyond the crater lips. Keep the low stones
# on a separate mesh so feet and click targets follow the terrain below.
func scatter_debris(ground: TriangleMesh) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1163
	var scatter := SurfaceTool.new()
	scatter.begin(Mesh.PRIMITIVE_TRIANGLES)
	for basin in BASINS:
		var center := Vector2(basin.x, basin.y)
		for fan in range(2 + int(basin.z * 0.64)):
			var dir := Vector2.from_angle(rng.randf_range(0, TAU))
			var start := center + dir * basin.z * rng.randf_range(1.08, 1.38)
			for j in rng.randi_range(5, 13):
				var spread := rng.randf_range(0.0, 1.0)
				var point := start + dir * spread * 2.6 + dir.orthogonal() * rng.randfn(0, 0.52)
				var size := rng.randf_range(0.12, 0.47) * (1.0 - spread * 0.72)
				_shard(scatter, ground, point, size, rng)
	for child in get_parent().get_children():
		if child is Boulder:
			var base := Vector2(child.position.x, child.position.z)
			var axis := rng.randf_range(0, TAU)
			for j in rng.randi_range(5, 11):
				var dir := Vector2.from_angle(axis + rng.randfn(0.0, 0.56))
				var point := base + dir * rng.randf_range(1.05, 2.1)
				_shard(scatter, ground, point, rng.randf_range(0.07, 0.29), rng)
	var debris := MeshInstance3D.new()
	debris.mesh = scatter.commit()
	debris.material_override = material_override
	add_child(debris)


func _shard(scatter: SurfaceTool, ground: TriangleMesh, p: Vector2, radius: float, rng: RandomNumberGenerator) -> void:
	for pad: Rect2 in PADS:
		if pad.has_point(p):
			return
	if _trail_distance(p) < 1.25:
		return
	var hit := ground.intersect_ray(Vector3(p.x, 5, p.y), Vector3.DOWN)
	if hit.is_empty():
		return
	var axis := Vector3.RIGHT.rotated(Vector3.UP, rng.randf_range(0.0, TAU)) * radius
	var cross := axis.cross(Vector3.UP) * rng.randf_range(0.43, 0.82)
	var up := Vector3.UP * radius
	var center: Vector3 = hit.position
	var crown := center + axis * 0.17 + up * rng.randf_range(0.33, 0.61)
	var tint := Color("686570").lerp(Color("b8ab99"), rng.randf())
	var ring := [center - axis, center - cross, center + axis, center + cross]
	for i in 4:
		var a: Vector3 = ring[i - 1] - up * 0.13
		var b: Vector3 = ring[i] - up * 0.13
		scatter.set_normal((b - crown).cross(a - crown).normalized())
		scatter.set_color(tint.darkened(0.29))
		scatter.add_vertex(a)
		scatter.add_vertex(b)
		scatter.set_color(tint)
		scatter.add_vertex(crown)


# Small angular flecks of exposed basalt, flush with the sloping ground.
func _add_flecks(surface: SurfaceTool, rng: RandomNumberGenerator,
		a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	var u := b - a
	var v := c - a
	var base := (a + b + c) / 3.0 + Vector3.UP * 0.004
	var size := minf(1.0, minf(u.length(), v.length()))
	var tangent := u.normalized() * size
	var bitangent := tangent.cross(v.cross(u).normalized())
	for i in rng.randi_range(2, 5):
		var x := tangent * rng.randf_range(0.025, 0.104)
		var y := bitangent * rng.randf_range(0.035, 0.087)
		var p := base + u * rng.randf_range(-0.22, 0.12) + v * rng.randf_range(-0.22, 0.12)
		surface.set_color(color.darkened(rng.randf_range(0.18, 0.36)))
		surface.add_vertex(p - x)
		surface.add_vertex(p + x)
		surface.add_vertex(p + y)
		surface.set_color(color.lightened(0.14))
		surface.add_vertex(p - x)
		surface.add_vertex(p - y * 0.90)
		surface.add_vertex(p + x)


func _sample_ground(rng: RandomNumberGenerator) -> PackedVector2Array:
	var points := PackedVector2Array()
	# Spend triangles on the places visited up close. Sample the backcountry
	# more sparsely so the larger horizon doesn't need a full metre grid.
	for z in range(int(BOUNDS.position.y), int(BOUNDS.end.y) + 1):
		for x in range(int(BOUNDS.position.x), int(BOUNDS.end.x) + 1):
			var mine := absi(x) < 17 and z > -16 and z < 8
			if not mine:
				var settled := x >= -45 and x <= 57 and z > -87 and z < 8
				var spacing := 2 if settled else 3
				if x % spacing or z % spacing:
					continue
			var p := Vector2(x, z)
			var jitter := 0.36 if mine else 0.68
			if x != BOUNDS.position.x and x != BOUNDS.end.x:
				p.x += rng.randf_range(-jitter, jitter)
			if z != BOUNDS.position.y and z != BOUNDS.end.y:
				p.y += rng.randf_range(-jitter, jitter)
			if not _inside_basin(p):
				points.append(p)
	# Sharpen trail shoulders with offset samples along each segment.
	for trail: Array in TRAILS:
		for i in range(1, trail.size()):
			var a: Vector2 = trail[i - 1]
			var b: Vector2 = trail[i]
			var normal := a.direction_to(b).orthogonal()
			var steps := ceili(a.distance_to(b) / 1.5)
			for j in steps:
				for side: int in [-1, 0, 1]:
					var point := a.lerp(b, float(j) / steps) + normal * (side * rng.randf_range(1.65, 2.35))
					if not _inside_basin(point):
						points.append(point)
	return points


func _inside_basin(p: Vector2) -> bool:
	for basin in BASINS:
		if p.distance_squared_to(Vector2(basin.x, basin.y)) < 2.35 * basin.z * basin.z and _distance(p, basin) < 1.42:
			return true
	return false


# Vary the rim radius as a function of angle, keeping adjacent rings aligned.
func _rim_scale(angle: float) -> float:
	return 1.0 + 0.042 * sin(5.0 * angle) + 0.022 * cos(9.0 * angle + 1.0)


func _distance(p: Vector2, basin: Vector3) -> float:
	var offset := p - Vector2(basin.x, basin.y)
	return offset.length() / (basin.z * _rim_scale(offset.angle()))


func _add_rings(points: PackedVector2Array, basin: Vector3, rng: RandomNumberGenerator) -> void:
	var center := Vector2(basin.x, basin.y)
	points.append(center)
	for radius in RINGS:
		var count := int(8 + minf(4.6 * basin.z, 38.0) * minf(radius, 1.0))
		for i in count:
			var angle := TAU * (i + rng.randf_range(-0.23, 0.23)) / count
			var distance: float = radius * basin.z * _rim_scale(angle)
			points.append(center + Vector2.from_angle(angle) * distance)


func _elevation(p: Vector2, trail: float) -> float:
	var h := 0.067 * sin(1.24 * p.x + 0.38 * p.y) + 0.047 * cos(1.1 * p.y - p.x)
	h += 0.09 * sin(0.38 * p.x + 0.72 * p.y)
	# The basalt highlands break up the horizon around the landing basin.
	var hills := smoothstep(18, 55, p.length()) * smoothstep(2, 17, trail)
	h += hills * (1.15 * sin(0.11 * p.x - 0.08 * p.y) + 0.78 * cos(0.18 * p.y + 0.07 * p.x)
			+ 0.39 * sin(0.37 * p.x + 0.28 * p.y))
	# The outer ridges fall away to the stars beyond the last shelf.
	var edge := _edge_distance(p)
	h += (1.0 - smoothstep(1.0, 9.0, edge)) * (1.3 + 0.78 * sin(0.6 * p.y + p.x) + 0.43 * cos(1.5 * p.x - p.y))
	h -= 1.65 * (1.0 - smoothstep(0.0, 2.8, edge))
	for basin in BASINS:
		if p.distance_squared_to(Vector2(basin.x, basin.y)) > 2.35 * basin.z * basin.z:
			continue
		var d := _distance(p, basin)
		if d >= RINGS.back():
			continue
		var i := RINGS.bsearch(d)
		var inner := RINGS[i - 1] if i > 0 else 0.0
		var t := inverse_lerp(inner, RINGS[i], d)
		var profile := lerpf(PROFILE[i], PROFILE[i + 1], t)
		h = h * lerpf(0.32, 1.0, d) + profile * basin.z
	# Level the decks, entrance ramps and bench skid.
	for pad: Rect2 in PADS:
		var offset := (p - pad.get_center()).abs() - pad.size * 0.5
		h *= smoothstep(0.0, 2.0, maxf(offset.x, offset.y))
	return h


func _edge_distance(p: Vector2) -> float:
	var inset := BOUNDS.size * 0.5 - (p - BOUNDS.get_center()).abs()
	return minf(inset.x, inset.y)


func _trail_distance(p: Vector2) -> float:
	var distance := INF
	for trail: Array in TRAILS:
		for i in range(1, trail.size()):
			var closest := Geometry2D.get_closest_point_to_segment(p, trail[i - 1], trail[i])
			distance = minf(distance, closest.distance_squared_to(p))
	return sqrt(distance)


func _dust_color(p: Vector2, h: float, trail: float) -> Color:
	var bands := 0.5 + 0.23 * cos(0.86 * p.x - 0.55 * p.y) + 0.27 * sin(p.y + 0.4 * p.x)
	var color := Color("727984").lerp(Color("b3b2aa"), bands * 0.85)
	var basalt := smoothstep(0.25, 0.8, 0.55 * sin(0.094 * p.x + 0.051 * p.y) - 0.45 * cos(0.19 * p.y + bands))
	color = color.lerp(Color("505570"), basalt * 0.46).lightened(clampf(h, -0.6, 0.6) * 0.13)
	for basin in BASINS:
		if p.distance_squared_to(Vector2(basin.x, basin.y)) > 2.35 * basin.z * basin.z:
			continue
		var d := _distance(p, basin)
		color = color.darkened(0.315 * (1.0 - smoothstep(0.51, 0.99, d)))
		color = color.lightened(0.21 * (1.0 - smoothstep(0.0, 0.21, absf(1.0 - d))))
	var wear := 1.0 - smoothstep(0.7, 2.2, trail + 0.18 * sin(p.x + p.y))
	var dust := Color("756558").lerp(Color("ad9982"), 0.6 * bands)
	return color.lerp(dust, wear).darkened(0.34 * (1.0 - smoothstep(0, 8, _edge_distance(p))))

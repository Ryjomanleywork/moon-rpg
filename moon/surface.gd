@tool
extends MeshInstance3D

# Extra ground to the north for the refinery and the path behind it.
const HALF_SIZE := 16
const NORTH := -25
# Center (x, z) and rim radius.
const BASINS: Array[Vector3] = [Vector3(-4.25, -6.1, 3.15), Vector3(3.28, 1.7, 1.73)]
const RINGS: Array[float] = [0.27, 0.53, 0.74, 0.92, 1.04, 1.16, 1.38]
const PROFILE: Array[float] = [-0.145, -0.139, -0.112, 0.009, 0.102, 0.103, 0.061, 0.0]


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
	# Extend the existing mesh without changing the random samples at the craters.
	for z in range(NORTH, -HALF_SIZE):
		for x in range(-HALF_SIZE, HALF_SIZE + 1):
			var p := Vector2(x, z)
			if absi(x) != HALF_SIZE:
				p.x += rng.randf_range(-0.36, 0.36)
			if z != NORTH:
				p.y += rng.randf_range(-0.36, 0.36)
			points.append(p)

	var faces := Geometry2D.triangulate_delaunay(points)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var positions := PackedVector3Array()
	var colors := PackedColorArray()
	for p in points:
		var height := _elevation(p)
		positions.append(Vector3(p.x, height, p.y))
		colors.append(_dust_color(p, height))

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
	for z in range(-HALF_SIZE, HALF_SIZE + 1):
		for x in range(-HALF_SIZE, HALF_SIZE + 1):
			var p := Vector2(x, z)
			if absi(x) != HALF_SIZE:
				p.x += rng.randf_range(-0.36, 0.36)
			if absi(z) != HALF_SIZE:
				p.y += rng.randf_range(-0.36, 0.36)
			if BASINS.all(func(basin): return _distance(p, basin) > 1.42):
				points.append(p)
	return points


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
		var count := int(10 + 6 * basin.z * minf(radius, 1.0))
		for i in count:
			var angle := TAU * (i + rng.randf_range(-0.23, 0.23)) / count
			var distance: float = radius * basin.z * _rim_scale(angle)
			points.append(center + Vector2.from_angle(angle) * distance)


func _elevation(p: Vector2) -> float:
	var h := 0.067 * sin(1.24 * p.x + 0.38 * p.y) + 0.047 * cos(1.1 * p.y - p.x)
	h += 0.09 * sin(0.38 * p.x + 0.72 * p.y)
	# Low ridges around the edge. Grade a level shelf beneath the foundry.
	var ridge := smoothstep(20.7, 24.5, -p.y)
	h += ridge * (-0.38 + 0.57 * sin(0.76 * p.x + p.y) + 0.21 * cos(1.5 * p.x - p.y))
	h += smoothstep(10.0, 15.5, absf(p.x)) * (0.68 + 0.60 * sin(1.7 * p.y + p.x))
	h -= 1.3 * smoothstep(23.0, 25.0, -p.y)
	var pad := (p - Vector2(5.1, -15.55)).abs() - Vector2(7.55, 6.3)
	h *= smoothstep(0.0, 2.2, maxf(pad.x, pad.y))
	for basin in BASINS:
		var d := _distance(p, basin)
		if d >= RINGS.back():
			continue
		var i := RINGS.bsearch(d)
		var inner := RINGS[i - 1] if i > 0 else 0.0
		var t := inverse_lerp(inner, RINGS[i], d)
		var profile := lerpf(PROFILE[i], PROFILE[i + 1], t)
		h = h * lerpf(0.32, 1.0, d) + profile * basin.z
	# Level the trading post and the apron west of the refinery.
	var shop_pad := (p - Vector2(-7.25, -14.35)).abs() - Vector2(4.55, 5.0)
	return h * smoothstep(0.0, 1.25, maxf(shop_pad.x, shop_pad.y))


func _dust_color(p: Vector2, h: float) -> Color:
	var bands := 0.5 + 0.23 * cos(0.86 * p.x - 0.55 * p.y) + 0.27 * sin(p.y + 0.4 * p.x)
	var color := Color("727984").lerp(Color("b3b2aa"), bands * 0.85)
	color = color.lightened(clampf(h, -0.45, 0.25) * 0.21)
	for basin in BASINS:
		var d := _distance(p, basin)
		color = color.darkened(0.315 * (1.0 - smoothstep(0.51, 0.99, d)))
		color = color.lightened(0.21 * (1.0 - smoothstep(0.0, 0.21, absf(1.0 - d))))
	color = color.darkened(0.34 * smoothstep(16.0, 24.0, -p.y))
	return color

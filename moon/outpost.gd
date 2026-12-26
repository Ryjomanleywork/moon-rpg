extends MeshInstance3D
## Single batch of anchored outpost props. Navigation shares their ground footprints.

const Metal := preload("res://moon/refinery/metalwork.gd")
const P := preload("res://moon/refinery/refinery_model.gd")
const Navigation := preload("res://moon/rock_navigation.gd")
const SLATE := Color("454954")
const STRATA := Color("88827f")
const BEACONS := [
	Vector2(-1.9, -13.9), Vector2(5.1, -12.3), Vector2(-8.9, -23.6),
	Vector2(-20.3, -25.4), Vector2(-41.6, -29.5), Vector2(-21.8, -32.0),
	Vector2(-14, -39.8), Vector2(-13.5, -52.5), Vector2(1.6, -57.6),
	Vector2(20.1, -55.6), Vector2(34.8, -62.7), Vector2(39.5, -69.4),
	Vector2(28.2, -68.4), Vector2(29, -45.9), Vector2(40.4, -34.3),
	Vector2(41.4, -24.8), Vector2(25, -17.8), Vector2(12.7, -12.4),
]

var _metal := Metal.new()
var _floor: TriangleMesh
var _nav: Navigation
var footprints: Array[Rect2] = []


func build(ground: TriangleMesh, nav: Navigation) -> void:
	_floor = ground
	_nav = nav
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://moon/refinery/metal.gdshader")
	material_override = paint
	_relay(_base(-31.6, -36.7, 2.12, 2.12))
	_cargo(-31.9, -33.9, 2, P.OXIDE)
	_cargo(-29.9, -34.1, 1, Color("39646e"))
	_cargo(-42.7, -31.4, 1, Color("95643d"))
	_cargo(44.2, -24.0, 1, Color("3e7274"))
	_cargo(46.2, -24.15, 2, P.OXIDE)
	_cargo(41.7, -73.5, 2, P.OXIDE)
	_cargo(41.8, -71.8, 1, Color("666c78"))
	_cargo(26.7, -74.9, 1, Color("92603f"))
	for p: Vector2 in BEACONS:
		_light(_base(p.x, p.y, 0.36, 0.36))
	# Small seams of fractured basalt on the outside of bends and crater lips.
	_ridge(-45.5, -38.5, 2.7, 1.5, 1.7)
	_ridge(-29.1, -43.8, 4.1, 1.9, 2.1)
	_ridge(-12.4, -30.6, 3.8, 1.9, 1.35)
	_ridge(-8.6, -28.5, 3.9, 2.2, 1.8)
	_ridge(-6.3, -26.7, 2.1, 1.3, 0.76)
	_ridge(13.4, -41.8, 3.3, 1.9, 2.12)
	_ridge(16.8, -43.6, 4.1, 2.2, 1.42)
	_ridge(18.0, -9.6, 4.7, 2.8, 1.7)
	_ridge(21.9, -8.3, 2.6, 1.9, 0.91)
	_ridge(-14.8, -8.7, 2.3, 1.4, 1.1)
	_ridge(-16.9, -6.5, 2.8, 2.9, 1.87)
	_ridge(42.3, -53.8, 5.3, 2.9, 2.33)
	_ridge(47.4, -52.1, 4.6, 2.6, 1.14)
	_ridge(-4.7, -66.2, 5.1, 2.5, 2.21)
	_ridge(0.6, -65.5, 4.4, 2.4, 1.63)
	mesh = _metal.finish()
	_metal = null
	_floor = null
	_nav = null


func _base(x: float, z: float, width: float, depth: float) -> Vector3:
	var size_xz := Vector2(width, depth)
	var rect := Rect2(Vector2(x, z) - size_xz / 2.0, size_xz)
	_nav.add_barrier(rect)
	if width > 1.0:
		footprints.append(rect)
	var hit := _floor.intersect_ray(Vector3(x, 6, z), Vector3.DOWN)
	return hit.position


func _cargo(x: float, z: float, layers: int, color: Color) -> void:
	var p := _base(x, z, 1.86, 1.36)
	_metal.box(p + Vector3.DOWN * 0.10, Vector3(1.88, 0.44, 1.37), P.IRON, 0.08)
	for layer in layers:
		var c := p + Vector3.UP * (0.60 + 0.99 * layer)
		var tint := color if layer == 0 else P.STEEL
		_metal.box(c, Vector3(1.74, 0.88, 1.24), tint, 0.09)
		_metal.box(c + Vector3.UP * 0.43, Vector3(1.78, 0.10, 1.28), P.INK, 0.095)
		for s: int in [-1, 1]:
			_metal.box(c + Vector3.RIGHT * s * 0.51, Vector3(0.13, 0.97, 1.31), P.RIM, 0.025)
			_metal.box(c + Vector3(0, 0.09, 0.63 * s), Vector3(0.57, 0.25, 0.04), P.IVORY)
			_metal.box(c + Vector3(0, 0.09, 0.66 * s), Vector3(0.31, 0.06, 0.04), P.IRON)


func _light(p: Vector3) -> void:
	_metal.column(p.x, p.z, p.y - 0.16, p.y + 0.20, 0.24, P.IRON, 0.17)
	_metal.column(p.x, p.z, p.y + 0.20, p.y + 0.86, 0.13, P.INK)
	_metal.column(p.x, p.z, p.y + 0.49, p.y + 0.64, 0.14, P.ORANGE)
	_metal.column(p.x, p.z, p.y + 0.86, p.y + 1.24, 0.155, Color("ffd38e"), 0.13, 1.7)
	_metal.column(p.x, p.z, p.y + 1.24, p.y + 1.33, 0.16, P.IRON)


func _relay(p: Vector3) -> void:
	_metal.box(p, Vector3(2.12, 0.65, 2.12), P.IRON, 0.15)
	_metal.box(p + Vector3.UP * 0.84, Vector3(1.75, 1.1, 1.75), P.HULL, 0.14)
	_metal.box(p + Vector3(0, 0.88, 0.88), Vector3(1.18, 0.61, 0.12), P.INK)
	for i in 4:
		_metal.box(p + Vector3(-0.36 + 0.24 * i, 0.88, 0.96), Vector3(0.12, 0.31, 0.04),
				P.HEAT if i == 3 else P.ICE, 0, 1.25)
	_metal.column(p.x, p.z, p.y + 1.38, p.y + 5.02, 0.36, P.STEEL, 0.18)
	for s: int in [-1, 1]:
		var foot := p + Vector3(0.67 * s, 1.38, 0)
		_metal.pipe(foot, p + Vector3(0.18 * s, 4.5, 0), 0.10, P.ORANGE)
		_metal.pipe(foot, p + Vector3(-0.31 * s, 3.3, 0), 0.06, P.IRON)
	var hub := p + Vector3.UP * 5.05
	var axis := Vector3(0.70, 0.55, 0.46).normalized()
	var u := axis.cross(Vector3.UP).normalized()
	_metal.pipe(hub - axis * 0.43, hub + axis * 0.04, 0.52, P.IRON)
	var feed := hub + axis * 1.73
	for i in 12:
		var a := u.rotated(axis, TAU * i / 12.0)
		var b := u.rotated(axis, TAU * (i + 1) / 12.0)
		var rim := hub + axis * 0.59
		var ra := rim + a * 1.89
		var rb := rim + b * 1.89
		var inner := hub + axis * 0.15
		var ia := inner + a * 0.97
		var ib := inner + b * 0.97
		var tint := P.IVORY if i % 2 else P.HULL
		_metal.face([hub, ia, ib], tint)
		_metal.face([ia, ra, rb, ib], tint)
		_metal.face([hub, ib, ia], P.IRON)
		_metal.face([ia, ib, rb, ra], P.STEEL)
		_metal.pipe(ra, rb, 0.069, P.IRON, -1, 6)
		if i % 4 == 0:
			_metal.pipe(ra, feed, 0.038, P.IRON, -1, 5)
	_metal.pipe(feed - axis * 0.17, feed + axis * 0.19, 0.19, P.ORANGE)
	_metal.pipe(feed + axis * 0.19, feed + axis * 0.28, 0.15, P.HOT, -1, 8, 1.4)


func _ridge(x: float, z: float, width: float, depth: float, height: float) -> void:
	var p := _base(x, z, width, depth)
	var rng := RandomNumberGenerator.new()
	rng.seed = absi(roundi(117 * x - 863 * z))
	for i in 4:
		var at := p + Vector3((i - 1.5) * width * 0.225, 0, rng.randf_range(-0.12, 0.12) * depth)
		var h := height * rng.randf_range(0.76, 1.19) * (0.59 if i in [0, 3] else 1.0)
		var lean := Vector3(h * 0.16, h, h * -0.04)
		var prev := PackedVector3Array()
		for t: float in [-0.6, 0.45, 0.54, 1.0]:
			var ring := PackedVector3Array()
			for j in 6:
				var angle := TAU * j / 6
				var r := Vector3(cos(angle) * width * 0.17, 0.0, sin(angle) * depth * 0.48)
				r.y = r.z * 0.25 - r.x * 0.36
				ring.append(at + lean * t + r * (1.0 - t * 0.34) * rng.randf_range(0.89, 1.10))
			if not prev.is_empty():
				for j in 6:
					var shade := STRATA if t == 0.54 else SLATE.lightened(rng.randf_range(-0.13, 0.19))
					_metal.face([prev[j-1], ring[j-1], ring[j], prev[j]], shade)
			prev = ring
		prev.reverse()
		_metal.face(prev, Color("787980").lightened(rng.randf_range(-0.15, 0.10)))

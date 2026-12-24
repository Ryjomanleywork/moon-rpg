@tool
extends RefCounted
## Hoot & Pyle's. Modular freight containers, painted steel and brass trim.

const Metal := preload("res://moon/refinery/metalwork.gd")
const P := preload("res://moon/refinery/refinery_model.gd")
const HALF_WIDTH := 3.80
const HALF_DEPTH := 3.60
const DOOR := 1.40
const WALL := 0.52
const DECK := P.DECK
const COUNTER := Rect2(-2.1, -3.08, 4.2, 2.68)
const TEAL := Color("366969")
const DARK := Color("20424a")
const MINT := Color("88e6ce")
const BRASS := Color("c28848")
const LAMP := Color("ffe0a0")


static func floor_plate() -> ArrayMesh:
	var m := Metal.new()
	m.box(Vector3(0, -0.12, 0), Vector3(7.62, 0.31, 7.22), P.INK, 0.18)
	for i in 6:
		for j in 6:
			var tint := Color("566270") if (i + j) % 2 else Color("5c6976")
			m.box(Vector3((i - 2.5) * 1.14, DECK - 0.015, (j - 2.5) * 1.10),
					Vector3(1.124, 0.03, 1.084), tint, 0.04)
	# Flush apron and luminous inlays leading from the door to the counter.
	m.box(Vector3(0, -0.065, 3.99), Vector3(2.88, 0.26, 1.62), P.IRON, 0.21)
	for s: int in [-1, 1]:
		m.box(Vector3(1.14 * s, DECK + 0.009, 1.45), Vector3(0.055, 0.018, 3.3), BRASS)
		m.box(Vector3(1.14 * s, DECK + 0.012, 3.96), Vector3(0.08, 0.024, 1.42), MINT, 0, 0.85)
	for i in 2:
		for s: int in [-1, 1]:
			var p := Vector3(0, DECK + 0.013, 3.65 + i * 0.37)
			var d := Vector3(0.65 * s, 0, 0.24)
			var z := Vector3(0, 0, 0.15)
			var vertices := PackedVector3Array([p, p + z, p + z + d, p + d])
			if s < 0:
				vertices.reverse()
			m.face(vertices, P.IVORY)
	return m.finish()


static func sill() -> ArrayMesh:
	var m := Metal.new()
	for side in 4:
		m.basis = Basis(Vector3.UP, side * PI / 2)
		var z := HALF_WIDTH if side % 2 else HALF_DEPTH
		var half := HALF_DEPTH if side % 2 else HALF_WIDTH
		var gap := DOOR if side == 0 else 0.0
		for s: int in [-1, 1]:
			m.box(Vector3(s * (half + gap) / 2, 0.09, z - 0.26),
					Vector3(half - gap, 0.54, WALL), P.IRON, 0.07)
			m.box(Vector3(s * (half + gap) / 2, 0.39, z - 0.26),
					Vector3(half - gap, 0.10, WALL + 0.06), BRASS, 0.05)
	return m.finish()


static func corner(side: int) -> ArrayMesh:
	var m := Metal.new()
	var at := Vector3((HALF_WIDTH - 0.26) * (1 if side < 2 else -1), 0,
			(HALF_DEPTH - 0.26) * (1 if side in [0, 3] else -1))
	m.box(at + Vector3.UP * 1.87, Vector3(0.78, 2.90, 0.78), DARK, 0.13)
	for y: float in [0.62, 2.78]:
		m.box(at + Vector3.UP * y, Vector3(0.85, 0.27, 0.85), TEAL, 0.13)
	m.box(at + Vector3.UP * 3.04, Vector3(0.82, 0.13, 0.82), BRASS, 0.12)
	return m.finish()


static func wall(side: int) -> ArrayMesh:
	var m := Metal.new()
	m.basis = Basis(Vector3.UP, side * PI / 2)
	var z := HALF_WIDTH if side % 2 else HALF_DEPTH
	var half := (HALF_DEPTH if side % 2 else HALF_WIDTH) - 0.64
	var gap := DOOR if side == 0 else 0.0
	for s: int in [-1, 1]:
		var x := s * (half + gap) / 2
		var w := half - gap
		m.box(Vector3(x, 1.87, z - 0.26), Vector3(w, 2.89, WALL), P.HULL, 0.04)
		m.box(Vector3(x, 0.77, z - 0.25), Vector3(w - 0.04, 0.62, 0.56), TEAL)
		m.box(Vector3(x, 2.88, z - 0.26), Vector3(w - 0.03, 0.46, 0.59), DARK)
		m.box(Vector3(x, 1.89, z), Vector3(w - 0.28, 1.10, 0.15), P.INK, 0.06)
		m.box(Vector3(x, 1.9, z + 0.08), Vector3(w - 0.47, 0.84, 0.08), LAMP, 0, 0.82)
		m.box(Vector3(x, 1.64, z + 0.11), Vector3(w - 0.45, 0.31, 0.05), BRASS, 0, 0.65)
		m.box(Vector3(x, 1.9, z + 0.13), Vector3(0.07, 0.92, 0.10), P.IRON)
		m.box(Vector3(x, 1.33, z + 0.07), Vector3(w - 0.14, 0.12, 0.37), DARK, 0.07)
		if side == 0:
			m.box(Vector3(s * (DOOR + 0.16), 1.49, z + 0.14), Vector3(0.34, 2.97, 0.50), DARK, 0.07)
			m.box(Vector3(s * (DOOR + 0.16), 1.70, z + 0.40), Vector3(0.09, 1.66, 0.04), MINT, 0, 0.85)
	if side == 2:
		_shelves(m)
	return m.finish()


# Back shelving travels with the rear wall so it never covers the trader.
static func _shelves(m: Metal) -> void:
	for y: float in [0.50, 1.29, 2.08, 2.87]:
		m.box(Vector3(0, y, 2.79), Vector3(5.52, 0.09, 0.67), P.IRON)
		m.box(Vector3(0, y - 0.014, 2.44), Vector3(5.48, 0.08, 0.055), BRASS)
	for x: float in [-2.7, -0.89, 0.89, 2.7]:
		m.box(Vector3(x, 1.66, 2.81), Vector3(0.11, 2.46, 0.56), P.INK)
	for row in 3:
		for col in 3:
			var x := (col - 1) * 1.80
			var y := 0.55 + row * 0.79
			if col == 1 and row == 1:
				m.box(Vector3(x, y + 0.34, 2.85), Vector3(1.58, 0.65, 0.44), DARK, 0.055)
			elif (col + row) % 3 == 1:
				for i in 3:
					var a := x + (i - 1) * 0.46
					m.column(a, 2.80, y, y + 0.51, 0.19, P.STEEL)
					m.column(a, 2.80, y + 0.34, y + 0.45, 0.20, P.GOLD)
					m.column(a, 2.80, y + 0.51, y + 0.61, 0.12, DARK)
			else:
				var c := TEAL if (row + col) % 2 else P.OXIDE
				_case(m, Vector3(x, y, 2.79), c, 1.44, 0.58)


static func _case(m: Metal, p: Vector3, paint: Color, width: float, depth: float) -> void:
	m.box(p + Vector3.UP * 0.28, Vector3(width, 0.56, depth), paint, 0.06)
	m.box(p + Vector3.UP * 0.52, Vector3(width + 0.024, 0.09, depth + 0.02), P.IRON, 0.05)
	for s: int in [-1, 1]:
		m.box(p + Vector3(s * width * 0.32, 0.30, 0), Vector3(0.12, 0.58, depth + 0.04), P.RIM)
		m.box(p + Vector3(0, 0.28, s * depth * 0.5), Vector3(0.26, 0.15, 0.06), P.IVORY)


static func roof() -> ArrayMesh:
	var m := Metal.new()
	m.box(Vector3(0, 3.32, 0), Vector3(8.02, 0.35, 7.60), DARK, 0.42)
	m.box(Vector3(0, 3.53, 0), Vector3(7.64, 0.18, 7.22), BRASS, 0.36)
	m.box(Vector3(0, 3.70, 0), Vector3(7.40, 0.26, 6.98), TEAL, 0.36)
	for s: int in [-1, 1]:
		m.box(Vector3(2.76 * s, 3.84, 0), Vector3(0.12, 0.09, 6.48), P.IVORY)
		for i in 5:
			m.box(Vector3(s * 2.06, 3.86, -2.15 + i * 0.29), Vector3(0.85, 0.11, 0.16), DARK)
	m.column(0, 0, 3.80, 4.02, 1.52, DARK)
	m.column(0, 0, 4.01, 4.08, 1.32, BRASS)
	m.column(0, 0, 4.07, 4.105, 1.20, P.INK)
	# Two arrows, visible even with the camera directly overhead.
	for i in 2:
		m.basis = Basis(Vector3.UP, PI * i)
		var tint := P.GOLD if i == 0 else MINT
		m.box(Vector3(-0.23, 4.125, 0.33), Vector3(1.30, 0.05, 0.19), tint, 0, 0.44)
		m.face([Vector3(0.28, 4.16, -0.02), Vector3(0.28, 4.16, 0.68), Vector3(0.94, 4.16, 0.33)], tint, 0.44)
	m.basis = Basis.IDENTITY
	# Broad brass-framed storefront and a striped awning.
	m.box(Vector3(0, 3.15, 3.94), Vector3(5.88, 1.02, 0.45), BRASS, 0.12)
	m.box(Vector3(0, 3.15, 4.15), Vector3(5.68, 0.83, 0.14), P.VOID, 0.055)
	for i in 13:
		m.box(Vector3((i - 6) * 0.44, 2.61, 4.04), Vector3(0.436, 0.18, 0.96),
				TEAL if i % 2 == 0 else P.IVORY, 0.035)
	m.box(Vector3(0, 2.51, 3.88), Vector3(2.78, 0.06, 0.22), LAMP, 0, 0.95)
	return m.finish()


static func counter() -> ArrayMesh:
	var m := Metal.new()
	m.box(Vector3(0, 0.52, -0.87), Vector3(4.04, 0.93, 0.80), DARK, 0.11)
	m.box(Vector3(0, 0.99, -0.88), Vector3(4.22, 0.13, 0.97), BRASS, 0.12)
	m.box(Vector3(0, 1.075, -0.88), Vector3(4.16, 0.08, 0.94), P.IRON, 0.1)
	for s: int in [-1, 1]:
		m.box(Vector3(1.55 * s, 0.54, -0.45), Vector3(0.46, 0.68, 0.10), TEAL, 0.045)
		m.box(Vector3(0.84 * s, 0.62, -0.455), Vector3(0.79, 0.06, 0.07), MINT, 0, 0.5)
	m.box(Vector3(-1.29, 1.24, -0.82), Vector3(0.61, 0.30, 0.51), P.INK, 0.06)
	m.box(Vector3(-1.29, 1.45, -0.93), Vector3(0.69, 0.47, 0.11), P.IRON, 0.04)
	m.box(Vector3(-1.29, 1.46, -0.86), Vector3(0.57, 0.36, 0.04), DARK)
	for i in 3:
		m.box(Vector3(-1.34, 1.56 - i * 0.10, -0.83), Vector3(0.35, 0.038, 0.025), MINT, 0, 0.72)
	_case(m, Vector3(1.36, 1.12, -0.88), P.OXIDE, 0.95, 0.65)
	return m.finish()

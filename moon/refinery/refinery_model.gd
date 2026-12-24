@tool
extends RefCounted
## Section meshes are built in refinery-local coordinates, facing +Z.

const Metal := preload("res://moon/refinery/metalwork.gd")
const INK := Color("222634")
const VOID := Color("121823")
const IRON := Color("454d5c")
const STEEL := Color("646d78")
const RIM := Color("969b9c")
const HULL := Color("bdbeb3")
const IVORY := Color("e3d6b1")
const OXIDE := Color("873f2d")
const ORANGE := Color("d16432")
const COPPER := Color("db8651")
const GOLD := Color("f4b636")
const ICE := Color("9fe9fa")
const HEAT := Color("ff6120")
const HOT := Color("ffbb41")
const DECK := 0.065
const HALF_WIDTH := 6.3
const HALF_DEPTH := 5.0
const DOOR := 1.8
const WALL := 0.65
const CORNER_INSET := 0.90
const PLANT := Rect2(-2.85, -2.32, 5.7, 2.32)
const MOUTH := 1.42


# The beams on either side of the door lean in at the crown.
static func _brace(m: Metal, x: float, y: float, z: float, lean: float, rise: float,
		width: float, depth: float, paint: Color) -> void:
	var a := Vector3(x, y, z)
	var b := a + Vector3(width, 0, 0)
	var d := a + Vector3(lean, rise, 0)
	var c := d + Vector3(width, 0, 0)
	var back := Vector3(0, 0, -depth)
	m.face([a, b, c, d], paint)
	m.face([b, a, a + back, b + back], paint)
	m.face([b, b + back, c + back, c], paint)
	m.face([c, c + back, d + back, d], paint)
	m.face([d, d + back, a + back, a], paint)
	m.face([b + back, a + back, d + back, c + back], paint)


static func _grate(m: Metal, x: float, y: float, z: float, width: float, rows: int) -> void:
	m.box(Vector3(x, y, z), Vector3(width, rows * 0.125 + 0.12, 0.11), INK)
	for i in rows:
		m.box(Vector3(x, y + (i - (rows - 1) * 0.5) * 0.125, z + 0.07), Vector3(width - 0.13, 0.062, 0.08), STEEL)


static func _window(m: Metal, x: float, y: float, z: float, width: float, panes := 3) -> void:
	m.box(Vector3(x, y, z), Vector3(width + 0.19, 0.79, 0.16), INK)
	m.box(Vector3(x, y, z + 0.06), Vector3(width, 0.56, 0.1), COPPER, 0, 0.6)
	m.box(Vector3(x, y - 0.06, z + 0.099), Vector3(width - 0.02, 0.34, 0.06), Color("ffcc79"), 0, 0.85)
	for i in range(1, panes):
		m.box(Vector3(x + width * (float(i) / panes - 0.5), y, z + 0.126), Vector3(0.08, 0.65, 0.07), IRON)
	m.box(Vector3(x, y + 0.4, z + 0.06), Vector3(width + 0.32, 0.11, 0.32), STEEL, 0.09)


static func _stripe(m: Metal, x: float, z: float, count: int) -> void:
	m.box(Vector3(x, DECK + 0.008, z), Vector3(count * 0.36 + 0.09, 0.012, 0.32), VOID)
	for i in count:
		var p := Vector3(x - count * 0.18 + i * 0.36, DECK + 0.024, z - 0.15)
		var slope := Vector3(0.16, 0, 0.30)
		var w := Vector3(0.19, 0, 0)
		m.face([p, p + slope, p + slope + w, p + w], GOLD)


static func floor_plate() -> ArrayMesh:
	var m := Metal.new()
	m.box(Vector3(0, -0.11, 0), Vector3(12.62, 0.31, 10.03), INK, 0.22)
	for i in 10:
		for j in 8:
			var p := Vector3((i - 4.5) * 1.17, DECK - 0.012, (j - 3.5) * 1.15)
			var panel := [Color("59606b"), Color("626975"), Color("5d6572")][(i * 7 + j * 4 + i * j) % 3] as Color
			m.box(p, Vector3(1.15, 0.024, 1.13), panel, 0.055)
			for s: int in [-1, 1]:
				m.box(p + Vector3(0.47 * s, 0.012, 0.46 * s), Vector3(0.048, 0.004, 0.048), IRON)
	# Recessed return grilles, deck paint and the marked threshold.
	for s: int in [-1, 1]:
		m.box(Vector3(s * 4.66, DECK, 0), Vector3(0.44, 0.01, 7.94), INK)
		for i in 26:
			m.box(Vector3(s * 4.66, DECK + 0.012, (i - 12.5) * 0.30), Vector3(0.39, 0.01, 0.135), IRON)
		m.box(Vector3(s * 1.53, DECK + 0.007, 2.67), Vector3(0.069, 0.009, 3.88), GOLD)
		m.box(Vector3(s * 3.24, DECK + 0.007, -1.16), Vector3(0.079, 0.009, 3.21), GOLD)
		_stripe(m, s * 2.39, 0.38, 4)
		_stripe(m, s * 2.39, -2.71, 4)
	# Leave a seam at the last deck panel instead of drawing both tops at y = DECK.
	m.box(Vector3(0, 0.028, 5.405), Vector3(3.68, 0.074, 1.59), IRON, 0.29)
	_stripe(m, 0, 5.05, 9)
	for s: int in [-1, 1]:
		m.box(Vector3(s * 1.47, DECK, 5.68), Vector3(0.12, 0.02, 0.84), ICE, 0, 0.7)
		for j in 2:
			var p := Vector3(0, DECK + 0.006, 5.3 + j * 0.34)
			var d := Vector3(0.51 * s, 0, 0.22)
			var w := Vector3(0, 0, 0.13)
			var chevron := PackedVector3Array([p, p + w, p + w + d, p + d])
			if s < 0:
				chevron.reverse()
			m.face(chevron, IVORY)
	return m.finish()


static func sill() -> ArrayMesh:
	var m := Metal.new()
	for side in 4:
		m.basis = Basis(Vector3.UP, side * PI / 2)
		var z := HALF_DEPTH if side % 2 == 0 else HALF_WIDTH
		var half := HALF_WIDTH if side % 2 == 0 else HALF_DEPTH
		for s: int in [-1, 1]:
			var gap := DOOR if side == 0 else 0.0
			var x := s * (half + gap) / 2
			m.box(Vector3(x, 0.18, z - 0.325), Vector3(half - gap, 0.62, 0.65), IRON, 0.08)
			m.box(Vector3(x, 0.48, z - 0.325), Vector3(half - gap, 0.095, 0.73), RIM, 0.05)
			m.box(Vector3(x, 0.18, z + 0.026), Vector3(half - gap - 0.08, 0.18, 0.065), INK)
	return m.finish()


## One post shared by this wall and the next, clockwise from the entrance.
static func corner(side: int) -> ArrayMesh:
	var m := Metal.new()
	var sx := 1 if side < 2 else -1
	var sz := 1 if side == 0 or side == 3 else -1
	var inset := (CORNER_INSET - 0.18) / 2
	var width := CORNER_INSET + 0.18
	var p := Vector3(sx * (HALF_WIDTH - inset), 0, sz * (HALF_DEPTH - inset))
	m.box(p + Vector3.UP * 1.97, Vector3(width, 2.96, width), STEEL, 0.115)
	m.box(p + Vector3.UP * 0.88, Vector3(width + 0.07, 0.69, width + 0.07), IRON, 0.13)
	m.box(p + Vector3.UP * 2.99, Vector3(width + 0.07, 0.51, width + 0.07), IRON, 0.13)
	m.box(p + Vector3(sx * width / 2, 1.94, 0), Vector3(0.10, 1.66, 0.25), RIM, 0.04)
	m.box(p + Vector3(0, 1.94, sz * width / 2), Vector3(0.25, 1.66, 0.10), RIM, 0.04)
	return m.finish()


static func wall(side: int) -> ArrayMesh:
	var m := Metal.new()
	m.basis = Basis(Vector3.UP, side * PI / 2)
	var z := HALF_DEPTH if side % 2 == 0 else HALF_WIDTH
	# Bury the ends inside the post so the cutaway never exposes overlapping faces.
	var half := (HALF_WIDTH if side % 2 == 0 else HALF_DEPTH) - CORNER_INSET + 0.06
	var gap := DOOR if side == 0 else 0.0
	var span := half - gap
	var x := (half + gap) / 2
	for s: int in [-1, 1]:
		m.box(Vector3(s * x, 1.93, z - 0.325), Vector3(span, 2.89, 0.59), IRON, 0.052)
		m.box(Vector3(s * x, 3.10, z - 0.32), Vector3(span - 0.02, 0.49, 0.73), OXIDE)
		m.box(Vector3(s * x, 3.18, z - 0.32), Vector3(span - 0.08, 0.27, 0.78), ORANGE)
		m.box(Vector3(s * x, 2.78, z - 0.32), Vector3(span - 0.06, 0.095, 0.73), IVORY)
		var bays := 1 if side == 0 else 2
		for i in bays:
			var width := span / bays
			var px := s * (gap + (i + 0.5) * width)
			m.box(Vector3(px, 1.65, z - 0.04), Vector3(width - 0.15, 2.15, 0.17), HULL, 0.075)
			m.box(Vector3(px, 0.78, z + 0.045), Vector3(width - 0.16, 0.38, 0.07), STEEL)
			m.box(Vector3(px, 1.02, z + 0.06), Vector3(width - 0.18, 0.088, 0.08), ORANGE)
			if side == 0:
				_window(m, px + s * 0.31, 2.02, z + 0.068, 2.12, 4)
				_grate(m, px + s * 0.33, 1.30, z + 0.07, 1.9, 2)
			elif i == 0:
				_window(m, px, 2.07, z + 0.074, width - 0.87)
				_grate(m, px, 1.32, z + 0.075, width - 0.95, 2)
			else:
				_grate(m, px, 1.89, z + 0.09, width - 1.02, 8)
			# Interior liners and recessed working lights.
			m.box(Vector3(px, 1.69, z - 0.615), Vector3(width - 0.18, 2.11, 0.079), STEEL)
			m.box(Vector3(px, 1.07, z - 0.664), Vector3(width - 0.19, 0.13, 0.03), ORANGE)
			m.box(Vector3(px, 2.57, z - 0.69), Vector3(width * 0.59, 0.21, 0.12), INK)
			m.box(Vector3(px, 2.56, z - 0.764), Vector3(width * 0.54, 0.104, 0.042), ICE, 0, 1.1)
			if side == 2 or (side != 0 and i == 0):
				m.basis = Basis(Vector3.UP, (side + 2) * PI / 2)
				_window(m, -px, 1.94, 0.71 - z, minf(width - 0.72, 2.0))
				m.basis = Basis(Vector3.UP, side * PI / 2)
			else:
				for j in 2:
					var y := 1.64 + j * 0.36
					m.pipe(Vector3(px - width * 0.46, y, z - 0.78), Vector3(px + width * 0.46, y, z - 0.78),
							0.118, COPPER if j == 0 else RIM)
					m.box(Vector3(px, y, z - 0.78), Vector3(0.13, 0.32, 0.31), IRON)
		var post_x := s * (gap + 0.25)
		m.box(Vector3(post_x, 1.97, z - 0.32), Vector3(0.47, 2.96, 1.0), STEEL, 0.135)
		m.box(Vector3(post_x, 1.84, z + 0.17), Vector3(0.25, 2.34, 0.10), RIM, 0.04)
		m.box(Vector3(post_x, 0.88, z + 0.13), Vector3(0.52, 0.69, 0.31), IRON, 0.09)
		m.box(Vector3(post_x, 2.99, z + 0.14), Vector3(0.5, 0.51, 0.24), IRON)
		if side == 0:
			var jamb := s * (DOOR + 0.34)
			m.box(Vector3(jamb, 1.58, z + 0.21), Vector3(0.65, 2.18, 0.41), INK, 0.10)
			m.box(Vector3(jamb, 1.49, z + 0.41), Vector3(0.39, 1.84, 0.08), VOID)
			for i in 5:
				var a := Vector3(jamb - 0.195, 0.65 + i * 0.35, z + 0.46)
				var b := a + Vector3(0.39, -s * 0.13, 0)
				var h := Vector3.UP * 0.175
				m.face([a, b, b + h, a + h], GOLD, 0.35)
			m.box(Vector3(jamb - s * 0.29, 1.62, z + 0.415), Vector3(0.07, 1.94, 0.04), ICE, 0, 1.35)
			_brace(m, jamb - 0.32, 2.23, z + 0.48, -s * 0.42, 0.57, 0.64, 0.73, STEEL)
	return m.finish()


static func roof() -> ArrayMesh:
	var m := Metal.new()
	m.box(Vector3(0, 3.44, 0), Vector3(13.04, 0.26, 10.4), INK, 0.38)
	m.box(Vector3(0, 3.6, 0), Vector3(12.94, 0.18, 10.32), STEEL, 0.33)
	m.box(Vector3(0, 3.73, 0), Vector3(12.49, 0.14, 9.94), RIM, 0.31)
	for i in 8:
		m.box(Vector3((i - 3.5) * 1.51, 3.82, 0), Vector3(1.46, 0.07, 9.63), HULL, 0.10)
	# Oversized lintel, faceplate and two recessed lamps over the passage.
	m.box(Vector3(0, 3.13, 5.12), Vector3(5.64, 1.07, 1.14), IRON, 0.23)
	m.box(Vector3(0, 3.22, 5.64), Vector3(5.0, 0.96, 0.26), VOID, 0.08)
	m.box(Vector3(0, 3.77, 5.2), Vector3(5.75, 0.16, 1.39), ORANGE, 0.17)
	m.box(Vector3(0, 2.72, 5.68), Vector3(4.78, 0.09, 0.15), COPPER)
	for s: int in [-1, 1]:
		m.box(Vector3(s * 1.01, 2.57, 5.31), Vector3(1.54, 0.075, 0.43), ICE, 0.035, 1.4)
		m.box(Vector3(4.19 * s, 3.97, 0), Vector3(2.97, 0.27, 7.73), IRON, 0.26)
		m.box(Vector3(4.19 * s, 4.14, 0), Vector3(2.73, 0.13, 7.41), STEEL, 0.18)
		for n in 2:
			var x := (3.41 + n * 1.55) * s
			var start := Vector3(x, 4.21, 1.42)
			var stop := Vector3(x, 4.21, -1.91)
			m.pipe(start, stop, 0.20, COPPER)
			for j in 3:
				var at := start.lerp(stop, 0.1 + j * 0.39)
				m.pipe(at, at + Vector3.FORWARD * 0.16, 0.245, IRON)
		_fan(m, s * 4.18, 2.1)
	# Main flue header and a raised spine with ribbed heat exchangers.
	m.box(Vector3(0, 4.05, -0.46), Vector3(4.35, 0.48, 7.85), IRON, 0.4)
	m.box(Vector3(0, 4.36, -0.5), Vector3(3.97, 0.16, 7.48), RIM, 0.31)
	m.box(Vector3(0, 4.46, 1.03), Vector3(3.03, 0.09, 3.07), INK, 0.11)
	for i in 6:
		m.box(Vector3(0, 4.57, 0.45 * i - 0.10), Vector3(2.76, 0.19, 0.23), STEEL)
	_stack(m, -3.92, -1.93, 8.05, 0.83)
	_stack(m, -1.31, -2.63, 9.55, 0.95)
	_stack(m, 3.92, -1.93, 7.4, 0.83)
	return m.finish()


static func _fan(m: Metal, x: float, z: float) -> void:
	m.column(x, z, 4.19, 4.51, 1.19, INK, 1.08)
	m.column(x, z, 4.51, 4.57, 1.04, RIM)
	m.column(x, z, 4.57, 4.59, 0.96, VOID)
	var center := Vector3(x, 4.62, z)
	for i in 8:
		var dir := Vector3.RIGHT.rotated(Vector3.UP, i * PI / 4)
		var across := dir.cross(Vector3.UP)
		m.face([center, center + dir * 0.73 + across * 0.44, center + dir * 0.89, center + dir * 0.4 - across * 0.05], STEEL)
	m.column(x, z, 4.59, 4.67, 0.27, ORANGE, 0.2)


static func _stack(m: Metal, x: float, z: float, height: float, r: float) -> void:
	m.column(x, z, 4.19, 4.71, r * 1.44, INK, r * 1.32)
	m.column(x, z, 4.71, 5.25, r * 1.32, OXIDE, r)
	m.column(x, z, 5.25, height - 0.35, r, HULL, r * 0.83)
	m.column(x, z, 5.21, 5.44, r * 1.06, STEEL)
	m.column(x, z, height - 1.55, height - 1.01, r * 0.96, ORANGE, r * 0.93)
	m.column(x, z, height - 0.73, height - 0.31, r * 0.91, OXIDE)
	m.column(x, z, height - 0.34, height - 0.13, r * 1.04, INK)
	# Recessed flue. The cap hides the hot lining when seen from ground level.
	m.column(x, z, height - 0.13, height, r * 1.06, STEEL)
	m.column(x, z, height, height + 0.01, r * 0.84, VOID)
	m.column(x, z, height + 0.01, height + 0.015, r * 0.65, HEAT, -1, 0.48)
	var mid := Vector3(x, height + 0.18, z)
	for i in 12:
		var a := Vector3.RIGHT.rotated(Vector3.UP, (i + 0.5) * PI / 6) * r
		var b := a.rotated(Vector3.UP, PI / 6)
		var drop := Vector3.DOWN * 0.19
		var inner := mid + a * 0.82
		var next := mid + b * 0.82
		m.face([inner, mid + a, mid + b, next], RIM)
		m.face([inner, next, next + drop, inner + drop], INK)
		m.face([mid + a, mid + a + drop, mid + b + drop, mid + b], IRON)
	for s: int in [-1, 1]:
		m.box(Vector3(x + s * r * 1.01, height - 0.22, z), Vector3(0.17, 0.15, 0.22), HEAT, 0.04, 1.6)


# The mouth is raked back so the player can see into it from above.
# Each loop runs counterclockwise from the lower left, in the plane of the rim.
static func _lip(width: float, height: float, corner: float, depth: float) -> PackedVector3Array:
	var points := PackedVector3Array()
	for p: Vector2 in [Vector2(corner - width, -height), Vector2(width - corner, -height),
			Vector2(width, corner - height), Vector2(width, height - corner),
			Vector2(width - corner, height), Vector2(corner - width, height),
			Vector2(-width, height - corner), Vector2(-width, corner - height)]:
		points.append(Vector3(p.x, 1.62 + p.y * 0.8 - depth * 0.6, -0.88 - p.y * 0.6 - depth * 0.8))
	return points


static func _ring(m: Metal, outer: PackedVector3Array, inner: PackedVector3Array,
		paint: Color, light := 0.0) -> void:
	for i in outer.size():
		m.face([outer[i-1], outer[i], inner[i], inner[i-1]], paint, light)


static func _furnace(m: Metal) -> void:
	var shell := _lip(MOUTH, 1.06, 0.34, 0.0)
	var back := shell.duplicate()
	for i in back.size():
		back[i].z = -2.21
	_ring(m, back, shell, IRON)
	back.reverse()
	m.face(back, IRON)
	var edge := _lip(1.33, 0.98, 0.30, -0.055)
	var bevel := _lip(1.20, 0.86, 0.25, -0.055)
	var throat := _lip(1.11, 0.77, 0.22, 0.06)
	var lining := _lip(1.06, 0.70, 0.20, 0.37)
	var hearth := _lip(0.90, 0.53, 0.16, 0.72)
	_ring(m, shell, edge, RIM)
	_ring(m, edge, bevel, INK)
	_ring(m, bevel, throat, Color("7e4231"), 0.12)
	_ring(m, throat, lining, Color("59261c"), 0.4)
	_ring(m, lining, hearth, Color("c6380e"), 0.90)
	# Grade the refractory from deep red at the hood to gold at the melt.
	var colors := PackedColorArray()
	for p in hearth:
		colors.append(Color("ffca4d").lerp(Color("9b200c"), inverse_lerp(0.81, 1.61, p.y)))
	m.gradient_face(hearth, colors, 1.18)
	# A shallow molten bath draws the eye to the loading edge.
	m.box(Vector3(0, 0.90, -0.95), Vector3(1.92, 0.09, 1.18), HEAT, 0.12, 1.25)
	m.box(Vector3(0, 0.95, -0.96), Vector3(1.70, 0.05, 1.0), HOT, 0.16, 1.30)
	# A low, vented hood follows the rear edge of the furnace.
	m.box(Vector3(0, 2.39, -1.76), Vector3(2.83, 0.20, 0.99), INK, 0.13)
	m.box(Vector3(0, 2.49, -1.74), Vector3(2.71, 0.10, 0.96), STEEL, 0.10)
	m.box(Vector3(0, 2.56, -1.78), Vector3(2.14, 0.11, 0.62), IRON, 0.09)
	for i in 6:
		m.box(Vector3((i - 2.5) * 0.32, 2.61, -1.78), Vector3(0.19, 0.042, 0.43), INK, 0.035)
	# Heat exchanger on the back, visible from the service aisle.
	m.box(Vector3(0, 1.51, -2.22), Vector3(1.88, 1.18, 0.10), INK, 0.05)
	for i in 5:
		m.box(Vector3(0, 1.09 + i * 0.21, -2.27), Vector3(1.64, 0.11, 0.09), STEEL)
	# Lower front sill. A pair of chunky guard rails flank the hot loading edge.
	m.box(Vector3(0, 0.68, -1.13), Vector3(2.58, 0.34, 2.10), IRON, 0.13)
	m.box(Vector3(0, 0.88, -0.23), Vector3(2.13, 0.14, 0.38), INK, 0.055)
	m.box(Vector3(0, 0.96, -0.22), Vector3(1.75, 0.065, 0.30), STEEL, 0.025)
	for s: int in [-1, 1]:
		m.box(Vector3(s * 1.12, 0.96, -0.34), Vector3(0.30, 0.49, 0.61), STEEL, 0.08)
		m.box(Vector3(s * 1.12, 1.20, -0.33), Vector3(0.31, 0.11, 0.58), ORANGE, 0.05)


static func _conveyor(m: Metal, s: int) -> void:
	var x := 2.04 * s
	var z := -0.76
	m.box(Vector3(x, 0.84, -1.16), Vector3(1.13, 0.62, 1.87), IRON, 0.12)
	_grate(m, x, 0.83, -0.20, 0.86, 2)
	m.box(Vector3(x, 1.14, z), Vector3(1.30, 0.18, 1.26), INK, 0.06)
	for i in 5:
		var a := Vector3(x - 0.50 + i * 0.25, 1.23, z)
		m.pipe(a + Vector3.FORWARD * 0.48, a + Vector3.BACK * 0.48, 0.104, STEEL, -1, 8)
	for j: int in [-1, 1]:
		m.box(Vector3(x, 1.25, z + j * 0.53), Vector3(1.28, 0.27, 0.14), OXIDE)
		m.box(Vector3(x, 1.39, z + j * 0.53), Vector3(1.29, 0.07, 0.15), COPPER)
	m.box(Vector3(x, 1.22, -0.14), Vector3(0.71, 0.08, 0.04), GOLD, 0, 0.68)
	# Paired cooling lines wrap over the rear of each conveyor.
	for j in 2:
		var high := Vector3(x + s * 0.22, 1.84 + j * 0.51, -1.64 - 0.34 * j)
		var bend := high + Vector3(s * 0.17, -0.19, 0)
		m.pipe(high, high + Vector3(-s * 1.02, 0, 0), 0.158, COPPER)
		m.pipe(high, bend, 0.16, COPPER)
		m.pipe(bend, Vector3(bend.x, 0.51, bend.z), 0.158, COPPER)
		m.pipe(high, high + Vector3(-s * 0.16, 0, 0), 0.20, STEEL)
		m.pipe(bend, bend + Vector3.DOWN * 0.13, 0.20, STEEL)
		m.pipe(high + Vector3(-s * 0.68, 0, 0), high + Vector3(-s * 0.90, 0, 0), 0.21, INK)


static func machinery() -> ArrayMesh:
	var m := Metal.new()
	var z := PLANT.get_center().y
	m.box(Vector3(0, 0.23, z), Vector3(5.7, 0.33, 2.32), INK, 0.24)
	m.box(Vector3(0, 0.44, z), Vector3(5.57, 0.12, 2.18), STEEL, 0.19)
	m.box(Vector3(0, 0.52, z), Vector3(5.39, 0.082, 2.03), IRON, 0.21)
	_furnace(m)
	_conveyor(m, -1)
	_conveyor(m, 1)
	return m.finish()

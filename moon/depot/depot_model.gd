@tool
extends RefCounted
## A reinforced storage module on the same foundation as the trading post.

const Base := preload("res://moon/shop/shop_model.gd")
const Metal := preload("res://moon/refinery/metalwork.gd")
const P := preload("res://moon/refinery/refinery_model.gd")
const HALF_WIDTH := Base.HALF_WIDTH
const HALF_DEPTH := Base.HALF_DEPTH
const DOOR := Base.DOOR
const WALL := Base.WALL
const DECK := Base.DECK
const BANK := Rect2(-2.96, -3.08, 5.92, 2.58)
const BLUE := Color("33658d")
const NAVY := Color("243950")
const SKY := Color("62adcd")
const ICE := Color("9cedfc")
const AMBER := Color("ffb642")


static func floor_plate() -> ArrayMesh:
	return Base.floor_plate()


static func sill() -> ArrayMesh:
	return Base.sill()


static func corner(side: int) -> ArrayMesh:
	var m := Metal.new()
	var p := Vector3((HALF_WIDTH - 0.26) * (1 if side < 2 else -1), 0,
			(HALF_DEPTH - 0.26) * (1 if side in [0, 3] else -1))
	m.box(p + Vector3.UP * 1.80, Vector3(0.83, 2.76, 0.83), P.IRON, 0.17)
	for y: float in [0.68, 2.95]:
		m.box(p + Vector3.UP * y, Vector3(0.94, 0.36, 0.94), BLUE, 0.13)
		m.box(p + Vector3.UP * (y + 0.02), Vector3(0.965, 0.09, 0.965), P.IVORY, 0.15)
	return m.finish()


static func wall(side: int) -> ArrayMesh:
	var m := Metal.new()
	m.basis = Basis(Vector3.UP, side * PI / 2)
	var z := HALF_WIDTH if side % 2 else HALF_DEPTH
	var half := (HALF_DEPTH if side % 2 else HALF_WIDTH) - 0.64
	var gap := DOOR if side == 0 else 0.0
	for s: int in [-1, 1]:
		var x := s * (half + gap) * 0.5
		var width := half - gap
		m.box(Vector3(x, 1.84, z - 0.26), Vector3(width, 2.85, WALL), NAVY, 0.04)
		m.box(Vector3(x, 1.91, z), Vector3(width - 0.10, 2.20, 0.1), BLUE)
		m.box(Vector3(x, 2.42, z + 0.06), Vector3(width - 0.1, 0.38, 0.06), P.HULL)
		for i in (2 if not side else 4):
			var offset := x + i * 0.68 - (0.34 if not side else 1.02)
			m.box(Vector3(offset, 1.79, z + 0.09), Vector3(0.12, 2.51, 0.18), P.STEEL, 0.035)
		if not side:
			m.box(Vector3(s * 1.56, 1.47, z + 0.23), Vector3(0.36, 2.94, 0.55), P.IRON, 0.08)
			m.box(Vector3(s * 1.56, 1.53, z + 0.515), Vector3(0.1, 1.91, 0.06), ICE, 0, 1.4)
	return m.finish()


static func roof() -> ArrayMesh:
	var m := Metal.new()
	m.box(Vector3(0, 3.27, 0), Vector3(8.05, 0.41, 7.69), P.INK, 0.41)
	m.box(Vector3(0, 3.56, 0), Vector3(7.91, 0.34, 7.56), BLUE, 0.38)
	m.box(Vector3(0, 3.78, 0), Vector3(7.36, 0.22, 7.13), NAVY, 0.33)
	for i in range(-4, 5):
		m.box(Vector3(i * 0.74, 3.90, 0), Vector3(0.69, 0.08, 6.84), BLUE, 0.035)
	for s: int in [-1, 1]:
		m.box(Vector3(s * 2.19, 3.89, 0), Vector3(0.42, 0.34, 7.48), P.HULL, 0.06)
		m.box(Vector3(s * 2.19, 3.92, 3.36), Vector3(0.55, 0.35, 0.21), P.IRON)
	m.box(Vector3(0, 3.23, 3.96), Vector3(5.45, 1, 0.86), P.INK, 0.13)
	m.box(Vector3(0, 3.73, 3.94), Vector3(5.57, 0.08, 0.99), P.IVORY, 0.1)
	m.box(Vector3(0, 2.71, 4.11), Vector3(2.85, 0.07, 0.32), ICE, 0, 1.4)
	# A brass latch on two ice-blue bars, readable from the orbital camera.
	m.box(Vector3(0, 3.98, 0), Vector3(3.05, 0.11, 2.76), P.INK, 0.23)
	for z: float in [-0.48, 0.48]:
		m.box(Vector3(0, 4.05, z), Vector3(2.40, 0.055, 0.73), SKY, 0.06, 0.35)
	for x: float in [-0.74, 0.74]:
		m.box(Vector3(x, 4.10, 0), Vector3(0.19, 0.08, 1.7), P.IVORY)
	m.box(Vector3(0, 4.11, 0), Vector3(0.56, 0.12, 0.52), AMBER, 0.06, 0.6)
	return m.finish()


static func lockers() -> ArrayMesh:
	var m := Metal.new()
	m.box(Vector3(0, 1.38, -2.29), Vector3(5.94, 2.66, 1.57), P.INK, 0.10)
	m.box(Vector3(0, 2.79, -2.28), Vector3(6.01, 0.21, 1.70), P.STEEL, 0.09)
	for col in range(-2, 3):
		for row in 3:
			var p := Vector3(col * 1.15, 0.61 + row * 0.82, -1.43)
			m.box(p, Vector3(1.09, 0.76, 0.23), BLUE if (col + row) % 2 else NAVY, 0.05)
			m.box(p + Vector3(0, 0.18, 0.124), Vector3(0.72, 0.10, 0.05), P.INK)
			m.box(p + Vector3(0, 0.18, 0.161), Vector3(0.50, 0.06, 0.05), P.HULL)
			m.box(p + Vector3(-0.36, -0.15, 0.124), Vector3(0.12, 0.07, 0.06), ICE, 0, 1.2)
	# Bright inset keypad and a recessed yellow transfer hatch.
	m.box(Vector3(0, 0.84, -1.05), Vector3(2.36, 1.58, 1.04), P.IRON, 0.13)
	m.box(Vector3(0, 1.54, -1.03), Vector3(2.43, 0.22, 1.12), AMBER, 0.1)
	m.box(Vector3(0, 1.66, -1.05), Vector3(2.18, 0.06, 0.89), P.INK, 0.06)
	m.box(Vector3(0, 1.71, -1.05), Vector3(1.71, 0.05, 0.53), ICE, 0.04, 1.6)
	m.box(Vector3(0, 0.87, -0.522), Vector3(1.85, 0.61, 0.07), P.VOID)
	m.box(Vector3(0, 0.57, -0.451), Vector3(1.86, 0.10, 0.22), AMBER, 0.025)
	return m.finish()

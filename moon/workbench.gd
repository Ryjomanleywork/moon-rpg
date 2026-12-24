@tool
extends MeshInstance3D
## A freestanding outdoor fabrication station. Its mesh, click target and
## collision footprint all follow this node, independently of the refinery.

const Metal := preload("res://moon/refinery/metalwork.gd")
const Palette := preload("res://moon/refinery/refinery_model.gd")
const ID := 4
const FOOTPRINT := Vector2(2.24, 1.50)


func _validate_property(property: Dictionary) -> void:
	if property.name == "mesh":
		property.usage &= ~PROPERTY_USAGE_STORAGE


func bounds() -> Rect2:
	return Rect2(Vector2(position.x, position.z) - FOOTPRINT / 2, FOOTPRINT)


func stand() -> Vector2:
	return Vector2(position.x, bounds().end.y + 0.48)


func _ready() -> void:
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://moon/refinery/metal.gdshader")
	material_override = paint
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 1.7, 0.12)
	lamp.light_color = Color("91eeff")
	lamp.omni_range = 1.6
	lamp.light_energy = 1.2
	add_child(lamp)
	var m := Metal.new()
	# Sink the skid into the slope to keep the cabinet level.
	m.box(Vector3(0, -0.18, 0), Vector3(FOOTPRINT.x, 0.36, FOOTPRINT.y), Palette.INK, 0.16)
	m.box(Vector3(0, -0.035, 0), Vector3(2.20, 0.09, 1.46), Palette.STEEL, 0.15)
	var teal := Color("39777c")
	# Steel cabinet, recessed drawers and a clamping bed under a task light.
	m.box(Vector3.UP * 0.1, Vector3(1.84, 0.20, 1.08), Palette.VOID, 0.09)
	m.box(Vector3.UP * 0.52, Vector3(1.91, 0.78, 1.15), teal, 0.11)
	m.box(Vector3.UP * 0.93, Vector3(2.00, 0.17, 1.24), Palette.INK, 0.085)
	m.box(Vector3.UP * 1.025, Vector3(1.95, 0.08, 1.20), Palette.RIM, 0.06)
	m.box(Vector3(0, 1.06, 0.045), Vector3(1.62, 0.06, 0.87), Palette.IRON, 0.05)
	for h in [0.34, 0.63]:
		m.box(Vector3(-0.32, h, 0.58), Vector3(0.98, 0.25, 0.07), Palette.IRON)
		m.box(Vector3(-0.32, h + 0.05, 0.63), Vector3(0.52, 0.052, 0.062), Palette.RIM)
	m.box(Vector3(0.51, 0.53, 0.59), Vector3(0.51, 0.49, 0.09), Palette.INK, 0.025)
	for i in 3:
		m.box(Vector3(0.51, 0.64 - i * 0.105, 0.644), Vector3(0.31, 0.049, 0.03),
				Palette.ICE if i == 0 else Palette.STEEL, 0, 0.7 if i == 0 else 0.0)
	for s: int in [-1, 1]:
		m.box(Vector3(0, 1.10, 0.04 + s * 0.22), Vector3(1.43, 0.055, 0.065), Palette.RIM)
		m.box(Vector3(s * 0.50, 1.16, 0.04), Vector3(0.36, 0.13, 0.62), Palette.VOID, 0.035)
		m.box(Vector3(s * 0.47, 1.27, 0.04), Vector3(0.26, 0.20, 0.52), Palette.GOLD, 0.037)
		m.box(Vector3(s * 0.32, 1.31, 0.04), Vector3(0.08, 0.19, 0.54), Palette.STEEL)
		m.box(Vector3(s * 0.86, 1.47, -0.44), Vector3(0.14, 0.91, 0.18), Palette.IRON, 0.03)
		m.pipe(Vector3(s * 0.86, 1.87, -0.44), Vector3(s * 0.86, 1.96, -0.10), 0.085, teal)
	m.box(Vector3(0, 1.98, -0.09), Vector3(1.92, 0.19, 0.34), teal, 0.08)
	m.box(Vector3(0, 1.91, 0.02), Vector3(1.66, 0.12, 0.17), Palette.ICE, 0.03, 1.5)
	mesh = m.finish()

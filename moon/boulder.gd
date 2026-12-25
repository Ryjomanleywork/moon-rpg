@tool
extends MeshInstance3D

signal availability_changed

enum Shape { SHELF, SPIRE, SHARD, METEOR }
const Cargo := preload("res://pack/cargo.gd")
const REFILL_SECONDS := 15.0

@export var description := ""
@export var vein_id := 0
## Inclusive range rolled once per fresh vein. Zero leaves an ordinary rock.
@export var ore_yield := Vector2i.ZERO
@export var shape := Shape.SHELF:
	set(value):
		shape = value
		if is_node_ready():
			_build()

var _ore_left := 0

var item: StringName:
	get:
		return Cargo.METEORIC_IRON if shape == Shape.METEOR else Cargo.LUNAR_ORE

var required_level: int:
	get:
		return 2 if item == Cargo.METEORIC_IRON else 1


# Keep generated geometry out of the scene file when saving in the editor.
func _validate_property(property: Dictionary) -> void:
	if property.name == "mesh":
		property.usage &= ~PROPERTY_USAGE_STORAGE


func _ready() -> void:
	if has_vein() and not Engine.is_editor_hint():
		_refill()
	else:
		_build()


func has_vein() -> bool:
	return ore_yield.y > 0


func has_ore() -> bool:
	return _ore_left > 0


func is_depleted() -> bool:
	return has_vein() and not has_ore()


func sync_availability(available: bool) -> void:
	var changed := has_ore() != available
	_ore_left = int(available)
	if changed:
		_build()
		availability_changed.emit()


func take_ore() -> bool:
	if not has_ore():
		return false
	_ore_left -= 1
	if is_depleted():
		_build()
		availability_changed.emit()
		get_tree().create_timer(REFILL_SECONDS, false).timeout.connect(_refill)
	return true


func _refill() -> void:
	_ore_left = randi_range(clampi(ore_yield.x, 1, ore_yield.y), ore_yield.y)
	_build()
	availability_changed.emit()


# Each horizontal section describes height, two radii and a lateral offset.
# Offset summits break up the silhouette when viewed from above.
func _build() -> void:
	var sections: Array[Vector4]
	var tint: Color
	var sides: int
	match shape:
		Shape.SHELF:
			sections = [
				Vector4(-0.3, 1.44, 1.09, 0),
				Vector4(0.41, 1.4, 1.01, 0.03),
				Vector4(0.59, 1.285, 0.86, -0.04),
				Vector4(0.73, 1.33, 0.93, -0.1),
				Vector4(1.24, 1.09, 0.77, -0.2),
				Vector4(1.63, 0.75, 0.47, -0.38),
			]
			tint = Color("77716d")
			sides = 9
		Shape.SPIRE:
			sections = [
				Vector4(-0.3, 1.22, 0.94, 0),
				Vector4(0.73, 1.00, 0.79, -0.05),
				Vector4(1.15, 0.89, 0.63, 0.04),
				Vector4(1.81, 0.65, 0.47, 0.18),
				Vector4(2.13, 0.41, 0.26, 0.42),
			]
			tint = Color("616876")
			sides = 7
		Shape.METEOR:
			sections = [
				Vector4(-0.35, 1.16, 1.02, 0),
				Vector4(0.49, 1.28, 1.05, 0.04),
				Vector4(1.18, 1.06, 0.82, -0.02),
				Vector4(1.53, 0.78, 0.61, -0.20),
				Vector4(1.75, 0.43, 0.35, -0.29),
			]
			tint = Color("685757")
			sides = 8
		_:
			sections = [
				Vector4(-0.22, 0.94, 0.70, 0),
				Vector4(0.45, 0.84, 0.63, 0.02),
				Vector4(0.84, 0.48, 0.36, 0.24),
			]
			tint = Color("8e8376")
			sides = 6

	# Tint changes only when empty. Keep the seeded geometry identical for picking.
	if has_vein():
		set_instance_shader_parameter("depleted", is_depleted() and not Engine.is_editor_hint())
	if is_depleted() and not Engine.is_editor_hint():
		tint = Color("494745")
	var rng := RandomNumberGenerator.new()
	rng.seed = 84 + shape + (vein_id * 73 if vein_id > 2 else 0)
	var stone := SurfaceTool.new()
	stone.begin(Mesh.PRIMITIVE_TRIANGLES)
	var below := PackedVector3Array()
	for section in sections:
		var ring := PackedVector3Array()
		for i in sides:
			var angle := TAU * i / sides + rng.randf_range(-0.11, 0.11)
			var scale_factor := rng.randf_range(0.88, 1.12)
			ring.append(Vector3(section.w + cos(angle) * section.y * scale_factor,
				section.x + rng.randf_range(-0.112, 0.112), sin(angle) * section.z * scale_factor))
		if not below.is_empty():
			for i in sides:
				var j := (i + 1) % sides
				var shade := tint.lightened(rng.randf_range(-0.13, 0.08))
				_face(stone, below[i], below[j], ring[i], shade)
				_face(stone, ring[i], below[j], ring[j], shade.lightened(0.065))
		below = ring
	for i in range(1, sides - 1):
		_face(stone, below[0], below[i], below[i + 1], tint.lightened(0.28))
	mesh = stone.commit()


func _face(stone: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, tint: Color) -> void:
	stone.set_normal((c - a).cross(b - a).normalized())
	for v in [a, b, c]:
		stone.set_color(tint.darkened(0.48 * (1.0 - smoothstep(-0.15, 0.75, v.y))))
		stone.add_vertex(v)

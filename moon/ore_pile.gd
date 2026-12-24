extends MeshInstance3D
## Small, recoverable clusters of loose ore. They never block movement.

const CENTER := Vector3.UP * 0.14
const RADIUS := 0.27
const Cargo := preload("res://pack/cargo.gd")
var item := Cargo.LUNAR_ORE
var pile_id := 0
var amount := 0


func _ready() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	if item == Cargo.METEORIC_IRON:
		_crystal(surface, Vector3(-0.11, 0, 0.04), Vector3(-0.03, 0.19, 0.03), 0.14)
		_crystal(surface, Vector3(0.04, 0, -0.06), Vector3(0.02, 0.29, -0.01), 0.18)
		_crystal(surface, Vector3(0.09, 0, 0.10), Vector3(0.08, 0.16, 0.05), 0.12)
	else:
		_crystal(surface, Vector3(-0.12, 0, 0.01), Vector3(-0.04, 0.24, 0), 0.105)
		_crystal(surface, Vector3(0.02, 0, -0.04), Vector3(0.05, 0.36, -0.02), 0.13)
		_crystal(surface, Vector3(0.08, 0, 0.09), Vector3(0.10, 0.19, 0.06), 0.11)
	surface.generate_normals()
	mesh = surface.commit()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.85
	material.emission_enabled = true
	material.emission = Color("571b0a") if item == Cargo.METEORIC_IRON else Color("143454")
	material_override = material


func _crystal(surface: SurfaceTool, base: Vector3, axis: Vector3, radius: float) -> void:
	var shades := [Color("52c2e9"), Color("22598d"), Color("3988bc"), Color("a2edff"), Color("489cd3")]
	if item == Cargo.METEORIC_IRON:
		shades = [Color("ed8451"), Color("742d25"), Color("ab3f26"), Color("ffb475"), Color("c95131")]
	var bottom := base - Vector3.UP * 0.045
	var shoulder := base + axis * 0.68
	for i in 5:
		var a := (Vector3.RIGHT * radius).rotated(Vector3.UP, TAU * i / 5.0)
		var b := (Vector3.RIGHT * radius).rotated(Vector3.UP, TAU * (i + 1) / 5.0)
		surface.set_color(shades[i])
		for point in [bottom + a, shoulder + a, shoulder + b, bottom + a, shoulder + b, bottom + b]:
			surface.add_vertex(point)
		surface.set_color(shades[i].lightened(0.42))
		for point in [shoulder + a, base + axis, shoulder + b]:
			surface.add_vertex(point)

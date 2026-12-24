extends MeshInstance3D
## Recoverable items on the ground. They never block movement.

const CENTER := Vector3.UP * 0.14
const RADIUS := 0.27
const Cargo := preload("res://pack/cargo.gd")
const Pickaxe := preload("res://characters/pickaxe.gd")
var item := Cargo.LUNAR_ORE
var pile_id := 0
var amount := 0


func lay_pickaxe(source: Mesh, normal: Vector3) -> void:
	# Reuse the hand model without its skeleton. Undo the character's 26°
	# stance, lay the head flat, then align it with the local slope.
	var pick := MeshInstance3D.new()
	pick.mesh = source
	var flat := Basis(Vector3.BACK, PI / 2) * Basis(Vector3.UP, deg_to_rad(26))
	# The handle is thinner than the head. Tip it down until both touch.
	flat = Basis(Vector3.RIGHT, deg_to_rad(-2.6)) * flat
	pick.basis = Basis(Quaternion(Vector3.UP, normal.normalized())) * Basis(Vector3.UP, -0.7) * flat
	pick.position = normal * 0.054 - pick.basis * source.get_aabb().get_center()
	Pickaxe.fit(pick, Cargo.ITEMS.find_key(item))
	add_child(pick)


func _ready() -> void:
	if item in Cargo.PICKS:
		return
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	if item in [Cargo.LUNAR_BAR, Cargo.IRON_BAR]:
		_ingot(surface, Color("a5cbe4") if item == Cargo.LUNAR_BAR else Color("d88654"))
	elif item == Cargo.METEORIC_IRON:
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
	material.emission = Color("571b0a") if item in [Cargo.METEORIC_IRON, Cargo.IRON_BAR] else Color("143454")
	material_override = material


func _ingot(surface: SurfaceTool, tint: Color) -> void:
	var bottom := PackedVector3Array()
	var top := PackedVector3Array()
	for xz: Vector2 in [Vector2(-1,-1), Vector2(1,-1), Vector2(1,1), Vector2(-1,1)]:
		var p := Vector3(xz.x * 0.24, 0, xz.y * 0.14).rotated(Vector3.UP, 0.42)
		bottom.append(p - Vector3.UP * 0.03)
		top.append(p * 0.78 + Vector3.UP * 0.16)
	surface.set_color(tint.lightened(0.26))
	for i in [0, 1, 2, 0, 2, 3]:
		surface.add_vertex(top[i])
	for i in 4:
		surface.set_color(tint.darkened(0.12 if i % 2 else 0.32))
		for point in [bottom[i-1], bottom[i], top[i], bottom[i-1], top[i], top[i-1]]:
			surface.add_vertex(point)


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

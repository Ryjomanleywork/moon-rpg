@tool
extends RefCounted
## Batch the flat faces of one independently removable section into one surface.

var basis := Basis.IDENTITY
var _mesh := SurfaceTool.new()


func _init() -> void:
	_mesh.begin(Mesh.PRIMITIVE_TRIANGLES)


func finish() -> ArrayMesh:
	_mesh.index()
	return _mesh.commit()


# Face vertices are counterclockwise as seen from outside. Reverse for Godot.
func face(points: PackedVector3Array, paint: Color, light := 0.0) -> void:
	points = Transform3D(basis, Vector3.ZERO) * points
	var normal := (points[1] - points[0]).cross(points[2] - points[0]).normalized()
	_mesh.set_normal(normal)
	_mesh.set_color(paint)
	_mesh.set_uv(Vector2(light, 0))
	for i in range(2, points.size()):
		_mesh.add_vertex(points[0])
		_mesh.add_vertex(points[i])
		_mesh.add_vertex(points[i - 1])


func gradient_face(points: PackedVector3Array, colors: PackedColorArray, light: float) -> void:
	points = Transform3D(basis, Vector3.ZERO) * points
	_mesh.set_normal((points[1] - points[0]).cross(points[2] - points[0]).normalized())
	_mesh.set_uv(Vector2(light, 0))
	for i in range(2, points.size()):
		for index in [0, i, i - 1]:
			_mesh.set_color(colors[index])
			_mesh.add_vertex(points[index])


func _join(bottom: PackedVector3Array, top: PackedVector3Array, paint: Color, light: float) -> void:
	for i in bottom.size():
		face([bottom[i - 1], top[i - 1], top[i], bottom[i]], paint, light)
	face(bottom, paint, light)
	top.reverse()
	face(top, paint, light)


func box(at: Vector3, size: Vector3, paint: Color, bevel := 0.0, light := 0.0) -> void:
	var x := size.x * 0.5
	var z := size.z * 0.5
	var corners := PackedVector2Array([Vector2(-x, -z), Vector2(x, -z), Vector2(x, z), Vector2(-x, z)])
	if bevel > 0:
		var b := minf(bevel, minf(x, z) * 0.95)
		corners = PackedVector2Array([Vector2(-x + b, -z), Vector2(x - b, -z), Vector2(x, -z + b),
				Vector2(x, z - b), Vector2(x - b, z), Vector2(-x + b, z), Vector2(-x, z - b), Vector2(-x, -z + b)])
	var bottom := PackedVector3Array()
	var top := PackedVector3Array()
	for p in corners:
		bottom.append(at + Vector3(p.x, -size.y * 0.5, p.y))
		top.append(at + Vector3(p.x, size.y * 0.5, p.y))
	_join(bottom, top, paint, light)


func pipe(a: Vector3, b: Vector3, radius: float, paint: Color, end_radius := -1.0,
		sides := 10, light := 0.0) -> void:
	var axis := a.direction_to(b)
	var u := Vector3.RIGHT if absf(axis.x) < 0.9 else Vector3.UP
	var v := u.cross(axis).normalized()
	u = axis.cross(v)
	var bottom := PackedVector3Array()
	var top := PackedVector3Array()
	for i in sides:
		var angle := TAU * (i + 0.5) / sides
		var radial := u * cos(angle) + v * sin(angle)
		bottom.append(a + radial * radius)
		top.append(b + radial * (radius if end_radius < 0 else end_radius))
	_join(bottom, top, paint, light)


func column(x: float, z: float, low: float, high: float, radius: float, paint: Color,
		end_radius := -1.0, light := 0.0) -> void:
	pipe(Vector3(x, low, z), Vector3(x, high, z), radius, paint, end_radius, 12, light)

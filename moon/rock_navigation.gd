extends RefCounted
## Continuous XZ movement around the moon's static, separated boulders.

const CLEARANCE := 0.4
const EPSILON := 0.00001
const HEAD_ON := cos(deg_to_rad(5.0))

class Contact:
	var fraction := 1.0
	var normal := Vector2.ZERO

var _outlines: Array[PackedVector2Array] = []
var _graph := AStar2D.new()


func add_rock(faces: PackedVector3Array) -> void:
	var points := PackedVector2Array()
	for v in faces:
		points.append(Vector2(v.x, v.z))
	var hull := Geometry2D.convex_hull(points)
	hull.remove_at(hull.size() - 1)  # The hull repeats its starting point.
	var outline := Geometry2D.offset_polygon(hull, CLEARANCE, Geometry2D.JOIN_ROUND)[0]
	_outlines.append(outline)


func build() -> void:
	# Connect mutually visible corners once, after all the rocks are in place.
	_graph.clear()
	for outline in _outlines:
		for point in outline:
			_connect_point(point)


func _connect_point(point: Vector2) -> int:
	var id := _graph.get_point_count()
	_graph.add_point(id, point)
	for other in id:
		if _sweep(point, _graph.get_point_position(other)) == null:
			_graph.connect_points(id, other)
	return id


func path(start: Vector2, goal: Vector2, inspect := false) -> PackedVector2Array:
	# Approach an inspection from the player's side, even for clicks on the far face.
	for outline in _outlines:
		if Geometry2D.is_point_in_polygon(goal, outline):
			var reference := start if inspect else goal
			var closest := outline[0]
			for i in outline.size():
				var p := Geometry2D.get_closest_point_to_segment(reference, outline[i - 1], outline[i])
				if p.distance_squared_to(reference) < closest.distance_squared_to(reference):
					closest = p
			goal = closest
			break
	if _sweep(start, goal) == null:
		return PackedVector2Array([goal])

	var from_id := _connect_point(start)
	var to_id := _connect_point(goal)
	var route := _graph.get_point_path(from_id, to_id)
	_graph.remove_point(to_id)
	_graph.remove_point(from_id)
	return route.slice(1)


func slide(start: Vector2, motion: Vector2) -> Vector2:
	var point := start
	for i in 3:
		var hit := _sweep(point, point + motion)
		if hit == null:
			return point + motion
		point += motion * hit.fraction
		# A nearly square approach should stop, even on a slightly uneven face.
		if -motion.normalized().dot(hit.normal) >= HEAD_ON:
			return point
		motion = motion.slide(hit.normal) * (1.0 - hit.fraction)
	return point


func _sweep(start: Vector2, end: Vector2) -> Contact:
	# Clip the whole segment against each convex outline. A segment may touch
	# a corner or follow an edge, but cannot pass through the interior.
	var nearest: Contact
	for outline in _outlines:
		var enter := 0.0
		var leave := 1.0
		var normal := Vector2.ZERO
		for i in outline.size():
			var edge := outline[i] - outline[i - 1]
			var outward := edge.orthogonal().normalized()
			var a := outward.dot(start - outline[i])
			var b := outward.dot(end - outline[i])
			if absf(a) < EPSILON:
				a = 0.0
			if absf(b) < EPSILON:
				b = 0.0
			if a >= 0.0 and b >= 0.0:
				leave = 0.0
				break
			if a < 0.0 and b < 0.0:
				continue
			var fraction := a / (a - b)
			if a >= 0.0:
				if fraction >= enter:
					enter = fraction
					normal = outward
			else:
				leave = minf(leave, fraction)
			if enter >= leave:
				break
		if enter < leave and normal != Vector2.ZERO and (nearest == null or enter < nearest.fraction):
			nearest = Contact.new()
			nearest.fraction = enter
			nearest.normal = normal
	return nearest

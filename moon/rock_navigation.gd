extends RefCounted
## Continuous XZ movement around convex footprints on the moon.

const CLEARANCE := 0.4
const EPSILON := 0.00001
const HEAD_ON := cos(deg_to_rad(5.0))

class Contact:
	var fraction := 1.0
	var normal := Vector2.ZERO

var _outlines: Array[PackedVector2Array] = []
var _bounds: Array[Rect2] = []
var _graph := AStar2D.new()


func add_rock(faces: PackedVector3Array) -> void:
	var points := PackedVector2Array()
	for v in faces:
		points.append(Vector2(v.x, v.z))
	var hull := Geometry2D.convex_hull(points)
	hull.remove_at(hull.size() - 1)  # The hull repeats its starting point.
	var outline := Geometry2D.offset_polygon(hull, CLEARANCE, Geometry2D.JOIN_ROUND)[0]
	_outlines.append(outline)
	var bounds := Rect2(outline[0], Vector2.ZERO)
	for point in outline:
		bounds = bounds.expand(point)
	_bounds.append(bounds)


func add_barrier(bounds: Rect2) -> void:
	var rect := bounds.grow(CLEARANCE)
	_bounds.append(rect)
	_outlines.append(PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y),
			rect.end, Vector2(rect.position.x, rect.end.y)]))


func build() -> void:
	# Skip corners buried in the overlap between two joining walls.
	_graph.clear()
	for outline in _outlines:
		for point in outline:
			if not _inside(point):
				_connect_point(point)


func _connect_point(point: Vector2) -> int:
	var id := _graph.get_point_count()
	_graph.add_point(id, point)
	for other in id:
		if _sweep(point, _graph.get_point_position(other), true) == null:
			_graph.connect_points(id, other)
	return id


func _inside(point: Vector2) -> bool:
	# A point on the boundary is walkable, just as in _sweep.
	for index in _outlines.size():
		if not _bounds[index].has_point(point):
			continue
		var outline := _outlines[index]
		var inside := true
		for i in outline.size():
			var outward := (outline[i] - outline[i - 1]).orthogonal().normalized()
			if outward.dot(point - outline[i]) >= -EPSILON:
				inside = false
				break
		if inside:
			return true
	return false


func nearest_walkable(goal: Vector2) -> Vector2:
	if not _inside(goal):
		return goal
	var closest := Vector2.INF
	for outline in _outlines:
		for i in outline.size():
			var p := Geometry2D.get_closest_point_to_segment(goal, outline[i - 1], outline[i])
			if p.distance_squared_to(goal) < closest.distance_squared_to(goal) and not _inside(p):
				closest = p
	return closest


func path(start: Vector2, goal: Vector2) -> PackedVector2Array:
	goal = nearest_walkable(goal)
	if _sweep(start, goal, true) == null:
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


func _sweep(start: Vector2, end: Vector2, any_contact := false) -> Contact:
	# Clip the whole segment against each convex outline. A segment may touch
	# a corner or follow an edge, but cannot pass through the interior.
	var nearest: Contact
	var swept := Rect2(start, end - start).abs()
	for index in _outlines.size():
		if not swept.intersects(_bounds[index], true):
			continue
		var outline := _outlines[index]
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
			# Only sliding needs the closest contact. Visibility queries for
			# the navigation graph can stop as soon as any prop blocks the line.
			if any_contact:
				return nearest
	return nearest

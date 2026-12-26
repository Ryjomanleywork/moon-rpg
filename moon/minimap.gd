extends Control
## Camera-relative scanner. Map clicks use the same continuous navigation as the ground.

signal walk_requested(screen: Vector2, goal: Vector2)

const Surface := preload("res://moon/surface.gd")
const Boulder := preload("res://moon/boulder.gd")
const FONT := preload("res://fonts/Jersey10-Regular.ttf")
const CENTER := Vector2(153, 114)
const RADIUS := 99.0
const COMPASS := Vector2(42, 32)
const PLUS := Vector2(24, 91)
const MINUS := Vector2(24, 131)
const RUN := Vector2(40, 191)
const RUN_LABEL := Rect2(9, 213, 62, 21)
const SCALES := [1.15, 2.25, 3.5, 5.5]
const INK := Color("07101b")
const GOLD := Color("ffcc67")
const ICE := Color("98e2f2")

class Site:
	var title: String
	var icon: Texture2D
	var center: Vector2
	var entrance: Vector2
	var hide_within: float

	func _init(label: String, image: Texture2D, location: Vector2, goal: Vector2, near := 16.0) -> void:
		title = label
		icon = image
		center = location
		entrance = goal
		hide_within = near


var sprint_enabled := false
var _zoom := 1
var _chart := Node2D.new()
var _pins: Dictionary[int, Vector2] = {}
var _sites: Array[Site] = []
var _scroll := 0.0

@onready var _world = get_parent()
@onready var _rig: Node3D = $"../CameraRig"
@onready var _player: Node3D = $"../Colonist"
@onready var _surface: Surface = $"../Surface"


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var mask := Node2D.new()
	mask.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	mask.draw.connect(func(): mask.draw_circle(CENTER, RADIUS, Color.WHITE, true, -1, true))
	add_child(mask)
	mask.add_child(_chart)
	_chart.draw.connect(_draw_chart)
	# Resolve entrances after the rest of the scene is ready.
	_world.ready.connect(_set_sites)
	process_priority = 3


func _set_sites() -> void:
	var shop := _point(_world._shop)
	var depot := _point(_world._depot)
	var plant := _point(_world._refinery)
	_sites = [
		Site.new("HOOT & PYLE'S", preload("res://moon/shop/credit.svg"), shop, shop + Vector2.DOWN * 4.8),
		Site.new("Refinery", preload("res://moon/refinery/furnace.svg"), plant, plant + Vector2.DOWN * 6.0),
		Site.new("Workbench", preload("res://moon/refinery/hammer.svg"), _point(_world._workbench), _world._workbench.stand()),
		Site.new("Crater mine", preload("res://moon/mining_pick.svg"), Vector2(0, -5), Vector2(0, -5), 48.0),
		Site.new("Cargo depot", preload("res://moon/depot/depot.svg"), depot, depot + Vector2.DOWN * 4.8),
	]
	_position_sites(_projection())


func sprinting() -> bool:
	return sprint_enabled or Input.is_key_pressed(KEY_SHIFT)


func _process(_delta: float) -> void:
	if visible:
		_position_sites(_projection())
		queue_redraw()
		_chart.queue_redraw()


func _point(node: Node3D) -> Vector2:
	return Vector2(node.position.x, node.position.z)


func _projection() -> Transform2D:
	var scale_factor: float = SCALES[_zoom]
	var yaw := _rig.rotation.y
	return Transform2D(yaw, Vector2.ONE * scale_factor, 0.0, CENTER - _point(_player).rotated(yaw) * scale_factor)


func _has_point(p: Vector2) -> bool:
	return p.distance_to(CENTER) <= 113 or p.distance_to(COMPASS) <= 27 or p.distance_to(RUN) <= 27 \
			or p.distance_to(PLUS) <= 17 or p.distance_to(MINUS) <= 17 or RUN_LABEL.has_point(p)


func _pin_at(p: Vector2) -> int:
	for i: int in _pins:
		if p.distance_to(_pins[i]) < 12:
			return i
	return -1


func _get_tooltip(p: Vector2) -> String:
	if p.distance_to(RUN) <= 27 or RUN_LABEL.has_point(p):
		return "Toggle sprint  ·  Hold Shift to sprint"
	if p.distance_to(COMPASS) <= 27:
		return "Face north"
	var i := _pin_at(p)
	return "Walk to " + _sites[i].title if i >= 0 else ""


func _gui_input(event: InputEvent) -> void:
	if event is InputEventPanGesture:
		_scroll += event.delta.y * 0.4
		if absf(_scroll) >= 1.0:
			_zoom = clampi(_zoom + signi(int(_scroll)), 0, SCALES.size() - 1)
			_scroll = 0.0
		accept_event()
	if not event is InputEventMouseButton or not event.pressed:
		return
	accept_event()
	var p: Vector2 = event.position
	if event.button_index == MOUSE_BUTTON_WHEEL_UP:
		_zoom = maxi(0, _zoom - 1)
	elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		_zoom = mini(SCALES.size() - 1, _zoom + 1)
	elif event.button_index == MOUSE_BUTTON_LEFT and not (event.ctrl_pressed or event.alt_pressed):
		if p.distance_to(RUN) <= 27 or RUN_LABEL.has_point(p):
			sprint_enabled = not sprint_enabled
		elif p.distance_to(COMPASS) <= 27:
			_rig.rotation.y = 0.0
		elif p.distance_to(PLUS) <= 17:
			_zoom = mini(SCALES.size() - 1, _zoom + 1)
		elif p.distance_to(MINUS) <= 17:
			_zoom = maxi(0, _zoom - 1)
		elif p.distance_to(CENTER) <= RADIUS:
			var i := _pin_at(p)
			var goal: Vector2 = _sites[i].entrance if i >= 0 else _projection().affine_inverse() * p
			walk_requested.emit(global_position + p, goal)


func _draw_chart() -> void:
	var projection := _projection()
	_chart.draw_circle(CENTER, RADIUS + 1, INK)
	_chart.draw_mesh(_surface.chart, null, projection, Color("a9b5c3"))
	_chart.draw_set_transform_matrix(projection)
	for trail: Array in Surface.TRAILS:
		_chart.draw_polyline(trail, Color("695341"), 3.3)
		_chart.draw_polyline(trail, Color("ceb18b"), 2.2)
	for building in [_world._shop, _world._refinery, _world._depot]:
		var half := Vector2(building.W, building.D)
		var outline := Rect2(_point(building) - half, 2 * half)
		_chart.draw_rect(outline, Color("273643"))
		_chart.draw_rect(outline, Color("c3d0cf"), false, 0.7)
		_chart.draw_rect(Rect2(_point(building) + Vector2(-1, half.y - 0.5), Vector2(2, 1)), GOLD)
	_chart.draw_rect(_world._workbench.bounds(), GOLD)
	for rect: Rect2 in _world.get_node("Outpost").footprints:
		_chart.draw_rect(rect, Color("343f50"))
	_chart.draw_set_transform_matrix(Transform2D.IDENTITY)
	for rock: Boulder in _world._veins.values():
		var tint := Color("ff8148") if rock.shape == Boulder.Shape.METEOR else ICE
		_dot(projection * _point(rock), Color("48505e") if rock.is_depleted() else tint, 3.0)
	for pile in _world._drops.get_children():
		_dot(projection * _point(pile), Color("ff5a51"), 2.5)
	_dot(projection * (_point(_world._shop) + Vector2(0, _world._shop.SELLER_Z)), GOLD, 3.0)
	if _world._session:
		for peer in _world._session.peers.values():
			_dot(projection * _point(peer), Color("49f6bd"), 4.0)
	if not _world._route.is_empty():
		var start := CENTER
		for point: Vector2 in _world._route:
			var end := projection * point
			_chart.draw_dashed_line(start, end, Color("eff8ffdf"), 1.6, 3.0)
			start = end
	_draw_sites(projection)
	if not _world._route.is_empty():
		_draw_destination(projection * _world._route[-1])
	_dot(CENTER, Color.WHITE, 4.0)


func _draw_destination(goal: Vector2) -> void:
	var flag := CENTER + (goal - CENTER).limit_length(RADIUS - 18)
	# A crowded pin may have shifted away from the true bearing. Highlight
	# the requested entrance, not whichever icon is nearest the flag.
	for i: int in _pins:
		if _sites[i].entrance.distance_to(_world._route[-1]) < 0.05:
			_chart.draw_arc(_pins[i], 12, 0, TAU, 32, Color("ff5943"), 2.5, true)
			return
	for pos: Vector2 in _pins.values():
		if (flag + Vector2(5, -7)).distance_to(pos) < 20:
			flag = CENTER + (flag - CENTER).limit_length(RADIUS - 46)
			break
	_chart.draw_line(flag, flag + Vector2.UP * 14, INK, 3)
	var pennant := PackedVector2Array([flag + Vector2(0, -14), flag + Vector2(11, -10), flag + Vector2(0, -6)])
	_chart.draw_polyline(pennant, INK, 2.5)
	_chart.draw_colored_polygon(pennant, Color("ff433d"))


func _dot(p: Vector2, color: Color, radius: float) -> void:
	_chart.draw_circle(p, radius + 1.2, INK)
	_chart.draw_circle(p, radius, color)


func _position_sites(projection: Transform2D) -> void:
	_pins.clear()
	for i in _sites.size():
		var delta: Vector2 = projection * _sites[i].center - CENTER
		# At close range, reveal individual deposits and the shopkeeper.
		if delta.length() < _sites[i].hide_within:
			continue
		_pins[i] = _free_pin(delta.limit_length(RADIUS - 14))


func _free_pin(offset: Vector2) -> Vector2:
	# Search on both sides of the bearing. Even from the far rim every
	# landmark needs a separate 24-pixel click target.
	for step in 72:
		var turn := ceili(step * 0.5) * (1 if step % 2 else -1)
		var pos := CENTER + offset.rotated(deg_to_rad(turn * 5.0))
		var free := true
		for other: Vector2 in _pins.values():
			if pos.distance_squared_to(other) < 24 * 24:
				free = false
				break
		if free:
			return pos
	return CENTER + offset


func _draw_sites(projection: Transform2D) -> void:
	for i: int in _pins:
		var pos: Vector2 = _pins[i]
		var delta: Vector2 = projection * _sites[i].center - CENTER
		if delta.length() > RADIUS:
			var dir := (pos - CENTER).normalized()
			var tip := CENTER + dir * (RADIUS - 1)
			_chart.draw_colored_polygon([tip, tip - dir * 6 + dir.orthogonal() * 5, tip - dir * 6 - dir.orthogonal() * 5], GOLD)
		_chart.draw_circle(pos, 11.5, INK)
		_chart.draw_circle(pos, 10, Color("26394b"))
		_chart.draw_texture_rect(_sites[i].icon, Rect2(pos.round() - Vector2(9, 9), Vector2(18, 18)), false)


func _dial(p: Vector2, radius: float, fill: Color) -> void:
	draw_circle(p, radius, INK, true, -1, true)
	draw_circle(p, radius - 2, Color("536881"), true, -1, true)
	draw_arc(p, radius - 3, PI * 0.90, PI * 1.85, 64, Color("a5b5c3"), 2, true)
	draw_circle(p, radius - 5, INK, true, -1, true)
	draw_circle(p, radius - 7, fill, true, -1, true)


func _label(p: Vector2, caption: String, color: Color) -> void:
	draw_string(FONT, p + Vector2(-35, 6), caption, HORIZONTAL_ALIGNMENT_CENTER, 70, 20, color)


func _draw() -> void:
	var hover := get_local_mouse_position()
	_dial(CENTER, 113, Color("263649"))
	for i in 48:
		var dir := Vector2.UP.rotated(TAU * i / 48)
		draw_line(CENTER + dir * 101, CENTER + dir * (106 if i % 4 == 0 else 103), GOLD if i % 12 == 0 else Color("95acbf"), 2, true)
	_dial(COMPASS, 27, Color("2c4459") if hover.distance_to(COMPASS) < 27 else Color("152435"))
	var north := Vector2.UP.rotated(_rig.rotation.y)
	var side := north.orthogonal() * 6
	draw_colored_polygon([COMPASS + north * 17, COMPASS + side, COMPASS - side], Color("fb5741"))
	draw_colored_polygon([COMPASS - north * 17, COMPASS + side, COMPASS - side], Color("b0c3d0"))
	_label(COMPASS + Vector2(0, 34), "N", Color.WHITE)
	for p: Vector2 in [PLUS, MINUS]:
		_dial(p, 17, Color("36506a") if hover.distance_to(p) < 17 else Color("152435"))
		var tint := Color("596879") if (_zoom == 0 and p == MINUS) or (_zoom == SCALES.size() - 1 and p == PLUS) else Color.WHITE
		draw_line(p + Vector2.LEFT * 5, p + Vector2.RIGHT * 5, tint, 2)
		if p == PLUS:
			draw_line(p + Vector2.UP * 5, p + Vector2.DOWN * 5, tint, 2)
	var active := sprinting()
	_dial(RUN, 27, Color("72471e") if active else Color("152435"))
	var ink := GOLD if active or hover.distance_to(RUN) < 27 else ICE
	draw_circle(RUN + Vector2(7, -12), 3.6, ink, true, -1, true)
	for limb in [[-12, -3, -7, -8, 3, -7, 8, -2, 14, -5], [3, -7, -3, 2, -8, 9, -15, 8], [-3, 2, 5, 5, 3, 14]]:
		var line := PackedVector2Array()
		for n in range(0, limb.size(), 2):
			line.append(RUN + Vector2(limb[n], limb[n + 1]))
		draw_polyline(line, ink, 3.5, true)
	draw_rect(RUN_LABEL, INK)
	_label(RUN + Vector2(0, 32), "Sprint", ink)

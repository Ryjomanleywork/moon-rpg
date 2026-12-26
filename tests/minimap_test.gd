extends SceneTree
## Exercise real HUD input, camera-relative navigation and the two gaits.

const Moon := preload("res://moon/movement.gd")
const Map := Moon.Minimap
var m: Moon
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	m = load("res://moon/moon.tscn").instantiate()
	root.add_child(m)
	m.set_process(false)
	await process_frame
	var map := m._minimap
	_check(map.get_global_rect().end.x == root.get_visible_rect().end.x - 16, "Top right anchor")
	_check(not map.get_global_rect().intersects(m._pack.get_global_rect()), "Map clears Space Pack")
	_check(not map.get_global_rect().intersects(m._mining_hud.get_global_rect()), "Map clears XP")
	_check(not map._has_point(Vector2(3, 5)), "Clear corners allow world input")
	var start := map._point(m._player)
	m._rig.rotation.y = PI / 2
	map._process(0)
	_click(Map.CENTER + Vector2.LEFT * 45)
	_check(m._route.size() == 1 and m._route[-1].distance_to(start + Vector2.DOWN * 20) < 0.01, "Rotated map click")
	_click(Map.COMPASS)
	_check(is_zero_approx(m._rig.rotation.y), "Reset north")
	_click(Map.PLUS)
	_check(map._zoom == 2, "Zoom in")
	_click(Map.MINUS)
	_check(map._zoom == 1, "Zoom out")
	m._process(0.25)
	_check(is_equal_approx(start.distance_to(map._point(m._player)), 0.75), "Walking speed")
	_click(Map.RUN)
	m._process(0.25)
	_check(is_equal_approx(start.distance_to(map._point(m._player)), 2.25), "Double speed mid-route")
	_check(m._animation.current_animation == "run/Sprint", "Running animation")
	_click(Map.RUN)
	m._process(0.25)
	_check(m._animation.current_animation == "Walk", "Resume walking mid-route")
	_key(KEY_SHIFT, true)
	_key(KEY_D, true)
	m._process(0.25)
	_check(m._route.is_empty() and is_equal_approx(m._player.position.x - start.x, 1.5), "Shift and WASD")
	_key(KEY_SHIFT, false)
	_key(KEY_D, false)
	m._process(0.25)
	_check(not map.sprinting() and m._animation.current_animation == "RESET", "Stop sprinting")

	# The depot, shop and distant landmarks almost line up west of town.
	for start_point: Vector2 in [Vector2(-53, -34), Vector2(121, 105), Vector2(-100, -168)]:
		m._restore_position({"x": start_point.x, "z": start_point.y, "yaw": 0.0})
		for scale_index in Map.SCALES.size():
			map._zoom = scale_index
			map._process(0)
			for id: int in map._pins:
				_check(map._pin_at(map._pins[id]) == id, "Every pin has a unique click target")

	# Every landmark must be reachable from every other at maximum zoom.
	map._zoom = Map.SCALES.size() - 1
	for i in map._sites.size():
		var begin: Vector2 = map._sites[i].entrance
		m._restore_position({"x": begin.x, "z": begin.y, "yaw": 0.0})
		m._rig.rotation.y = 0.73 * i
		map._process(0)
		for j in map._sites.size():
			if i == j:
				continue
			_check(map._pins.has(j), "Offscreen pin is present")
			if not map._pins.has(j):
				continue
			_click(map._pins[j])
			var end: Vector2 = map._sites[j].entrance
			_check(not m._route.is_empty() and m._route[-1].distance_to(end) < 0.01, "Walk to landmark %d from %d" % [j, i])
			var length := 0.0
			var pos := begin
			for point in m._route:
				length += point.distance_to(pos)
				pos = point
			if i < 4 and j < 4:
				_check(length / Moon.SPEED >= 15.0 and length / Moon.SPEED <= 30.0, "Original landmark spacing")
			elif 0 in [i, j]:
				_check(length / Moon.SPEED < 7.0, "Depot and shop share a short path")
	_check(m._veins.size() == 10, "Ten mineral deposits")
	for rock in m._veins.values():
		var center := map._point(rock)
		for i in 8:
			var approach := center + Vector2.from_angle(TAU * i / 8) * 14
			m._restore_position({"x": approach.x, "z": approach.y, "yaw": 0})
			m._cancel_route()
			m._start_mining(rock)
			var reach := -1.0 if m._route.is_empty() else m._route[-1].distance_to(center)
			_check(reach >= 1.0 and reach <= 2.5, "Mining reach at %s" % rock.name)
	quit(failures)


func _click(p: Vector2) -> void:
	for down in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		click.position = m._minimap.global_position + p
		root.push_input(click, true)


func _key(key: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.pressed = down
	event.physical_keycode = key
	event.keycode = key
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

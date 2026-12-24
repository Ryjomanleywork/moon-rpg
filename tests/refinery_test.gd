extends SceneTree
## Run with godot --headless --script res://tests/refinery_test.gd

const Moon := preload("res://moon/movement.gd")
const Model := preload("res://moon/refinery/refinery_model.gd")
var _moon: Moon
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_moon = load("res://moon/moon.tscn").instantiate()
	root.add_child(_moon)
	_moon.set_process(false)
	var building := _moon._refinery
	var center := Vector2(building.position.x, building.position.z)
	var door := center + Vector2.DOWN * Model.HALF_DEPTH
	var nav := _moon._navigation
	var camera := _moon._rig.camera
	await process_frame
	_restore(center + Vector2.DOWN * 3)
	for part in [building._roof, building._walls[0]]:
		var caster := building.get_node(str(part.name) + "Shadow") as MeshInstance3D
		_check(not part.visible and caster.is_visible_in_tree() and caster.mesh == part.mesh,
				"Cutting away the shell keeps its shadow in place.")
		_check(caster.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
				and not building._surfaces.has(caster), "Hidden walls cannot block clicks.")
	# Both a sign click and a click into the open passage should work from the approach path.
	for height in [3.2, 1.1, 0.1]:
		_restore(center + Vector2(-2, 11.73))
		_check(building._roof.visible, "Closed roof when viewed from the approach path.")
		var target := Vector3(door.x, height, door.y + 0.8)
		_click(camera.unproject_position(target))
		_check(not _moon._route.is_empty(), "Click selects the entrance.")
		_finish_walk()
		_check(building._inside and not building._roof.visible, "Walk in through the opening.")
		_check(is_equal_approx(_moon._player.position.y, Model.DECK - Moon.BOOT_INSET), "Standing on deck.")
		_check(not building._walls[0].visible and building._walls[2].visible, "Only near wall lowers.")
		_click(camera.unproject_position(Vector3(door.x, Model.DECK, door.y + 0.65)))
		_finish_walk()
		_check(not building._inside and building._roof.visible, "Click to exit and restore the roof.")

	# The orange band used to share the exposed end face of the side wall.
	for i in 4:
		var post := building._corners[i]
		var side := building._walls[1 if i < 2 else 3]
		var ray := Vector3.FORWARD if i == 0 or i == 3 else Vector3.BACK
		var start := post.get_aabb().get_center() - ray * 1.5
		start.y = 3.18
		var cap_hit := building._surfaces[post].intersect_ray(start, ray)
		var end_hit := building._surfaces[side].intersect_ray(start, ray)
		_check(not cap_hit.is_empty() and not end_hit.is_empty()
				and ray.dot(end_hit.position - cap_hit.position) > 0.1,
				"The post covers the end of the upper trim with room to spare.")

	_restore(door + Vector2.DOWN * 2.5)
	_key(KEY_W, true)
	for i in 200:
		_moon._process(1.0 / 60.0)
		_check(building._corners[0].visible and building._corners[3].visible, "Posts stay up on entry.")
	_key(KEY_W, false)
	_check(building._inside and not building._roof.visible, "Walk through with W.")
	_check(_here().is_equal_approx(center + Vector2.DOWN * 0.4), "Stop at the furnace.")
	_key(KEY_S, true)
	for i in 150:
		_moon._process(1.0 / 60.0)
		_check(building._corners[0].visible and building._corners[3].visible, "Posts stay up on exit.")
	_key(KEY_S, false)
	_check(not building._inside and building._roof.visible, "Walk out with S.")

	var aisle := center + Vector2(4.0, -3.45)
	_restore(aisle)
	_check(not building._roof.visible, "Restoring a pilot indoors opens the roof immediately.")
	for angle in range(0, 360, 15):
		_moon._rig.rotation_degrees.y = angle
		_moon._process(0.016)
		_check(not building._roof.visible and _here().is_equal_approx(aisle), "Orbit while indoors.")
	_moon._rig.rotation = Vector3.ZERO
	_moon._pack.store_ore(3)
	_moon._drop_ore(0)
	var pile := _moon._drops.get_child(0) as Moon.OrePile
	_check(is_equal_approx(pile.position.y, Model.DECK), "Dropped ore sits on the deck.")
	_moon._take_ore(Vector2.ZERO, pile)
	_check(_moon._pack.ore_count() == 3, "Recover the same stack inside.")

	# The rear and two ends are solid at any frame rate. A click detours via the entrance.
	for offset: Vector2 in [Vector2(0, -7), Vector2(-8, 0), Vector2(8, 0), Vector2(4, 7)]:
		var start := center + offset
		var stop := nav.slide(start, -offset * 2)
		_check(not Moon.Refinery.BOUNDS.has_point(stop - center), "A long step cannot cross a wall.")
		var path := nav.path(start, aisle)
		_check(not path.is_empty() and path[-1] == aisle, "Route reaches the back aisle.")
		var previous := start
		var crossed := false
		for point in path:
			_check(nav.slide(previous, point - previous).distance_to(point) < 0.001, "Every segment is clear.")
			if Geometry2D.segment_intersects_segment(previous, point, door - Vector2(1.8, 0),
					door + Vector2(1.8, 0)) != null:
				crossed = true
			previous = point
		_check(crossed, "Entry route goes through the doorway.")
	_restore(center + Vector2(0, -7))
	_check(not building._roof.visible, "The building cannot hide a pilot behind it.")
	_moon._rig.rotation.y = PI
	_moon._process(0.016)
	_check(building._roof.visible, "Restore the exterior when the camera clears the building.")

	# Orbit low enough to put the whole furnace between the camera and the pilot.
	for z in [0.42, -3.05]:
		var pilot := building.position + Vector3(0, Model.DECK, z)
		for yaw in range(0, 360, 5):
			var eye := pilot + Vector3(0, 6.5, 14).rotated(Vector3.UP, deg_to_rad(yaw))
			building.update_view(pilot, eye)
			if not building._plant.is_visible_in_tree():
				_check(false, "The furnace must stay visible even when it obscures the pilot.")
				break
			var ray := eye.direction_to(building.position + Vector3(0, 1.35, -1.05))
			_check(building.pick(eye, ray, {}).has("desk"), "Click the furnace from either side.")

	# Crossing a cutaway boundary and then nudging back must not flash the wall.
	var feet := building.position + Vector3(0, 0.05, 3)
	for x in [5.0, 5.38, 5.33, 5.37, 5.34, 4.8]:
		building.update_view(feet, building.position + Vector3(x, 7, 11))
		_check(building._walls[1].visible == (x <= 5.0), "Keep the side wall down until the view clears.")
		_check(building._corners[0].visible == building._walls[1].visible,
				"With the entrance open, its east post follows the side wall.")
	# A low, continuous sweep past the corner used to flip a side wall twice in four degrees.
	feet = building.position + Vector3(1, 0.05, 9)
	var last_change := {}
	for yaw in range(110, 251):
		var arm := Vector3.BACK.rotated(Vector3.RIGHT, deg_to_rad(-35)).rotated(Vector3.UP, deg_to_rad(yaw))
		var walls := [building._roof, building._walls[1], building._walls[3]]
		var before := walls.map(func(wall): return wall.visible)
		building.update_view(feet, feet + arm * 7.5)
		for i in walls.size():
			if before[i] != walls[i].visible:
				_check(yaw - last_change.get(i, 0) > 5, "No short flashes during orbit.")
				last_change[i] = yaw
	quit(_failures)


func _here() -> Vector2:
	var pos := _moon._player.position
	return Vector2(pos.x, pos.z)


func _restore(point: Vector2) -> void:
	_moon._restore_position({"x": point.x, "z": point.y, "yaw": 0.0})


func _click(point: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = point
	for down in [true, false]:
		event.pressed = down
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		root.push_input(event, true)


func _finish_walk() -> void:
	for i in 300:
		_moon._process(1.0 / 60.0)
		if _moon._route.is_empty():
			return
	_check(false, "Walk timed out.")


func _key(key: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failures += 1
		push_error(message)

extends SceneTree
## Run with godot --headless --script res://tests/rock_navigation_test.gd

const RockNavigation := preload("res://moon/rock_navigation.gd")
var _navigation := RockNavigation.new()
var _failures := 0


func _initialize() -> void:
	# Each square extends one unit from its center in X and Z.
	for x in [-3.0, 3.0]:
		_navigation.add_rock(PackedVector3Array([
			Vector3(x - 1, 0, -1), Vector3(x + 1, 0, -1),
			Vector3(x + 1, 0, 1), Vector3(x - 1, 0, 1),
		]))
	_navigation.build()

	var start := Vector2(-7, 0)
	var goal := Vector2(7, 0)
	var edge := Vector2(-4 - RockNavigation.CLEARANCE, 0)
	var stop := _navigation.slide(start, goal - start)
	_check(stop.is_equal_approx(edge), "A long move must stop at the first rock.")
	_check(_navigation.slide(stop, Vector2.RIGHT).is_equal_approx(stop), "Head-on creep")
	var slide := _navigation.slide(stop, Vector2(0.4, 0.6))
	_check(slide.is_equal_approx(edge + Vector2(0, 0.6)), "Slide preserves tangential movement.")
	_check(_navigation.path(stop, start).size() == 1, "An unobstructed path is direct.")
	var approach := _navigation.path(start, Vector2(-3.8, 0))
	_check(approach.size() == 1 and approach[0].is_equal_approx(edge), "Target inside rock")
	var inspect := _navigation.path(start, Vector2(-2.2, 0), true)
	_check(inspect.size() == 1 and inspect[0].is_equal_approx(edge), "Inspect from the near side.")

	for origin in [start, stop, slide]:
		var route := _navigation.path(origin, goal)
		_check(route.size() > 1 and route[-1] == goal, "Detour must reach the requested point.")
		var previous: Vector2 = origin
		for waypoint in route:
			var reached := _navigation.slide(previous, waypoint - previous)
			_check(reached.is_equal_approx(waypoint), "Each path segment must be clear.")
			previous = waypoint
	quit(_failures)


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failures += 1
		push_error(message)

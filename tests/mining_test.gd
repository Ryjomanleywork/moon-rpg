extends SceneTree
## Run with godot --headless --script res://tests/mining_test.gd

const Moon := preload("res://moon/movement.gd")
const Boulder := preload("res://moon/boulder.gd")
const Marker := preload("res://moon/click_marker.gd")
var _moon: Moon
var _failures := 0
var _swings := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_moon = load("res://moon/moon.tscn").instantiate()
	var rock := _moon.get_node("Spire") as Boulder
	rock.ore_yield = Vector2i(3, 3)
	root.add_child(_moon)
	_moon.set_process(false)
	var anim := _moon._animation
	anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	anim.animation_started.connect(func(action: StringName):
		if action == &"Mine":
			_swings += 1
	)
	var player := _moon._player
	var original := player.position
	_choose_mine()
	_check(not _moon._route.is_empty() and not _moon._menu.visible, "Mine starts a route.")
	_check(_moon._marker._color == Marker.INTERACT_COLOR, "Show the red interaction X.")
	_advance(20)
	_check(anim.current_animation == &"Walk" and not _moon._pickaxe.visible, "Walk first.")
	_check(not _moon._orbit.visible, "Hide the ring while approaching.")
	_tap_w()
	_advance(180)
	_check(_swings == 0 and not _moon._message.visible, "WASD cancels the approach.")

	_choose_mine()
	_advance(85)
	var stance := player.position
	var forward := Vector3.MODEL_FRONT.rotated(Vector3.UP, player.rotation.y - Moon.MODEL_YAW)
	var toward := rock.position - stance
	toward.y = 0.0
	_check(toward.dot(rock.position - original) > 0, "Approach on the near side.")
	_check(forward.dot(toward.normalized()) > 0.999, "Face the rock before striking.")
	_check(_swings == 1 and _moon._pickaxe.visible, "Show the pick only during the swing.")
	_check(not _moon._message.visible, "No ore during the windup.")
	_check(_moon._orbit.visible and _moon._orbit._progress > 0.0, "Orbit starts on windup.")
	var before := anim.current_animation_position
	_choose_mine()
	_check(anim.current_animation_position == before, "A second click keeps the same swing.")
	_advance(floori((Moon.STRIKE_TIME - before) * 60.0) - 1)
	_check(rock._ore_left == 3 and _moon._orbit._progress < 1.0, "Wait for contact.")
	_advance(3)
	_check(rock._ore_left == 2 and _moon._orbit._flash, "One hit and one full orbit.")
	_check(_moon._message.text == "You collect a piece of lunar ore.", "No remaining count.")
	_advance(61)
	_check(_swings == 2 and player.position == stance, "Continue automatically in place.")
	_check(_moon._orbit.visible and _moon._orbit._progress < 1.0, "Start the next orbit.")
	_tap_w()
	_advance(120)
	_check(not _moon._orbit.visible and not _moon._pickaxe.visible, "WASD hides ring and pick.")
	_check(rock._ore_left == 2 and _swings == 2, "Keep earned hits and cancel the next one.")

	_moon._message.hide()
	player.rotate_y(PI)
	_choose_mine()
	_advance(1)
	_check(_swings == 2 and player.position == stance, "Turn in place if already in reach.")
	_advance(28)
	_check(_swings == 3 and player.position == stance, "Mine again from the same spot.")
	_moon._walk_to(Vector2.ZERO, Vector2(original.x, original.z))
	_advance(120)
	_check(not _moon._message.visible and not _moon._pickaxe.visible, "Walking cancels mining.")
	_check(not _moon._orbit.visible and rock._ore_left == 2, "A partial swing earns no ore.")
	_check(player.position.is_equal_approx(original), "Reach the new destination.")

	_choose_mine()
	_advance(180)
	_check(rock._ore_left == 1 and _swings == 5, "Resume the partially mined vein.")
	_check(_moon._message.text == "You collect a piece of lunar ore.", "No last-hit hint.")
	_moon._open_options(root.get_camera_3d().unproject_position(rock.position + Vector3.UP))
	var mine := _moon._menu.get_node("Rows/Mine") as Button
	_check(mine.is_visible_in_tree() and not mine.disabled, "Menu is live during mining.")
	_advance(120)
	_check(rock.is_depleted() and mine.disabled, "The last hit disables the open menu entry.")
	_check(_moon._message.text.contains("empty"), "Report depletion.")
	_check(not _moon._orbit.visible and not _moon._pickaxe.visible, "Clear the final orbit.")
	_check(anim.current_animation == &"RESET", "Return to idle.")
	_moon._mine(Vector2.ZERO, rock)
	_advance(120)
	_check(_swings == 5 and not rock.take_ore(), "No extra hits on an empty rock.")
	rock._refill()
	_check(rock.has_ore() and not mine.disabled, "Refill makes the vein available again.")
	_advance(120)
	_check(_swings == 5, "Refill waits for a new command.")
	quit(_failures)


func _choose_mine() -> void:
	var rock := _moon.get_node("Spire") as Node3D
	_moon._open_options(root.get_camera_3d().unproject_position(rock.position + Vector3.UP))
	var mine := _moon._menu.get_node("Rows/Mine") as Button
	_check(mine.is_visible_in_tree(), "Mine is available on the tall rock.")
	mine.pressed.emit()


func _tap_w() -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_W
	event.pressed = true
	root.push_input(event, true)
	event.pressed = false
	root.push_input(event, true)


func _advance(frames: int) -> void:
	for i in frames:
		_moon._process(1.0 / 60.0)
		_moon._animation.advance(1.0 / 60.0)


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failures += 1
		push_error(message)

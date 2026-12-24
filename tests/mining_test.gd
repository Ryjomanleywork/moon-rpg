extends SceneTree
## Run with godot --headless --script res://tests/mining_test.gd

const Moon := preload("res://moon/movement.gd")
const Marker := preload("res://moon/click_marker.gd")
var _moon: Moon
var _failures := 0
var _swings := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_moon = load("res://moon/moon.tscn").instantiate()
	root.add_child(_moon)
	_moon.set_process(false)
	var anim := _moon._animation
	anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	anim.animation_started.connect(func(action: StringName):
		if action == &"Mine":
			_swings += 1
	)
	var player := _moon._player
	var rock := _moon.get_node("Spire") as Node3D
	var original := player.position
	_choose_mine()
	_check(not _moon._route.is_empty() and not _moon._menu.visible, "Mine starts a route.")
	_check(_moon._marker._color == Marker.INTERACT_COLOR, "Show the red interaction X.")
	_advance(20)
	_check(anim.current_animation == &"Walk" and not _moon._pickaxe.visible, "Walk first.")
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
	_choose_mine()
	_advance(95)
	_check(_swings == 1 and player.position == stance, "Repeat clicks do not queue swings.")
	_check(_moon._message.visible and _moon._message.text.contains("lunar ore"), "Confirm ore.")
	_check(not _moon._pickaxe.visible and anim.current_animation == &"RESET", "Return to idle.")
	_advance(120)
	_check(_swings == 1, "Mining stops after one action.")

	_moon._message.hide()
	player.rotate_y(PI)
	_choose_mine()
	_advance(1)
	_check(_swings == 1 and player.position == stance, "Turn in place if already in reach.")
	_advance(28)
	_check(_swings == 2 and player.position == stance, "Mine again from the same spot.")
	_tap_w()
	_advance(120)
	_check(not _moon._message.visible and not _moon._pickaxe.visible, "WASD cancels a swing.")

	_choose_mine()
	_advance(60)
	_check(_swings == 3 and _moon._pickaxe.visible, "Can restart after cancellation.")
	_moon._walk_to(Vector2.ZERO, Vector2(original.x, original.z))
	_advance(120)
	_check(not _moon._message.visible and not _moon._pickaxe.visible, "Walking cancels mining.")
	_check(player.position.is_equal_approx(original), "Reach the new destination.")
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

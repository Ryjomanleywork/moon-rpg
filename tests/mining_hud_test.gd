extends SceneTree
## Run with godot --headless --script res://tests/mining_hud_test.gd

const Moon := preload("res://moon/movement.gd")
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var moon: Moon = load("res://moon/moon.tscn").instantiate()
	root.add_child(moon)
	await process_frame
	var hud := moon._mining_hud
	var rock := moon.get_node("Spire") as Moon.Boulder
	hud.restore({"level": 1, "xp": 40, "start": 0, "target": 50})
	_check(not hud.visible and hud._gain == 0, "Joining never shows a reward.")
	_check(hud.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Clicks pass through the tracker.")

	# Enter the first windup using the real walk and mining controls.
	moon._mine(Vector2.ZERO, rock)
	for i in 115:
		moon._process(1.0 / 60.0)
		if hud.visible:
			break
	_check(hud.visible and hud.xp == 40 and hud._gain == 0, "Show progress before contact.")
	_check(is_equal_approx(hud._fraction, 0.8), "Progress starts at the saved value.")
	moon._orbit.position = hud._head_position() - Vector2(0, 28)
	var next := {"level": 2, "xp": 50, "start": 50, "target": 150}
	moon._on_message({"type": "strike", "mining": next, "available": false})
	_check(hud._gain == 10 and hud.level == 2 and hud._level_up, "Show XP and a level up.")
	_check(absf(hud._shift) >= 50, "Leave room for the mining ring.")
	moon._stop_mining()
	hud._process(1.2)
	_check(hud.visible and hud._gain == 0 and hud._fraction == 0.0,
			"Only the tracker lingers after the last reward.")
	hud.award(next)
	_check(hud._gain == 0, "A repeated total cannot replay a reward.")
	hud._process(3.0)
	_check(hud.modulate.a > 0 and hud.modulate.a < 1, "Fade after inactivity.")
	hud.begin()
	_check(hud.modulate.a == 1.0, "Resuming cancels the fade.")
	hud.award({"level": 2, "xp": 60, "start": 50, "target": 150})
	_check(is_equal_approx(hud._fraction, 0.1), "The next bar measures XP within level 2.")
	hud.finish()
	hud._process(5.0)
	_check(not hud.visible and not hud.is_processing(), "Hide while exploring.")
	quit(_failures)


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failures += 1
		push_error(message)

extends PanelContainer
## Context menus share placement and dismissal, including clicks outside the panel.


func _ready() -> void:
	$Rows/Cancel.pressed.connect(hide)


func present(point: Vector2) -> void:
	show()
	reset_size()
	var bounds := get_viewport().get_visible_rect().grow(-3)
	var top_left := point - Vector2(size.x * 0.5, 0)
	position = top_left.round().clamp(bounds.position, bounds.end - size)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_MOUSE_EXIT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		hide()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseMotion:
		if not get_global_rect().grow(10).has_point(event.position):
			hide()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index != MOUSE_BUTTON_LEFT or event.alt_pressed:
			hide()  # Let the camera handle a new drag or scroll.
		elif not get_global_rect().has_point(event.position):
			hide()
			get_viewport().set_input_as_handled()
	elif event is InputEventPanGesture:
		hide()
	elif event is InputEventKey and event.pressed:
		if event.is_action_pressed(&"ui_cancel"):
			hide()
			get_viewport().set_input_as_handled()
		elif event.physical_keycode in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_Q, KEY_E]:
			hide()

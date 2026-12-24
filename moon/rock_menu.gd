extends PanelContainer
## Keep the picked rock and ground point fixed while the player keeps walking.

signal walk_requested(point: Vector2, goal: Vector2)
signal mine_requested(point: Vector2, rock: Boulder)
signal examine_requested(point: Vector2, description: String)

const Boulder := preload("res://moon/boulder.gd")

var _click: Vector2
var _goal: Vector2
var _rock: Boulder


func _ready() -> void:
	$Rows/Walk.pressed.connect(_walk)
	$Rows/Mine.pressed.connect(_mine)
	$Rows/Examine.pressed.connect(_examine)
	$Rows/Cancel.pressed.connect(hide)


func open_at(point: Vector2, goal: Vector2, rock: Boulder) -> void:
	_click = point
	_goal = goal
	if _rock != rock:
		if _rock:
			_rock.availability_changed.disconnect(_refresh_mine)
		_rock = rock
		_rock.availability_changed.connect(_refresh_mine)
	$Rows/Mine.visible = rock.has_vein()
	_refresh_mine()
	$Rows/Examine.visible = not rock.description.is_empty()
	show()
	reset_size()
	var bounds := get_viewport().get_visible_rect().grow(-3)
	var top_left := point - Vector2(size.x * 0.5, 0)
	position = top_left.round().clamp(bounds.position, bounds.end - size)


func _refresh_mine() -> void:
	# Keep the rows in place if the last strike lands with this menu open.
	$Rows/Mine.disabled = not _rock.has_ore()


func _walk() -> void:
	hide()
	walk_requested.emit(_click, _goal)


func _mine() -> void:
	hide()
	mine_requested.emit(_click, _rock)


func _examine() -> void:
	hide()
	var text := "The vein is empty." if _rock.is_depleted() else _rock.description
	examine_requested.emit(_click, text)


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

extends Node3D
## Orbit the colonist. The child camera retains the original framing.

signal right_clicked(point: Vector2)

const TURN_SPEED := 105.0  # Degrees per second.
const ORBIT_BUTTONS := MOUSE_BUTTON_MASK_MIDDLE | MOUSE_BUTTON_MASK_RIGHT
const DRAG_THRESHOLD := 5.0  # Allow a little movement during a trackpad click.
const DRAG_SPEED := 0.25  # Degrees per pixel.
const MIN_TILT := 20.0
const MAX_TILT := 72.0
const MIN_DISTANCE := 7.5
const MAX_DISTANCE := 35.0  # Leave room to frame the refinery's exhaust stacks.

var _right_press := Vector2.INF
var _pending_drag := Vector2.ZERO

@onready var camera: Camera3D = $InspectionCamera
@onready var _arm := camera.position.normalized()
@onready var _zoom_target := camera.position.length()


func _process(delta: float) -> void:
	var left := Input.is_physical_key_pressed(KEY_Q)
	var right := Input.is_physical_key_pressed(KEY_E)
	var turn := int(left) - int(right)
	if turn != 0:
		rotation.y = wrapf(rotation.y + deg_to_rad(turn * TURN_SPEED * delta), -PI, PI)

	# Ease zoom independently of frame rate. Turning always stops on release.
	var distance := camera.position.length()
	if not is_equal_approx(distance, _zoom_target):
		camera.position = _arm * lerpf(distance, _zoom_target, 1.0 - exp(-15.0 * delta))


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_MOUSE_EXIT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_right_press = Vector2.INF


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var orbit_drag := bool(event.button_mask & ORBIT_BUTTONS)
		var option_drag: bool = event.alt_pressed and bool(event.button_mask & MOUSE_BUTTON_MASK_LEFT)
		if not (orbit_drag or option_drag):
			return
		var motion: Vector2 = event.relative
		if _right_press.is_finite():
			_pending_drag += motion
			if _pending_drag.length() < DRAG_THRESHOLD:
				return
			# Apply the whole drag and never treat its release as a click.
			motion = _pending_drag
			_right_press = Vector2.INF
		rotation.y = wrapf(rotation.y - deg_to_rad(motion.x * DRAG_SPEED), -PI, PI)
		var tilt := -camera.rotation_degrees.x - rotation_degrees.x
		tilt = clampf(tilt + motion.y * DRAG_SPEED, MIN_TILT, MAX_TILT)
		rotation_degrees.x = -tilt - camera.rotation_degrees.x
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		if event.pressed:
			_right_press = event.position
			_pending_drag = Vector2.ZERO
			if event.button_mask & (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_MIDDLE):
				_right_press = Vector2.INF
		else:
			if _right_press.distance_to(event.position) < DRAG_THRESHOLD:
				right_clicked.emit(_right_press)
			_right_press = Vector2.INF
	elif event is InputEventMouseButton and event.pressed:
		_right_press = Vector2.INF
		# Some wheels supply just the button direction with no precise delta.
		var step := absf(event.factor) if event.factor != 0.0 else 1.0
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom(-step)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom(step)
		else:
			return
	elif event is InputEventPanGesture:
		_right_press = Vector2.INF
		# macOS reports precise two-finger scrolling in fractional steps.
		_zoom(event.delta.y * 0.4)
	else:
		return
	get_viewport().set_input_as_handled()


func _zoom(scroll_steps: float) -> void:
	_zoom_target = clampf(_zoom_target * pow(1.11, -scroll_steps), MIN_DISTANCE, MAX_DISTANCE)

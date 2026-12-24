extends Control
## Two drawers, with one small readout for the latest pickup when folded.

signal ore_options_requested(point: Vector2)
signal ore_count_changed(amount: int)

const Cargo := preload("res://pack/cargo.gd")
const CASE := preload("res://pack/case.svg")
const SLOT := preload("res://pack/slot.svg")
const ICON := preload("res://pack/space_pack.svg")
const ORE := preload("res://pack/lunar_ore.svg")
const FONT := preload("res://fonts/Jersey10-Regular.ttf")
const GOLD := Color("ffd377")
const CYAN := Color("95d6eb")
const INK := Color("080f19")
const COLUMNS := 5

var cargo := Cargo.new()
var _bay := 0
var _latest := -1
var _flash := 0.0
var _pulse: Tween
var _source := -1
var _destination := -1
var _press: Vector2
var _hover := -1

@onready var _ghost: Control = $DragPreview
@onready var _case: Control = $Case
@onready var _quick: Button = $Quick
@onready var _tabs: Array[Button] = [$Case/BayA, $Case/BayB]


func _ready() -> void:
	cargo.added.connect(_on_pickup)
	_case.gui_input.connect(_on_case_input)
	_case.mouse_exited.connect(_set_hover.bind(-1))
	_ghost.draw.connect(_draw_preview)
	$Case/Title.pressed.connect(_toggle)
	_quick.pressed.connect(_toggle)
	_quick.mouse_entered.connect(queue_redraw)
	_quick.mouse_exited.connect(queue_redraw)
	for i in _tabs.size():
		_tabs[i].pressed.connect(_select.bind(i))


func _toggle() -> void:
	_case.visible = not _case.visible
	_quick.visible = not _case.visible
	queue_redraw()


func _select(bay: int) -> void:
	_bay = bay
	_set_hover(-1)
	for i in _tabs.size():
		_tabs[i].set_pressed_no_signal(i == bay)
	queue_redraw()


func can_store_ore() -> bool:
	return cargo.can_add(Cargo.LUNAR_ORE)


func ore_count() -> int:
	return cargo.count(Cargo.LUNAR_ORE)


func store_ore(amount := 1) -> bool:
	return cargo.add(Cargo.LUNAR_ORE, _bay, amount)


func remove_ore(amount: int) -> bool:
	if not cargo.remove(Cargo.LUNAR_ORE, amount):
		return false
	_latest = cargo.slot_of(Cargo.LUNAR_ORE)
	_refresh_count()
	_set_hover(-1)
	queue_redraw()
	return true


func _refresh_count() -> void:
	var width := 54 if _latest < 0 else 112 + _quantity(_latest).length() * 12
	_quick.offset_left = size.x - width
	ore_count_changed.emit(ore_count())


func _on_pickup(slot: int) -> void:
	_latest = slot
	_refresh_count()
	_ghost.queue_redraw()
	if _pulse:
		_pulse.kill()
	_pulse = create_tween()
	_pulse.tween_method(_set_flash, 1.0, 0.0, 0.45)
	queue_redraw()


func _set_flash(value: float) -> void:
	_flash = value
	queue_redraw()


func _quantity(slot: int) -> String:
	var n := cargo.count(cargo.item_at(slot))
	if n >= 1000000:
		return "%dM" % (n / 1000000)
	if n >= 10000:
		return "%dK" % (n / 1000)
	return str(n)


func _slot_rect(slot: int) -> Rect2:
	var i := slot % Cargo.BAY_SIZE
	var row := i / COLUMNS
	var pos := Vector2(14 + (i % COLUMNS) * 49, 108 + row * 49 + (row / 2) * 14)
	return Rect2(pos, SLOT.get_size())


func _slot_at(point: Vector2) -> int:
	for i in Cargo.BAY_SIZE:
		if _slot_rect(i).has_point(point):
			return _bay * Cargo.BAY_SIZE + i
	return -1


func _set_hover(slot: int) -> void:
	if slot == _hover:
		return
	_hover = slot
	_case.mouse_default_cursor_shape = CURSOR_DRAG if slot >= 0 else CURSOR_ARROW
	queue_redraw()


func _on_case_input(event: InputEvent) -> void:
	# Case captures the press, including motion and release over the tabs.
	if event is InputEventMouseMotion:
		if _source >= 0:
			if _ghost.visible or _press.distance_to(event.position) >= 5.0:
				_drag_to(event.position)
		else:
			var slot := _slot_at(event.position)
			_set_hover(slot if slot >= 0 and not cargo.item_at(slot).is_empty() else -1)
	elif event is InputEventMouseButton:
		if event.pressed:
			_press_slot(event)
		elif event.button_index == MOUSE_BUTTON_LEFT and _source >= 0:
			if _ghost.visible:
				_drag_to(event.position)
			_end_drag(_ghost.visible)


func _press_slot(event: InputEventMouseButton) -> void:
	if event.button_index == MOUSE_BUTTON_RIGHT and _source >= 0:
		_end_drag()
		return
	var slot := _slot_at(event.position)
	if slot < 0 or cargo.item_at(slot).is_empty() or event.alt_pressed:
		return
	var left := event.button_index == MOUSE_BUTTON_LEFT
	if event.button_index == MOUSE_BUTTON_RIGHT or (left and event.ctrl_pressed):
		ore_options_requested.emit(global_position + event.position)
	elif left:
		_source = slot
		_press = event.position


func _drag_to(point: Vector2) -> void:
	_ghost.show()
	_ghost.position = (point + Vector2(10, -48)).round().clamp(
			-global_position, get_viewport_rect().size - global_position - _ghost.size)
	_destination = _slot_at(point)
	for i in _tabs.size():
		if _tabs[i].get_rect().has_point(point):
			if _bay != i:
				_select(i)
			# Release on the other tab to take its first free slot, or drag on into the grid.
			_destination = cargo.first_empty(i) if i != _source / Cargo.BAY_SIZE else _source
			break
	queue_redraw()


func _end_drag(commit := false) -> void:
	if commit and cargo.move_stack(_source, _destination):
		if _latest == _source:
			_latest = _destination
		elif _latest == _destination:
			_latest = _source
	else:
		_select(_source / Cargo.BAY_SIZE)
	_source = -1
	_destination = -1
	_ghost.hide()
	_set_hover(-1)
	queue_redraw()


func _unhandled_key_input(event: InputEvent) -> void:
	if _source >= 0 and event.is_action_pressed(&"ui_cancel"):
		_end_drag()
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT and _source >= 0:
		_end_drag()


func _draw() -> void:
	if _quick.visible:
		_draw_quick()
		return
	draw_texture(CASE, Vector2.ZERO)
	var label := "Bay empty"
	for i in Cargo.BAY_SIZE:
		var slot := _bay * Cargo.BAY_SIZE + i
		var rect := _slot_rect(slot)
		draw_texture(SLOT, rect.position)
		if slot == _destination:
			draw_rect(rect.grow(-1), Color(CYAN, 0.16))
			draw_rect(rect.grow(-1), CYAN, false, 2)
		elif slot == _hover and not _ghost.visible:
			draw_rect(rect.grow(-1), Color(CYAN, 0.55), false, 2)
		var item := cargo.item_at(slot)
		if item.is_empty():
			continue
		label = item
		_draw_stack(self, slot, rect.position)
		if slot == _source and _ghost.visible:
			draw_rect(rect, Color(INK, 0.65))

	# The player can watch another bay without losing track of an incoming stack.
	if _ghost.visible:
		label = "Move stack" if _destination >= 0 else "Esc to cancel"
	elif _latest >= 0 and _latest / Cargo.BAY_SIZE != _bay and _flash > 0.0:
		label = "+1 in " + _tabs[_latest / Cargo.BAY_SIZE].text
	draw_string(FONT, Vector2(20, 345), label, HORIZONTAL_ALIGNMENT_LEFT, 131, 22, CYAN)
	var used := "%d / %d slots" % [cargo.used_slots(), Cargo.CAPACITY]
	draw_string(FONT, Vector2(143, 345), used, HORIZONTAL_ALIGNMENT_RIGHT, 107, 22, Color("b0c3d5"))


func _draw_preview() -> void:
	if _source < 0:
		return
	_ghost.draw_texture(SLOT, Vector2.ZERO)
	_ghost.draw_rect(Rect2(Vector2.ONE, _ghost.size - Vector2(2, 2)), GOLD, false, 2)
	_draw_stack(_ghost, _source, Vector2.ZERO)


func _draw_stack(canvas: Control, slot: int, pos: Vector2) -> void:
	if cargo.item_at(slot) == Cargo.LUNAR_ORE:
		var flash := _flash if slot == _latest else 0.0
		canvas.draw_texture(ORE, pos + Vector2(3, 2), Color.WHITE * (1.0 + flash * 0.7))
	var amount := _quantity(slot)
	var pixels := 22 if amount.length() <= 3 else 18
	var baseline := pos + Vector2(1, 43)
	canvas.draw_string_outline(FONT, baseline, amount, HORIZONTAL_ALIGNMENT_RIGHT, 42, pixels, 4, INK)
	canvas.draw_string(FONT, baseline, amount, HORIZONTAL_ALIGNMENT_RIGHT, 42, pixels, GOLD)


func _draw_quick() -> void:
	var rect := _quick.get_rect()
	draw_rect(rect, INK)
	draw_rect(rect.grow(-2), CYAN if _quick.is_hovered() else Color("72869a"))
	draw_rect(rect.grow(-3), Color("192737"))
	draw_texture(ICON, rect.end - Vector2(43, 42))
	if _latest >= 0:
		draw_texture(ORE, rect.position + Vector2(7, 8), Color.WHITE * (1.0 + _flash * 0.7))
		draw_rect(Rect2(rect.end - Vector2(54, 42), Vector2(2, 32)), Color("526579"))
		draw_string(FONT, rect.position + Vector2(45, 34), _quantity(_latest),
				HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 103, 26, GOLD)

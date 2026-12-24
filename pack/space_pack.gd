extends Control
## Two drawers, with one small readout for the latest pickup when folded.

signal ore_options_requested(point: Vector2, slot: int)
signal trade_slot_requested(point: Vector2, slot: int, options: bool)
signal trade_hovered(slot: int)
signal equip_requested(slot: int)
signal ore_drop_requested(slot: int)
signal ore_count_changed
signal transfer_requested(source: int, destination: int, one: bool)
signal view_changed(bay: int, folded: bool)

const Cargo := preload("res://pack/cargo.gd")
const CASE := preload("res://pack/case.svg")
const SLOT := preload("res://pack/slot.svg")
const ICON := preload("res://pack/space_pack.svg")
const CREDIT := preload("res://moon/shop/credit.svg")
const ICONS := {
	Cargo.LUNAR_ORE: preload("res://pack/lunar_ore.svg"),
	Cargo.METEORIC_IRON: preload("res://pack/meteoric_iron.svg"),
	Cargo.LUNAR_BAR: preload("res://pack/lunar_bar.svg"),
	Cargo.IRON_BAR: preload("res://pack/meteoric_iron_bar.svg"),
	Cargo.LUNAR_PICK: preload("res://moon/mining_pick.svg"),
	Cargo.IMPACT_PICK: preload("res://pack/impact_pickaxe.svg"),
}
const FONT := preload("res://fonts/Jersey10-Regular.ttf")
const GOLD := Color("ffd377")
const CYAN := Color("95d6eb")
const INK := Color("080f19")
const COLUMNS := 5

var cargo := Cargo.new()
var equipped := &""
var credits := 0
var _seconds := 1.5
var _bay := 0
var _latest := -1
var _flash := 0.0
var _pulse: Tween
var _source := -1
var _destination := -1
var _last_placed := -1
var _outside := false
var _press: Vector2
var _hover := -1
var _trading := false
var _was_folded := false

@onready var _ghost: Control = $DragPreview
@onready var _case: Control = $Case
@onready var _quick: Button = $Quick
@onready var _tabs: Array[Button] = [$Case/BayA, $Case/BayB]


func _ready() -> void:
	$Case/Equipment.draw.connect(_draw_equipment)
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


func apply_server_pack(state: Dictionary, pickup := false) -> bool:
	var held := cargo.item_at(_source)
	if not cargo.restore_slots(state.slots, int(state.primary), state.get("items", [])):
		return false
	# A bar may replace a stack a player is still holding.
	if _source >= 0 and cargo.item_at(_source) != held:
		_end_drag()
	if _trading and _hover >= 0 and cargo.count_at(_hover) == 0:
		_set_hover(-1)
	_latest = int(state.primary)
	if state.has("bay"):
		_select(int(state.bay))
		if _quick.visible != state.folded:
			_toggle()
	if pickup:
		_on_pickup(_latest)
	else:
		_refresh_count()
		_ghost.queue_redraw()
		queue_redraw()
	return true


func set_credits(balance: int) -> void:
	credits = balance
	$Case/Equipment.offset_top = -84
	$Case/Equipment.queue_redraw()


func show_equipment(item: StringName, seconds: float) -> void:
	equipped = item
	_seconds = seconds
	$Case/Equipment.show()
	$Case/Equipment.queue_redraw()


func reveal_pickaxe() -> void:
	if _quick.visible:
		_toggle()
	_select(_latest / Cargo.BAY_SIZE)


func set_trading(active: bool) -> void:
	if active == _trading:
		return
	if _source >= 0:
		_end_drag()
	_set_hover(-1)
	_trading = active
	if active:
		_was_folded = _quick.visible
	_quick.visible = not active and _was_folded
	_case.visible = not _quick.visible
	$Case/Title/Fold.visible = not active
	$Case/Title.mouse_default_cursor_shape = CURSOR_ARROW if active else CURSOR_POINTING_HAND
	queue_redraw()


func _toggle() -> void:
	if _trading:
		return
	_case.visible = not _case.visible
	_quick.visible = not _case.visible
	view_changed.emit(_bay, _quick.visible)
	queue_redraw()


func _select(bay: int) -> void:
	if _bay != bay:
		_bay = bay
		view_changed.emit(_bay, _was_folded if _trading else _quick.visible)
	_set_hover(-1)
	for i in _tabs.size():
		_tabs[i].set_pressed_no_signal(i == bay)
	queue_redraw()


func can_store_ore(item := Cargo.LUNAR_ORE) -> bool:
	return cargo.can_add(item)


func ore_count(item := Cargo.LUNAR_ORE) -> int:
	return cargo.count(item)


func store_ore(amount := 1, item := Cargo.LUNAR_ORE) -> bool:
	return cargo.add(item, _bay, amount, _latest)


func remove_ore(slot: int, amount: int) -> bool:
	var item := cargo.item_at(slot)
	if not ICONS.has(item) or not cargo.remove_at(slot, amount):
		return false
	if cargo.count_at(_latest) == 0:
		_latest = cargo.slot_of(item)
		if _latest < 0:
			for kind in ICONS:
				_latest = cargo.slot_of(kind)
				if _latest >= 0:
					break
	_refresh_count()
	_set_hover(-1)
	queue_redraw()
	return true


func _refresh_count() -> void:
	var width := 54 if _latest < 0 else 112 + quantity(ore_count(cargo.item_at(_latest))).length() * 12
	_quick.offset_left = size.x - width
	ore_count_changed.emit()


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


static func quantity(n: int) -> String:
	if n >= 1000000:
		return "%dM" % (n / 1000000)
	if n >= 10000:
		return "%dK" % (n / 1000)
	return str(n)


func _slot_rect(slot: int) -> Rect2:
	var i := slot % Cargo.BAY_SIZE
	var row := i / COLUMNS
	var pos := Vector2(14 + (i % COLUMNS) * 49, 108 + row * 49)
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
	if _trading:
		_case.mouse_default_cursor_shape = CURSOR_POINTING_HAND if slot >= 0 else CURSOR_ARROW
		trade_hovered.emit(slot)
	elif cargo.item_at(slot) in Cargo.PICKS:
		_case.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	else:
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
			_release_stack(event.position)


func _press_slot(event: InputEventMouseButton) -> void:
	if event.button_index == MOUSE_BUTTON_RIGHT and (_source >= 0 or event.button_mask & MOUSE_BUTTON_MASK_LEFT):
		if _source >= 0 and _ghost.visible:
			_place_one(event.position)
		return
	var slot := _slot_at(event.position)
	if slot < 0 or cargo.item_at(slot).is_empty() or event.alt_pressed:
		return
	var left := event.button_index == MOUSE_BUTTON_LEFT
	if _trading:
		if left or event.button_index == MOUSE_BUTTON_RIGHT:
			trade_slot_requested.emit(global_position + event.position, slot, not left or event.ctrl_pressed)
		return
	if event.button_index == MOUSE_BUTTON_RIGHT or (left and event.ctrl_pressed):
		ore_options_requested.emit(global_position + event.position, slot)
	elif left:
		_source = slot
		_press = event.position


func _drag_to(point: Vector2) -> void:
	_set_hover(-1)
	_ghost.show()
	_ghost.position = (point - _ghost.size * 0.5).round()
	_outside = not _case.get_rect().has_point(point)
	_destination = _slot_at(point)
	for i in _tabs.size():
		if _tabs[i].get_rect().has_point(point):
			if _bay != i:
				_select(i)
			# Release on the other tab to take its first free slot, or drag on into the grid.
			_destination = cargo.first_empty(i) if i != _source / Cargo.BAY_SIZE else _source
			break
	queue_redraw()


func _place_one(point: Vector2) -> void:
	_drag_to(point)
	var slot := _slot_at(point)
	if not cargo.place_one(_source, slot):
		return
	transfer_requested.emit(_source, slot, true)
	_last_placed = slot
	_ghost.queue_redraw()
	if cargo.count_at(_source) == 0:
		if _latest == _source:
			_latest = slot
		_end_drag(true)


func _release_stack(point: Vector2) -> void:
	if not _ghost.visible:
		var source := _source
		_end_drag()
		if _slot_at(point) == source and cargo.item_at(source) in Cargo.PICKS:
			equip_requested.emit(source)
		return
	_drag_to(point)
	if _outside and get_viewport_rect().has_point(global_position + point):
		if cargo.item_at(_source) != Cargo.LUNAR_PICK:
			ore_drop_requested.emit(_source)
		_end_drag()
		return
	# Releasing where we just placed a single piece must not undo the split.
	if _destination >= 0 and _destination == _last_placed:
		_end_drag(true)
		return
	if not cargo.move_stack(_source, _destination):
		_end_drag()
		return
	transfer_requested.emit(_source, _destination, false)
	if _latest == _source:
		_latest = _destination
	elif _latest == _destination and cargo.count_at(_source) > 0:
		_latest = _source
	_end_drag(true)


func _end_drag(keep_bay := false) -> void:
	if not keep_bay:
		_select(_source / Cargo.BAY_SIZE)
	_source = -1
	_destination = -1
	_last_placed = -1
	_outside = false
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


func _draw_equipment() -> void:
	var strip: Control = $Case/Equipment
	strip.draw_rect(Rect2(Vector2.ZERO, strip.size), INK)
	if strip.size.y > 52:
		strip.draw_rect(Rect2(2, 53, 266, 26), Color("142331"))
		strip.draw_texture_rect(CREDIT, Rect2(15, 55, 22, 22), false)
		strip.draw_string(FONT, Vector2(53, 73), "Credits", HORIZONTAL_ALIGNMENT_LEFT, 110, 21, CYAN)
		strip.draw_string(FONT, Vector2(140, 73), str(credits), HORIZONTAL_ALIGNMENT_RIGHT, 116, 22, GOLD)
	strip.draw_rect(Rect2(2, 2, 266, 48), Color("607b91"))
	strip.draw_rect(Rect2(3, 3, 264, 46), Color("192837"))
	strip.draw_texture(ICONS[equipped], (Vector2(56, 52) - ICONS[equipped].get_size()) / 2)
	strip.draw_string(FONT, Vector2(53, 20), "EQUIPPED", HORIZONTAL_ALIGNMENT_LEFT, 105, 17, CYAN)
	strip.draw_string(FONT, Vector2(142, 20), "%s s / swing" % String.num(_seconds, 2),
			HORIZONTAL_ALIGNMENT_RIGHT, 115, 18, GOLD)
	strip.draw_string(FONT, Vector2(53, 41), equipped, HORIZONTAL_ALIGNMENT_LEFT, 204, 23, Color("fff3da"))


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
		if label == "Bay empty" or slot == _hover or (_hover < 0 and slot == _latest):
			label = item
			if item in Cargo.PICKS:
				label = "Impact Alloy" if item == Cargo.IMPACT_PICK else "Lunar pickaxe"
				if slot == _hover and item != equipped and not _trading:
					label = "Click to equip"
		if slot == _source and _ghost.visible:
			draw_rect(rect.grow(-1), Color(GOLD, 0.55), false, 2)
		else:
			_draw_stack(slot, rect.position)

	# The player can watch another bay without losing track of an incoming stack.
	if _ghost.visible:
		var item := cargo.item_at(_source)
		if _outside:
			match item:
				Cargo.LUNAR_PICK: label = "Keep starter"
				Cargo.IMPACT_PICK: label = "Drop pickaxe"
				_: label = "Drop stack"
		elif item in Cargo.PICKS and (_destination < 0 or cargo.item_at(_destination) == item):
			label = "Keep pickaxe"
		elif _destination < 0 or _destination == _source:
			label = "Return stack"
		elif _destination == _last_placed:
			label = "Keep split"
		elif cargo.item_at(_destination) == item:
			label = "Merge stacks"
		elif cargo.count_at(_destination) > 0:
			label = "Swap stacks"
		else:
			label = "Move pickaxe" if item in Cargo.PICKS else "Move stack"
	elif _trading and _hover >= 0 and cargo.item_at(_hover) == Cargo.LUNAR_PICK:
		label = "Keep starter"
	elif not _trading and _latest >= 0 and _latest / Cargo.BAY_SIZE != _bay and _flash > 0.0:
		label = "+1 in " + _tabs[_latest / Cargo.BAY_SIZE].text
	var pixels := 19 if FONT.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x > 131 else 22
	draw_string(FONT, Vector2(20, 331), label, HORIZONTAL_ALIGNMENT_LEFT, 131, pixels, GOLD if _outside else CYAN)
	var used := "%d / %d slots" % [cargo.used_slots(), Cargo.CAPACITY]
	draw_string(FONT, Vector2(143, 331), used, HORIZONTAL_ALIGNMENT_RIGHT, 107, 22, Color("b0c3d5"))


func _draw_preview() -> void:
	if _source < 0 or not ICONS.has(cargo.item_at(_source)):
		return
	# Only the ore travels with the pointer. Leave the target's count visible.
	var texture: Texture2D = ICONS[cargo.item_at(_source)]
	var center := (_ghost.size - texture.get_size()) * 0.5
	_ghost.draw_texture(texture, center, Color(1, 1, 1, 0.86))
	_draw_amount(_ghost, _source, Vector2(0, 12), HORIZONTAL_ALIGNMENT_LEFT)


func _draw_stack(slot: int, pos: Vector2) -> void:
	if ICONS.has(cargo.item_at(slot)):
		var flash := _flash if slot == _latest else 0.0
		var icon: Texture2D = ICONS[cargo.item_at(slot)]
		draw_texture(icon, pos + Vector2(21, 20) - icon.get_size() / 2, Color.WHITE * (1.0 + flash * 0.7))
	_draw_amount(self, slot, pos + Vector2(1, 43), HORIZONTAL_ALIGNMENT_RIGHT)


func _draw_amount(canvas: Control, slot: int, baseline: Vector2, align: HorizontalAlignment) -> void:
	if cargo.item_at(slot) in Cargo.PICKS:
		return
	var amount := quantity(cargo.count_at(slot))
	var pixels := 22 if amount.length() <= 3 else 18
	canvas.draw_string_outline(FONT, baseline, amount, align, 42, pixels, 4, INK)
	canvas.draw_string(FONT, baseline, amount, align, 42, pixels, GOLD)


func _draw_quick() -> void:
	var rect := _quick.get_rect()
	draw_rect(rect, INK)
	draw_rect(rect.grow(-2), CYAN if _quick.is_hovered() else Color("72869a"))
	draw_rect(rect.grow(-3), Color("192737"))
	draw_texture(ICON, rect.end - Vector2(43, 42))
	var item := cargo.item_at(_latest)
	if ICONS.has(item):
		draw_texture(ICONS[item], rect.position + Vector2(7, 8), Color.WHITE * (1.0 + _flash * 0.7))
		draw_rect(Rect2(rect.end - Vector2(54, 42), Vector2(2, 32)), Color("526579"))
		draw_string(FONT, rect.position + Vector2(45, 34), quantity(ore_count(item)),
				HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 103, 26, GOLD)

extends Control
## Two drawers, with one small readout for the latest pickup when folded.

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

@onready var _case: Control = $Case
@onready var _quick: Button = $Quick
@onready var _tabs: Array[Button] = [$Case/BayA, $Case/BayB]


func _ready() -> void:
	cargo.added.connect(_on_pickup)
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
	for i in _tabs.size():
		_tabs[i].set_pressed_no_signal(i == bay)
	queue_redraw()


func can_store_ore() -> bool:
	return cargo.can_add(Cargo.LUNAR_ORE)


func store_ore() -> void:
	cargo.add(Cargo.LUNAR_ORE, _bay)


func _on_pickup(slot: int) -> void:
	_latest = slot
	var digits := _quantity(slot).length()
	_quick.offset_left = size.x - 112 - digits * 12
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


func _draw() -> void:
	if _quick.visible:
		_draw_quick()
		return
	draw_texture(CASE, Vector2.ZERO)
	var label := "Bay empty"
	for i in Cargo.BAY_SIZE:
		var slot := _bay * Cargo.BAY_SIZE + i
		var row := i / COLUMNS
		var pos := Vector2(14 + (i % COLUMNS) * 49, 108 + row * 49 + (row / 2) * 14)
		draw_texture(SLOT, pos)
		var item := cargo.item_at(slot)
		if item.is_empty():
			continue
		label = item
		_draw_item(item, pos + Vector2(3, 2), _flash if slot == _latest else 0.0)
		var amount := _quantity(slot)
		var pixels := 22 if amount.length() <= 3 else 18
		var baseline := pos + Vector2(1, 43)
		draw_string_outline(FONT, baseline, amount, HORIZONTAL_ALIGNMENT_RIGHT, 42, pixels, 4, INK)
		draw_string(FONT, baseline, amount, HORIZONTAL_ALIGNMENT_RIGHT, 42, pixels, GOLD)

	# The player can watch another bay without losing track of an incoming stack.
	if _latest >= 0 and _latest / Cargo.BAY_SIZE != _bay and _flash > 0.0:
		label = "+1 in " + _tabs[_latest / Cargo.BAY_SIZE].text
	draw_string(FONT, Vector2(20, 345), label, HORIZONTAL_ALIGNMENT_LEFT, 131, 22, CYAN)
	var used := "%d / %d slots" % [cargo.used_slots(), Cargo.CAPACITY]
	draw_string(FONT, Vector2(143, 345), used, HORIZONTAL_ALIGNMENT_RIGHT, 107, 22, Color("b0c3d5"))


func _draw_item(item: StringName, pos: Vector2, flash: float) -> void:
	if item == Cargo.LUNAR_ORE:
		draw_texture(ORE, pos, Color.WHITE * (1.0 + flash * 0.7))


func _draw_quick() -> void:
	var rect := _quick.get_rect()
	draw_rect(rect, INK)
	draw_rect(rect.grow(-2), CYAN if _quick.is_hovered() else Color("72869a"))
	draw_rect(rect.grow(-3), Color("192737"))
	draw_texture(ICON, rect.end - Vector2(43, 42))
	if _latest >= 0:
		_draw_item(cargo.item_at(_latest), rect.position + Vector2(7, 8), _flash)
		draw_rect(Rect2(rect.end - Vector2(54, 42), Vector2(2, 32)), Color("526579"))
		draw_string(FONT, rect.position + Vector2(45, 34), _quantity(_latest),
				HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 103, 26, GOLD)

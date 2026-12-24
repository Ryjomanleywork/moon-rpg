extends Control
## The server supplies the recipes and confirms each completed bar. The gauge
## only previews the current cycle and never creates items locally.

signal chosen(product: String)
signal dismissed
signal stopped

const Pack := preload("res://pack/space_pack.gd")
const Cargo := preload("res://pack/cargo.gd")
const FURNACE := preload("res://moon/refinery/furnace.svg")
const FONT := Pack.FONT
const INK := Pack.INK
const GOLD := Pack.GOLD
const TEXT := Color("fff3da")
const MUTED := Color("b0c3d5")
const PANEL := Color("192837")
const EDGE := Color("51657b")

var _buttons: Dictionary[String, Button] = {}
var _recipes: Dictionary
var _cargo: Cargo
var _level := 1
var _duration := 0.0
var _elapsed := 0.0
var _made := 0
var _close: Button
var _stop: Button
var product := ""


func _ready() -> void:
	_close = _button("Close", Rect2(318, 13, 32, 32))
	_close.pressed.connect(dismissed.emit)
	_stop = _button("Stop", Rect2(274, 20, 70, 38))
	_stop.pressed.connect(stopped.emit)
	set_process(false)
	hide()


func configure(recipes: Dictionary, seconds: float, cargo: Cargo) -> void:
	_recipes = recipes
	_duration = seconds
	_cargo = cargo
	for key: String in _recipes:
		var b := _button(key, Rect2(14, 52 + _buttons.size() * 63, 334, 59))
		b.pressed.connect(chosen.emit.bind(key))
		_buttons[key] = b


func _button(title: String, rect: Rect2) -> Button:
	var b := Button.new()
	b.name = title
	b.position = rect.position
	b.size = rect.size
	b.focus_mode = FOCUS_NONE
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	for state in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	b.mouse_entered.connect(queue_redraw)
	b.mouse_exited.connect(queue_redraw)
	add_child(b)
	return b


func show_recipes(level: int) -> void:
	product = ""
	set_process(false)
	offset_top = offset_bottom - (62 + 63 * _buttons.size())
	_close.show()
	_stop.hide()
	for b in _buttons.values():
		b.show()
	show()
	refresh(level)


func refresh(level: int) -> void:
	_level = level
	for key in _buttons:
		var recipe: Dictionary = _recipes[key]
		_buttons[key].disabled = level < recipe.level or _amount(recipe) < recipe.cost
	queue_redraw()


func _amount(recipe: Dictionary) -> int:
	return _cargo.count(Cargo.ITEMS[recipe.ore])


func begin(key: String) -> void:
	product = key
	_elapsed = 0
	_made = 0
	offset_top = offset_bottom - 92
	_close.hide()
	_stop.show()
	for b in _buttons.values():
		b.hide()
	set_process(true)
	queue_redraw()


func completed() -> void:
	_made += 1
	_elapsed = 0
	queue_redraw()


func close() -> void:
	product = ""
	set_process(false)
	hide()


func _process(delta: float) -> void:
	_elapsed = minf(_elapsed + delta, _duration)
	queue_redraw()


func _rim(inset: float, color: Color) -> void:
	var end := size - Vector2.ONE * inset
	var cut := 12 - inset * 0.5
	draw_colored_polygon(PackedVector2Array([
		Vector2(inset + cut, inset), Vector2(end.x - cut, inset),
		Vector2(end.x, inset + cut), Vector2(end.x, end.y - cut),
		Vector2(end.x - cut, end.y), Vector2(inset + cut, end.y),
		Vector2(inset, end.y - cut), Vector2(inset, inset + cut)
	]), color)


func _draw() -> void:
	_rim(0, INK)
	_rim(3, Color("8494a8"))
	_rim(5, Color("34455b"))
	_rim(8, INK)
	_rim(10, PANEL)
	if not product.is_empty():
		_draw_batch()
		return
	draw_texture(FURNACE, Vector2(17, 13))
	draw_string(FONT, Vector2(55, 38), "Refine bars", HORIZONTAL_ALIGNMENT_LEFT, 184, 29, TEXT)
	var speed := "%s s / bar" % String.num(_duration, 2)
	draw_string(FONT, Vector2(207, 36), speed, HORIZONTAL_ALIGNMENT_RIGHT, 98, 20, MUTED)
	var color := GOLD if _close.is_hovered() else MUTED
	draw_line(Vector2(328, 23), Vector2(340, 35), color, 3)
	draw_line(Vector2(328, 35), Vector2(340, 23), color, 3)
	for key in _buttons:
		_draw_recipe(key, _buttons[key])


func _draw_recipe(key: String, b: Button) -> void:
	var rect := b.get_rect()
	var p := rect.position
	var data: Dictionary = _recipes[key]
	var available := _amount(data)
	var locked: bool = _level < data.level
	var hover := b.is_hovered() and not b.disabled
	draw_rect(rect, GOLD if hover else INK)
	draw_rect(rect.grow(-2), Color("344c60") if hover else Color("25394b") if not b.disabled else Color("142231"))
	draw_texture(Pack.ICONS[Cargo.ITEMS[key]], p + Vector2(9, 11), Color.WHITE.darkened(0.32 if locked else 0.0))
	draw_string(FONT, p + Vector2(53, 25), Cargo.ITEMS[key], HORIZONTAL_ALIGNMENT_LEFT, 196, 24, MUTED if locked else TEXT)
	var cost := "%d %s" % [data.cost, Cargo.ITEMS[data.ore].to_lower()]
	draw_string(FONT, p + Vector2(53, 46), cost, HORIZONTAL_ALIGNMENT_LEFT, 180, 20, MUTED)
	var at := p + Vector2(214, 0)
	var xp := "+%d XP" % data.xp
	draw_string(FONT, at + Vector2(0, 25), xp, HORIZONTAL_ALIGNMENT_RIGHT, 108, 21, GOLD if not locked else MUTED)
	var status := "Needs Lv. %d" % data.level if locked else "%d held" % available
	var tint := Color("ffb181") if b.disabled else Pack.CYAN
	draw_string(FONT, at + Vector2(0, 46), status, HORIZONTAL_ALIGNMENT_RIGHT, 108, 20, tint)


func _draw_batch() -> void:
	var recipe: Dictionary = _recipes[product]
	var left := _amount(recipe) / int(recipe.cost)
	draw_texture(Pack.ICONS[Cargo.ITEMS[product]], Vector2(18, 20))
	draw_string(FONT, Vector2(63, 35), Cargo.ITEMS[product], HORIZONTAL_ALIGNMENT_LEFT, 196, 25, TEXT)
	var status := "Refining  %d / %d" % [_made + 1, _made + maxi(left, 1)]
	draw_string(FONT, Vector2(63, 55), status, HORIZONTAL_ALIGNMENT_LEFT, 196, 20, MUTED)
	draw_rect(_stop.get_rect(), GOLD if _stop.is_hovered() else EDGE)
	draw_rect(_stop.get_rect().grow(-2), Color("2c3d50"))
	draw_string(FONT, Vector2(274, 46), "Stop", HORIZONTAL_ALIGNMENT_CENTER, 70, 23, TEXT)
	draw_rect(Rect2(17, 64, 328, 13), INK)
	for i in 25:
		var x := 19 + i * 13
		draw_rect(Rect2(x, 66, 11, 9), Color("334458"))
		var width := clampf(_elapsed / _duration * 25 - i, 0, 1) * 11
		draw_rect(Rect2(x, 66, width, 9), Color("ed9042"))
		draw_rect(Rect2(x, 66, width, 2), GOLD)

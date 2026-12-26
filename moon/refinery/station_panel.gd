extends Control
## Common frame and mouse controls for workstations and the trading post.

signal dismissed

const Pack := preload("res://pack/space_pack.gd")
const Cargo := preload("res://pack/cargo.gd")
const FONT := Pack.FONT
const INK := Pack.INK
const GOLD := Pack.GOLD
const TEXT := Color("fff3da")
const MUTED := Color("b0c3d5")
const PANEL := Color("192837")
const EDGE := Color("51657b")

var _close: Button


func _ready() -> void:
	_close = _button("Close", Rect2(318, 13, 32, 32))
	_close.pressed.connect(dismissed.emit)
	hide()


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


func _rim(inset: float, color: Color) -> void:
	var end := size - Vector2.ONE * inset
	var cut := 12 - inset * 0.5
	draw_colored_polygon(PackedVector2Array([
		Vector2(inset + cut, inset), Vector2(end.x - cut, inset),
		Vector2(end.x, inset + cut), Vector2(end.x, end.y - cut),
		Vector2(end.x - cut, end.y), Vector2(inset + cut, end.y),
		Vector2(inset, end.y - cut), Vector2(inset, inset + cut)
	]), color)


func _draw_frame() -> void:
	_rim(0, INK)
	_rim(3, Color("8494a8"))
	_rim(5, Color("34455b"))
	_rim(8, INK)
	_rim(10, PANEL)
	if not _close.visible:
		return
	var color := GOLD if _close.is_hovered() else MUTED
	var center := _close.get_rect().get_center()
	draw_line(center - Vector2(6, 6), center + Vector2(6, 6), color, 3)
	draw_line(center - Vector2(6, -6), center + Vector2(6, -6), color, 3)


func _tab(b: Button, caption: String, active := false) -> void:
	var rect := b.get_rect()
	draw_rect(rect.grow(2), INK)
	draw_rect(rect, GOLD if b.is_hovered() else Color("e6a358") if active else EDGE)
	draw_rect(rect.grow(-2), Color("803f2b") if active else Color("304155"))
	draw_string(FONT, rect.position + Vector2(0, rect.size.y * 0.5 + 7), caption, HORIZONTAL_ALIGNMENT_CENTER,
			rect.size.x, 22, TEXT if active else GOLD)

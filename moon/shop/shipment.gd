extends "res://moon/refinery/station_panel.gd"
## One work order from HOOT. Only the server can accept or pay it.

signal requested(action: String)

const MINT := Color("89e6c6")
const TITLE := "Relay repairs"

var _pack: Pack
var _action: Button
var _back: Button
var _state := ""
var _cost := {}
var _reward := 0
var _pending := false

@onready var _tracker: Control = $"../../JobTracker"


func _ready() -> void:
	super()
	_close.position.x = size.x - 46
	_back = _button("Trade", Rect2(18, 15, 75, 30))
	_back.pressed.connect(hide)
	_action = _button("Action", Rect2(221, 259, 199, 39))
	_action.pressed.connect(_act)
	_tracker.draw.connect(_draw_tracker)
	visibility_changed.connect(refresh)


func configure(job: Dictionary, pack: Pack) -> void:
	_pack = pack
	_state = job.status
	_cost = job.cost
	_reward = int(job.reward)
	_pending = false
	refresh()


func _ready_to_deliver() -> bool:
	for key: String in _cost:
		if _pack.ore_count(Cargo.ITEMS[key]) < int(_cost[key]):
			return false
	return true


func refresh() -> void:
	if _state.is_empty():
		return
	_action.disabled = _pending or (_state == "active" and not _ready_to_deliver())
	_tracker.visible = _state == "active" and not is_visible_in_tree() and _pack.visible
	_tracker.queue_redraw()
	queue_redraw()


func _act() -> void:
	if _state == "delivered":
		hide()
		return
	if _action.disabled:
		return
	_pending = true
	refresh()
	requested.emit("accept" if _state == "offered" else "deliver")


func _draw_tracker() -> void:
	var ready := _ready_to_deliver()
	var color := MINT if ready else GOLD
	var box := Rect2(Vector2.ZERO, _tracker.size)
	_tracker.draw_rect(box, INK)
	_tracker.draw_rect(box.grow(-2), PANEL)
	_tracker.draw_rect(Rect2(0, 0, 4, box.size.y), color)
	_tracker.draw_string(FONT, Vector2(16, 23), "Return to HOOT" if ready else TITLE, HORIZONTAL_ALIGNMENT_LEFT, 180, 22, color)
	var x := 14
	for key: String in _cost:
		var item: StringName = Cargo.ITEMS[key]
		var need := int(_cost[key])
		var count := mini(_pack.ore_count(item), need)
		_tracker.draw_texture_rect(Pack.ICONS[item], Rect2(x, 28, 27, 27), false)
		_tracker.draw_string(FONT, Vector2(x + 32, 48), "%d / %d" % [count, need], HORIZONTAL_ALIGNMENT_LEFT,
				53, 20, MINT if count == need else TEXT)
		x += 92


func _draw() -> void:
	if _state.is_empty():
		return
	_draw_frame()
	_tab(_back, "Trade")
	draw_string(FONT, Vector2(0, 39), TITLE, HORIZONTAL_ALIGNMENT_CENTER, size.x, 32, GOLD)
	var done := _state == "delivered"
	var first := "HOOT    The relay took a hit in the last dust storm."
	var second := "Bring me these bars for the repair crew."
	if done:
		first = "HOOT    The repair crew has your shipment."
		second = "We're back on the air. Thanks, pilot."
	elif _state == "active":
		second = "Ready for dispatch. Hand over the bars?" if _ready_to_deliver() else "Bring the bars here in your Space Pack."
	draw_string(FONT, Vector2(23, 82), first, HORIZONTAL_ALIGNMENT_LEFT, 398, 21, TEXT)
	draw_string(FONT, Vector2(23, 106), second, HORIZONTAL_ALIGNMENT_LEFT, 398, 21, TEXT)
	var y := 122
	for key: String in _cost:
		var item: StringName = Cargo.ITEMS[key]
		var count := _pack.ore_count(item)
		var need := int(_cost[key])
		var label := "Sent" if done else "%d / %d" % [mini(count, need), need]
		var r := Rect2(21, y, size.x - 42, 45)
		draw_rect(r, INK)
		draw_rect(r.grow(-2), Color("23374a"))
		draw_texture_rect(Pack.ICONS[item], Rect2(32, y + 5, 36, 36), false)
		draw_string(FONT, Vector2(81, y + 30), "%d × %s" % [need, item], HORIZONTAL_ALIGNMENT_LEFT, 240, 23, TEXT)
		draw_string(FONT, Vector2(327, y + 30), label, HORIZONTAL_ALIGNMENT_RIGHT, 78, 23, MINT if done or count >= need else GOLD)
		y += 50
	draw_string(FONT, Vector2(22, 250), "Paid" if done else "One-time reward", HORIZONTAL_ALIGNMENT_LEFT, 186, 20, MUTED)
	draw_texture(Pack.CREDIT, Vector2(22, 265))
	draw_string(FONT, Vector2(57, 286), "%d credits" % _reward, HORIZONTAL_ALIGNMENT_LEFT, 154, 25, GOLD)
	var caption := "Accept job" if _state == "offered" else "Deliver bars"
	if done:
		caption = "Back to trade"
	_tab(_action, "Sending…" if _pending else caption, not _action.disabled)
	if _action.disabled:
		draw_rect(_action.get_rect(), Color("07101b55"))

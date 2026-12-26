extends "res://moon/refinery/station_panel.gd"
## Stock and the pilot's actual pack are the two sides of a trade.

signal requested(side: String, item: String, amount: int, slot: int)
signal message(text: String)
signal examined(item: StringName, amount: int)

const Shipment := preload("res://moon/shop/shipment.gd")
const Shop := preload("res://moon/shop/shop.gd")
const OptionsMenu := preload("res://moon/options_menu.gd")
const QUANTITIES := [1, 5, 10, 50]
const COUNT := Color("ffea70")
const COLUMNS := 5
const HELP := "Buy here or sell from your Space Pack"

var _market: Dictionary
var _stock: Dictionary
var _pack: Pack
var _icons: Dictionary[String, Button] = {}
var _modes: Dictionary[int, Button] = {}
var _amount := 0  # Zero checks the price without spending anything.
var _pending := false
var _hover_slot := -1
var _menu_slot := -1
var _menu_key := ""
var _jobs: Button

@onready var shipment: Shipment = $Shipment
@onready var _menu: OptionsMenu = $"../TradeMenu"


func _ready() -> void:
	super()
	_close.position.x = size.x - 46
	_jobs = _button("Jobs", Rect2(18, 14, 70, 30))
	_jobs.hide()
	_jobs.pressed.connect(_open_jobs)
	shipment.dismissed.connect(dismissed.emit)
	shipment.visibility_changed.connect(queue_redraw)
	_modes[0] = _button("Value", Rect2(24, 181, 104, 36))
	_menu.get_node("Rows/Value").pressed.connect(_choose.bind(0))
	_menu.get_node("Rows/Examine").pressed.connect(_choose.bind(-1))
	var x := 246
	for n: int in QUANTITIES:
		_modes[n] = _button("Quantity%d" % n, Rect2(x, 181, 38, 36))
		_menu.get_node("Rows/Trade%d" % n).pressed.connect(_choose.bind(n))
		x += 45
	for n: int in _modes:
		_modes[n].pressed.connect(_set_amount.bind(n))


func set_shipment(job: Dictionary) -> void:
	shipment.configure(job, _pack)
	_jobs.show()
	queue_redraw()


func _open_jobs() -> void:
	if _pending:
		return
	_menu.hide()
	shipment.show()


func configure(market: Dictionary, pack: Pack) -> void:
	_market = market
	_pack = pack
	_pack.trade_slot_requested.connect(_pack_click)
	_pack.trade_hovered.connect(_pack_hover)
	var extra_height := maxi(0, (_market.size() - 1) / COLUMNS) * 58
	size.y += extra_height
	for b in _modes.values():
		b.position.y += extra_height
	for key: String in _market:
		var i := _icons.size()
		var rect := Rect2(50 + (i % COLUMNS) * 71, 60 + (i / COLUMNS) * 58, 58, 56)
		var b := _button("buy_" + key, rect)
		b.gui_input.connect(_stock_input.bind(key))
		_icons[key] = b
	# The job page sits above the trade buttons that were just created.
	move_child(shipment, -1)


func update_stock(stock: Dictionary) -> void:
	_stock = stock
	refresh()


func open() -> bool:
	if _market.is_empty():
		return false
	_pack.set_trading(true)
	_set_amount(0)
	show()
	return true


func close() -> void:
	shipment.hide()
	_menu.hide()
	_pack.set_trading(false)
	hide()


func finish() -> void:
	_pending = false
	refresh()


func refresh() -> void:
	if _menu.visible and _menu_slot >= 0 and _pack.cargo.item_at(_menu_slot) != Cargo.ITEMS[_menu_key]:
		_menu.hide()
	queue_redraw()


func _set_amount(n: int) -> void:
	_amount = n
	queue_redraw()


func _stock_input(event: InputEvent, key: String) -> void:
	if not event is InputEventMouseButton or not event.pressed or event.alt_pressed:
		return
	if event.button_index == MOUSE_BUTTON_RIGHT or (event.button_index == MOUSE_BUTTON_LEFT and event.ctrl_pressed):
		_options(_icons[key].global_position + event.position, key, -1)
	elif event.button_index == MOUSE_BUTTON_LEFT:
		_act(key, -1, _amount)


func _pack_hover(slot: int) -> void:
	_hover_slot = slot
	queue_redraw()


func _pack_click(point: Vector2, slot: int, options: bool) -> void:
	if not visible or shipment.visible:
		return
	var key: String = Cargo.ITEMS.find_key(_pack.cargo.item_at(slot))
	if options:
		_options(point, key, slot)
	else:
		_act(key, slot, _amount)


func _options(point: Vector2, key: String, slot: int) -> void:
	_menu_key = key
	_menu_slot = slot
	var item: StringName = Cargo.ITEMS[key]
	var verb := "Buy" if slot < 0 else "Sell"
	_menu.get_node("Rows/Value").text = "Value " + item
	_menu.get_node("Rows/Examine").text = "Examine " + item
	for n: int in QUANTITIES:
		var b := _menu.get_node("Rows/Trade%d" % n) as Button
		b.text = "%s %d %s" % [verb, n, item]
		b.visible = key in _market
	_menu.present(point)


func _choose(n: int) -> void:
	_menu.hide()
	_act(_menu_key, _menu_slot, n)


func _available(key: String, slot: int) -> int:
	return int(_stock[key]) if slot < 0 else _pack.ore_count(Cargo.ITEMS[key])


func _act(key: String, slot: int, n: int) -> void:
	if not visible or _pending:
		return
	var item: StringName = Cargo.ITEMS[key]
	if slot >= 0 and _pack.cargo.item_at(slot) != item:
		return
	if n < 0:
		examined.emit(item, _available(key, slot))
		return
	if key not in _market:
		message.emit("Your starter pickaxe stays with you.")
		return
	var side := "buy" if slot < 0 else "sell"
	var price := int(_market[key][side])
	if n == 0:
		if slot < 0:
			message.emit("%s costs %d credits each." % [item, price])
		else:
			message.emit("HOOT pays %d credits per %s." % [price, item])
		return
	var amount := mini(n, _available(key, slot))
	if amount == 0:
		message.emit("HOOT is out of %s." % item.to_lower())
		return
	_pending = true
	queue_redraw()
	requested.emit(side, key, amount, slot)


func _hint(key: String, slot: int) -> String:
	if key not in _market:
		return "Your starter pickaxe stays with you."
	var side := "buy" if slot < 0 else "sell"
	var count := _available(key, slot)
	var item: StringName = Cargo.ITEMS[key]
	if count == 0:
		return "%s   ·   Sold out" % item
	if _amount == 0:
		return "Value %s   ·   %d credits each" % [item, _market[key][side]]
	var n := mini(count, _amount)
	return "%s %d %s   ·   %d credits" % [side.capitalize(), n, item, n * _market[key][side]]


func _draw() -> void:
	if shipment.visible:
		return
	_draw_frame()
	if _jobs.visible:
		_tab(_jobs, "Jobs", shipment._state != "delivered")
	draw_string(FONT, Vector2(0, 39), Shop.TITLE, HORIZONTAL_ALIGNMENT_CENTER, size.x, 32, GOLD)
	var field := Rect2(10, 49, size.x - 20, size.y - 113)
	draw_rect(field, INK)
	draw_rect(field.grow(-2), Color("293441"))
	var hint := HELP
	if _hover_slot >= 0 and _pack.cargo.count_at(_hover_slot):
		hint = _hint(Cargo.ITEMS.find_key(_pack.cargo.item_at(_hover_slot)), _hover_slot)
	for key: String in _icons:
		var b := _icons[key]
		var pos := b.position
		var count := int(_stock.get(key, 0))
		if b.is_hovered():
			draw_rect(b.get_rect(), Color("394959"))
			hint = _hint(key, -1)
		var tint := Color.WHITE if count > 0 else Color("89929a")
		draw_texture_rect(Pack.ICONS[Cargo.ITEMS[key]], Rect2(pos + Vector2(9, 10), Vector2(40, 40)), false, tint)
		var quantity := Pack.quantity(count)
		draw_string_outline(FONT, pos + Vector2(2, 18), quantity, HORIZONTAL_ALIGNMENT_LEFT, 56, 23, 4, INK)
		draw_string(FONT, pos + Vector2(2, 18), quantity, HORIZONTAL_ALIGNMENT_LEFT, 56, 23, COUNT if count else MUTED)
	draw_string(FONT, Vector2(12, size.y - 81), "Trading…" if _pending else hint, HORIZONTAL_ALIGNMENT_CENTER,
			size.x - 24, 21, MUTED if hint == HELP else GOLD)
	draw_string(FONT, Vector2(161, size.y - 30), "Quantity", HORIZONTAL_ALIGNMENT_LEFT, 82, 22, GOLD)
	for n: int in _modes:
		var b := _modes[n]
		var rect := b.get_rect()
		var selected := n == _amount
		draw_rect(rect.grow(2), INK)
		draw_rect(rect, GOLD if b.is_hovered() else Color("d48c4e") if selected else EDGE)
		draw_rect(rect.grow(-2), Color("833d2d") if selected else Color("304155"))
		if n == 0:
			draw_texture(Pack.CREDIT, rect.position + Vector2(9, 5))
			draw_string(FONT, rect.position + Vector2(43, 25), "Value", HORIZONTAL_ALIGNMENT_LEFT, 59, 24, TEXT)
		else:
			draw_string(FONT, rect.position + Vector2(0, 25), str(n), HORIZONTAL_ALIGNMENT_CENTER,
					rect.size.x, 24, TEXT if selected else GOLD)

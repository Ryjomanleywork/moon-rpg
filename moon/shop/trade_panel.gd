extends "res://moon/refinery/station_panel.gd"
## Both columns quote a single unit. Only an explicit Buy/Sell sends a request.

signal requested(side: String, item: String, amount: int)

const Shop := preload("res://moon/shop/shop.gd")
const MINT := Color("96efcf")
const WARN := Color("ffae80")
const COL := 383
const ROW := 42
const START := 80
const SIDES := ["buy", "sell"]

var _market: Dictionary
var _stock: Dictionary
var _pack: Pack
var _rows: Array[Button] = []
var _side := "sell"
var _item := "impact_pickaxe"
var _amount := 1
var _pending := false
var _less: Button
var _more: Button
var _max: Button
var _action: Button
var _reason := ""


func _ready() -> void:
	super()
	_close.position.x = size.x - 46
	_less = _button("Minus", Rect2(317, 306, 36, 38))
	_more = _button("Plus", Rect2(407, 306, 36, 38))
	_max = _button("Max", Rect2(451, 306, 62, 38))
	_action = _button("Confirm", Rect2(528, 302, 254, 46))
	_less.pressed.connect(_adjust.bind(-1))
	_more.pressed.connect(_adjust.bind(1))
	_max.pressed.connect(_maximum)
	_action.pressed.connect(_submit)


func configure(market: Dictionary, pack: Pack) -> void:
	_market = market
	_pack = pack
	for col in 2:
		var side: String = SIDES[col]
		var row := 0
		for key: String in _market:
			var b := _button(side + "_" + key, Rect2(16 + col * COL, START + row * ROW, COL - 3, ROW - 2))
			b.pressed.connect(_select.bind(side, key))
			_rows.append(b)
			row += 1


func update_stock(stock: Dictionary) -> void:
	_stock = stock
	refresh()


func open() -> bool:
	if _market.is_empty():
		return false
	show()
	for key: String in _market:
		if _pack.ore_count(Cargo.ITEMS[key]) > 0:
			_select("sell", key)
			return true
	_select("buy", "impact_pickaxe")
	return true


func _select(side: String, item: String) -> void:
	_side = side
	_item = item
	_amount = 1
	refresh()


func _adjust(delta: int) -> void:
	_amount = clampi(_amount + delta, 1, maxi(_limit(), 1))
	refresh()


func _maximum() -> void:
	_amount = maxi(1, _limit())
	refresh()


func _limit() -> int:
	var item: StringName = Cargo.ITEMS[_item]
	if _side == "sell":
		return _pack.ore_count(item)
	var available := mini(int(_stock[_item]), _pack.credits / int(_market[_item].buy))
	if item in Cargo.PICKS:
		return mini(available, Cargo.CAPACITY - _pack.cargo.used_slots())
	return available if _pack.can_store_ore(item) else 0


func _submit() -> void:
	if _pending or _amount > _limit():
		return
	_pending = true
	refresh()
	requested.emit(_side, _item, _amount)


func finish() -> void:
	_pending = false
	_amount = 1
	refresh()


func refresh() -> void:
	if not visible or _market.is_empty():
		return
	var limit := _limit()
	_reason = ""
	if _pending:
		_reason = "Trading…"
	elif _side == "sell" and _amount > limit:
		_reason = "Not enough in pack" if limit > 0 else "None in pack"
	elif _side == "buy":
		if _amount > int(_stock[_item]):
			_reason = "Low stock" if _stock[_item] > 0 else "Sold out"
		elif _amount * int(_market[_item].buy) > _pack.credits:
			_reason = "Not enough credits"
		elif _amount > limit:
			_reason = "Make room in pack"
	_action.disabled = not _reason.is_empty()
	_less.disabled = _pending or _amount <= 1
	_more.disabled = _pending or _amount >= limit
	_max.disabled = _pending or limit <= 0 or _amount == limit
	for b in _rows:
		b.disabled = _pending
	queue_redraw()


func _text(value: String, x: int, y: int, width: int, pixels: int, color: Color, right := false) -> void:
	draw_string(FONT, Vector2(x, y), value, HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT,
			width, pixels, color)


func _draw() -> void:
	_draw_frame()
	_text(Shop.TITLE, 23, 40, 323, 34, TEXT)
	_text("TRADE", 207, 39, 102, 22, Pack.CYAN)
	draw_texture(Pack.CREDIT, Vector2(536, 17))
	_text("%s credits" % _pack.credits, 571, 38, 167, 25, GOLD)
	for col in 2:
		var side: String = SIDES[col]
		var x := 16 + col * COL
		var color := Pack.CYAN if col == 0 else MINT
		draw_rect(Rect2(x, 51, COL - 3, 27), INK)
		_text(Shop.MERCHANT + "'S STOCK" if col == 0 else "YOUR SPACE PACK", x + 10, 71, 215, 22, color)
		_text("Qty", x + 234, 70, 51, 19, MUTED, true)
		_text("Buy" if col == 0 else "Sell", x + 297, 70, 69, 19, MUTED, true)
		var row := 0
		for key: String in _market:
			var b := _rows[col * _market.size() + row]
			var selected := side == _side and key == _item
			var item: StringName = Cargo.ITEMS[key]
			var n := int(_stock[key]) if col == 0 else _pack.ore_count(item)
			var rect := b.get_rect()
			var y := int(rect.position.y)
			var hover := b.is_hovered() and not b.disabled
			draw_rect(rect, color if selected else (GOLD if hover else INK))
			draw_rect(rect.grow(-2), Color("304e5f") if selected or hover else Color("203447"))
			draw_texture_rect(Pack.ICONS[item], Rect2(x + 8, y + 4, 32, 32), false,
					Color.WHITE if n > 0 else Color("838b92"))
			_text(item, x + 48, y + 27, 185, 22, TEXT if n > 0 else MUTED)
			_text(str(n), x + 222, y + 27, 63, 21, color if n else MUTED, true)
			_text("%d cr" % _market[key][side], x + 292, y + 27, 74, 21, GOLD if n else MUTED, true)
			row += 1
	var unit := int(_market[_item][_side])
	var buying := _side == "buy"
	_text(Cargo.ITEMS[_item], 23, 321, 285, 24, TEXT)
	_text("%d credits each" % unit, 23, 343, 285, 20, MUTED)
	_control(_less, "−")
	_control(_more, "+")
	_control(_max, "Max")
	draw_string(FONT, Vector2(353, 333), str(_amount), HORIZONTAL_ALIGNMENT_CENTER, 54, 25, TEXT)
	var action := ("Buy %d for %d cr" if buying else "Sell %d for %d cr") % [_amount, _amount * unit]
	_control(_action, _reason if _action.disabled else action, Pack.CYAN if buying else MINT)


func _control(b: Button, caption: String, accent := Color("60798d")) -> void:
	var r := b.get_rect()
	draw_rect(r, EDGE if b.disabled else (GOLD if b.is_hovered() else accent))
	draw_rect(r.grow(-2), Color("142231") if b.disabled else Color("20535e") if b == _action else Color("314557"))
	var color := WARN if b == _action and b.disabled and not _pending else MUTED if b.disabled else TEXT
	draw_string(FONT, r.position + Vector2(0, r.size.y / 2 + 8), caption, HORIZONTAL_ALIGNMENT_CENTER,
			r.size.x, 25, color)

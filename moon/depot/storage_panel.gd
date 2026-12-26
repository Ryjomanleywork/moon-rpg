extends "res://moon/refinery/station_panel.gd"
## The pack and storage display the last acknowledged inventory of this pilot.

signal requested(side: String, key: String, amount: int, slot: int)
signal message(text: String)

const CHEST := preload("res://moon/depot/depot.svg")
const HELP := "Click a pack slot to deposit or a row to withdraw."
const CYAN := Color("99e6ff")
const AMOUNTS := [1, 5, 10, 0]

var _pack: Pack
var _contents := {}
var _pending := false
var _rows: Dictionary[String, Button] = {}
var _modes: Dictionary[int, Button] = {}
var _amount := 1
var _hover_slot := -1
var _key := ""
var _slot := -1

@onready var _menu := $"../StorageMenu"


func _ready() -> void:
	super()
	_close.position.x = size.x - 46
	for key: String in Cargo.ITEMS:
		if Cargo.ITEMS[key] == Cargo.LUNAR_PICK:
			continue
		var b := _button("withdraw_" + key, Rect2(18, 84 + 44 * _rows.size(), size.x - 36, 41))
		b.gui_input.connect(_row_input.bind(key))
		_rows[key] = b
	for n: int in AMOUNTS:
		var b := _button("Quantity%d" % n, Rect2(158 + _modes.size() * 64, 349, 56, 32))
		b.pressed.connect(_select.bind(n))
		_modes[n] = b
		_menu.get_node("Rows/Move%d" % n).pressed.connect(_choose.bind(n))


func setup(pack: Pack) -> void:
	_pack = pack
	_pack.trade_slot_requested.connect(_pack_click)
	_pack.trade_hovered.connect(_pack_hover)


func open() -> void:
	_pack.set_trading(true)
	_select(1)
	_hover_slot = -1
	show()


func close() -> void:
	_menu.hide()
	_pack.set_trading(false)
	hide()


func sync(contents: Dictionary) -> void:
	_contents = contents
	_pending = false
	queue_redraw()


func _select(n: int) -> void:
	_amount = n
	queue_redraw()


func _pack_hover(slot: int) -> void:
	if visible:
		_hover_slot = slot
		queue_redraw()


func _pack_click(point: Vector2, slot: int, options: bool) -> void:
	if not visible:
		return
	var key: String = Cargo.ITEMS.find_key(_pack.cargo.item_at(slot))
	if not _rows.has(key):
		message.emit("Your starter pickaxe stays with you.")
		return
	_start(point, key, slot, options)


func _row_input(event: InputEvent, key: String) -> void:
	if event is InputEventMouseButton and event.pressed and not event.alt_pressed:
		if event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			_start(_rows[key].global_position + event.position, key, -1,
					event.ctrl_pressed or event.button_index == MOUSE_BUTTON_RIGHT)


func _start(point: Vector2, key: String, slot: int, options: bool) -> void:
	if _pending:
		return
	_slot = slot
	_key = key
	if options:
		var verb := "Withdraw" if slot < 0 else "Deposit"
		_menu.get_node("Rows/Heading").text = Cargo.ITEMS[key]
		for n: int in AMOUNTS:
			_menu.get_node("Rows/Move%d" % n).text = verb + (" all" if not n else " %d" % n)
		_menu.present(point)
	else:
		_choose(_amount)


func _count(key: String, slot: int, n: int) -> int:
	var count := int(_contents.get(key, 0)) if slot < 0 else _pack.cargo.count_at(slot)
	return mini(n, count) if n else count


func _choose(n: int) -> void:
	_menu.hide()
	if not visible or _pending or (_slot >= 0 and _pack.cargo.item_at(_slot) != Cargo.ITEMS[_key]):
		return
	var count := _count(_key, _slot, n)
	if count <= 0:
		message.emit("There is no %s in storage." % Cargo.ITEMS[_key].to_lower())
		return
	_pending = true
	queue_redraw()
	requested.emit("deposit" if _slot >= 0 else "withdraw", _key, count, _slot)


func finish() -> void:
	_pending = false
	queue_redraw()


func _draw() -> void:
	_draw_frame()
	draw_texture(CHEST, Vector2(21, 13))
	draw_string(FONT, Vector2(0, 38), "Personal storage", HORIZONTAL_ALIGNMENT_CENTER, size.x, 32, GOLD)
	draw_string(FONT, Vector2(24, 73), "Cargo", HORIZONTAL_ALIGNMENT_LEFT, 115, 21, CYAN)
	draw_string(FONT, Vector2(288, 73), "Stored", HORIZONTAL_ALIGNMENT_RIGHT, 113, 21, CYAN)
	var hint := HELP
	if _hover_slot >= 0 and _pack.cargo.count_at(_hover_slot):
		var item := _pack.cargo.item_at(_hover_slot)
		var count := _count(Cargo.ITEMS.find_key(item), _hover_slot, _amount)
		hint = "Deposit %d × %s" % [count, item] if item != Cargo.LUNAR_PICK else "Your starter stays with you."
	for key: String in _rows:
		var b := _rows[key]
		var r := b.get_rect()
		var count := int(_contents.get(key, 0))
		var tint := TEXT if count else MUTED
		draw_rect(r, INK)
		draw_rect(r.grow(-2), Color("355370") if b.is_hovered() else Color("22374c"))
		draw_texture_rect(Pack.ICONS[Cargo.ITEMS[key]], Rect2(r.position + Vector2(9, 4), Vector2(33, 33)), false,
				Color.WHITE if count else Color("8c98a5"))
		draw_string(FONT, r.position + Vector2(56, 28), Cargo.ITEMS[key], HORIZONTAL_ALIGNMENT_LEFT, 252, 23, tint)
		draw_string(FONT, r.position + Vector2(277, 28), Pack.quantity(count), HORIZONTAL_ALIGNMENT_RIGHT,
				105, 23, GOLD if count else MUTED)
		if b.is_hovered():
			hint = "Withdraw %d × %s" % [_count(key, -1, _amount), Cargo.ITEMS[key]] if count else "Nothing stored yet."
	draw_string(FONT, Vector2(12, 330), "Transferring…" if _pending else hint,
			HORIZONTAL_ALIGNMENT_CENTER, size.x - 24, 20, MUTED if hint == HELP else GOLD)
	draw_string(FONT, Vector2(24, 372), "Quantity", HORIZONTAL_ALIGNMENT_LEFT, 120, 23, GOLD)
	for n: int in _modes:
		var b := _modes[n]
		_tab(b, str(n) if n else "All", n == _amount)

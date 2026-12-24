extends "res://moon/refinery/station_panel.gd"
## One recipe for the first fabrication playtest. Only the server spends bars.

signal craft_requested(product: String)

const PRODUCT := "impact_pickaxe"
const HAMMER := preload("res://moon/refinery/hammer.svg")
const SHORT := Color("ffad7b")
var _craft: Button
var _recipe: Dictionary
var _pack: Pack
var _level := 1
var _pending := false
var _status := ""


func _ready() -> void:
	super()
	_craft = _button("Craft", Rect2(16, 202, 330, 42))
	_craft.pressed.connect(_request)


func configure(pickaxes: Dictionary, pack: Pack) -> void:
	_recipe = pickaxes[PRODUCT]
	_pack = pack


func open(level: int) -> void:
	_level = level
	refresh()
	show()


func _request() -> void:
	_pending = true
	refresh()
	craft_requested.emit(PRODUCT)


func finish() -> void:
	_pending = false
	refresh()


func refresh() -> void:
	if _recipe.is_empty():
		_status = "Workbench offline"
	elif _pending:
		_status = "Fabricating…"
	elif _level < _recipe.level:
		_status = "Requires Mining level %d" % _recipe.level
	else:
		_status = ""
		for key: String in _recipe.cost:
			if _pack.ore_count(Cargo.ITEMS[key]) < _recipe.cost[key]:
				_status = "More bars needed"
	_craft.disabled = not _status.is_empty()
	queue_redraw()


func _draw() -> void:
	_draw_frame()
	draw_texture(HAMMER, Vector2(17, 13))
	draw_string(FONT, Vector2(55, 38), "Fabrication bench", HORIZONTAL_ALIGNMENT_LEFT, 256, 29, TEXT)
	if _recipe.is_empty():
		return
	draw_rect(Rect2(16, 52, 330, 58), INK)
	draw_rect(Rect2(18, 54, 326, 54), Color("224050"))
	draw_texture(Pack.ICONS[Cargo.IMPACT_PICK], Vector2(26, 63))
	draw_string(FONT, Vector2(72, 77), Cargo.IMPACT_PICK, HORIZONTAL_ALIGNMENT_LEFT, 200, 25, GOLD)
	draw_string(FONT, Vector2(271, 77), "+%d XP" % _recipe.xp, HORIZONTAL_ALIGNMENT_RIGHT, 64, 21, Color("97ffe0"))
	var stats := "Mining Lv. %d     %s s / swing" % [_recipe.level, String.num(_recipe.seconds, 2)]
	draw_string(FONT, Vector2(72, 99), stats, HORIZONTAL_ALIGNMENT_LEFT, 266, 21, Pack.CYAN)
	var y := 117
	for key: String in _recipe.cost:
		var item: StringName = Cargo.ITEMS[key]
		var count := _pack.ore_count(item)
		var needed: int = _recipe.cost[key]
		draw_texture(Pack.ICONS[item], Vector2(21, y))
		draw_string(FONT, Vector2(66, y + 25), item, HORIZONTAL_ALIGNMENT_LEFT, 188, 22, TEXT)
		draw_string(FONT, Vector2(240, y + 25), "%d / %d" % [count, needed],
				HORIZONTAL_ALIGNMENT_RIGHT, 95, 23, Pack.CYAN if count >= needed else SHORT)
		y += 40
	var hover := _craft.is_hovered() and not _craft.disabled
	draw_rect(_craft.get_rect(), EDGE if _craft.disabled else (GOLD if hover else Pack.CYAN))
	draw_rect(_craft.get_rect().grow(-2), Color("142231") if _craft.disabled else Color("22616a"))
	draw_string(FONT, Vector2(16, 230), _status if _craft.disabled else "Craft pickaxe",
			HORIZONTAL_ALIGNMENT_CENTER, 330, 24, MUTED if _craft.disabled else TEXT)

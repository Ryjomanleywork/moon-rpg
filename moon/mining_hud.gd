extends Control
## A skill tracker only displays server-confirmed XP.

const TRACKER := preload("res://moon/mining_tracker.svg")
const FONT := preload("res://fonts/Jersey10-Regular.ttf")
const INK := Color("07111f")
const GOLD := Color("ffd377")
const CYAN := Color("95e6ff")
const LINGER := 4.0
const FADE := 0.45
const RISE := 1.12

const STYLES := {
	"Mining": {"icon": preload("res://moon/mining_pick.svg"), "fill": Color("42b5e5"), "gain": CYAN},
	"Refining": {"icon": preload("res://moon/refinery/furnace.svg"), "fill": Color("ec9146"), "gain": GOLD},
	"Fabrication": {"icon": preload("res://moon/refinery/hammer.svg"), "fill": Color("24b99e"), "gain": Color("97ffe0")},
}

@export_enum("Mining", "Refining", "Fabrication") var skill := "Mining"
var xp := 0
var level := 1
var _target := 0
var _fraction := 0.0
var _previous := 0.0
var _gain := 0
var _shift := 0.0
var _level_up := false
var _elapsed := 0.0
var _idle := 0.0
var _active := false

@onready var _player: Node3D = $"../Colonist"
@onready var _orbit: Node2D = $"../MiningOrbit"
@onready var _style: Dictionary = STYLES[skill]


func _ready() -> void:
	clear()


func clear() -> void:
	_active = false
	_gain = 0
	_level_up = false
	set_process(false)
	hide()


func restore(state: Dictionary) -> void:
	clear()
	_set_progress(state)
	_previous = _fraction


func _set_progress(state: Dictionary) -> void:
	xp = int(state.xp)
	level = int(state.level)
	_target = int(state.target)
	_fraction = float(xp - int(state.start)) / (_target - int(state.start))


func begin() -> void:
	_active = true
	if _target > 0:
		_reveal()


func finish() -> void:
	_active = false


func award(state: Dictionary) -> void:
	if int(state.xp) <= xp:
		return
	_gain = int(state.xp) - xp
	_level_up = int(state.level) > level
	# Choose a clear path once. Hiding the orbit on the last hit must not
	# make the floating number jump sideways in the middle of its rise.
	var gap := _orbit.position - _head_position()
	_shift = 0.0
	if _orbit.visible and gap.y >= -90.0 and gap.y <= 15.0 and absf(gap.x) < 60.0:
		_shift = gap.x + (-60.0 if gap.x >= 0 else 60.0)
	_previous = _fraction
	_set_progress(state)
	_elapsed = 0.0
	_reveal()


func _reveal() -> void:
	_idle = 0.0
	modulate.a = 1.0
	show()
	set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	if not _active:
		_idle += delta
		modulate.a = 1.0 - smoothstep(LINGER, LINGER + FADE, _idle)
		if _idle >= LINGER + FADE:
			clear()
			return
	if _gain > 0:
		_elapsed += delta
		if _elapsed >= RISE:
			_gain = 0
			_level_up = false
			_previous = _fraction
		queue_redraw()


func _draw() -> void:
	draw_texture(TRACKER, Vector2.ZERO)
	draw_texture(_style.icon, Vector2(16, 13))
	draw_string(FONT, Vector2(54, 37), skill, HORIZONTAL_ALIGNMENT_LEFT, 118, 27, Color("fff3da"))
	draw_string(FONT, Vector2(137, 36), "Level %d" % level, HORIZONTAL_ALIGNMENT_RIGHT, 113, 24, GOLD)
	draw_string(FONT, Vector2(19, 78), "%d XP" % xp, HORIZONTAL_ALIGNMENT_LEFT, 105, 20, CYAN)
	var next := "Level up!" if _level_up else "%d to Level %d" % [_target - xp, level + 1]
	draw_string(FONT, Vector2(114, 78), next, HORIZONTAL_ALIGNMENT_RIGHT, 137, 20,
			GOLD if _level_up else Color("c2d2df"))

	# On a level boundary, let the old bar fill and flash before resetting it.
	var complete := _level_up and _elapsed < 0.68
	var fill := lerpf(_previous, 1.0 if complete else _fraction, smoothstep(0.0, 0.28, _elapsed))
	var width := roundi(230.0 * fill)
	if width > 0:
		draw_rect(Rect2(20, 48, width, 9), GOLD if complete else _style.fill)
		draw_rect(Rect2(20, 48, width, 2), Color("fff4b8") if complete else _style.gain.lightened(0.3))
		draw_rect(Rect2(20 + width - 1, 48, 1, 9), Color("ecfcff"))
	if _gain > 0:
		_draw_gain()


func _head_position() -> Vector2:
	return get_viewport().get_camera_3d().unproject_position(_player.global_position + Vector3.UP * 2.05)


func _draw_gain() -> void:
	var t := _elapsed / RISE
	var alpha := 1.0 - smoothstep(0.58, 1.0, t)
	var baseline := (_head_position() - global_position + Vector2(_shift - 50, -4 - 46 * t)).round()
	var text := "+%d XP" % _gain
	draw_string_outline(FONT, baseline, text, HORIZONTAL_ALIGNMENT_CENTER, 100, 26, 5,
			Color(INK, alpha))
	draw_string(FONT, baseline, text, HORIZONTAL_ALIGNMENT_CENTER, 100, 26, Color(_style.gain, alpha))

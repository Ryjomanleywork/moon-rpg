extends Node2D
## Short screen-space confirmation of the most recent press.

enum Kind { WALK, INTERACT }

const WALK_COLOR := Color("1ec5ff")
const INTERACT_COLOR := Color("ff1b1e")
const FRAME_SECONDS := 0.1

# Each 16x16 frame mirrors this top-left quarter. # is the outline, x the fill.
const FRAMES := [
	[
		"........",
		"........",
		"........",
		"....##..",
		"...#xx#.",
		"....#xx#",
		".....#xx",
		"......#x",
	],
	[
		"........",
		"..##....",
		".#xx#...",
		"..#xx#..",
		"..#xxx#.",
		"...#xxx#",
		"....#xxx",
		".....##x",
	],
	[
		"........",
		"..##....",
		".#xx#...",
		"..#xx#..",
		"..#xxx#.",
		"...#x#..",
		"....#...",
		"........",
	],
	[
		"........",
		"..##....",
		".#xx#...",
		"..##....",
		"........",
		"........",
		"........",
		"........",
	],
]

var _color := WALK_COLOR
var _frame := 0
var _elapsed := 0.0
var _just_pressed := false


func _ready() -> void:
	clear()


func flash(screen_position: Vector2, kind: Kind = Kind.WALK) -> void:
	position = screen_position.round()
	_color = INTERACT_COLOR if kind == Kind.INTERACT else WALK_COLOR
	_elapsed = 0.0
	_frame = 0
	_just_pressed = true
	show()
	queue_redraw()
	set_process(true)


func clear() -> void:
	hide()
	set_process(false)


func _process(delta: float) -> void:
	# The first delta covers time before the press. Start the clock on this draw.
	if _just_pressed:
		_just_pressed = false
		return
	_elapsed += delta
	# Allow for floating-point rounding at exact frame boundaries.
	var next := floori(_elapsed / FRAME_SECONDS + 0.000001)
	if next >= FRAMES.size():
		clear()
	elif next != _frame:
		_frame = next
		queue_redraw()


func _draw() -> void:
	for y in 8:
		for x in 8:
			var pixel: String = FRAMES[_frame][y][x]
			if pixel == ".":
				continue
			var color := Color.BLACK if pixel == "#" else _color
			for px in [x - 8, 7 - x]:
				for py in [y - 8, 7 - y]:
					draw_rect(Rect2(px, py, 1, 1), color)

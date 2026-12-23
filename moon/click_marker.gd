extends Node2D
## A fixed-size pixel X anchored to the reachable spot on the ground.

const LIFETIME := 0.42
const COLORS := {
	"#": Color("071932"),
	"s": Color("1861dc"),
	"b": Color("39abff"),
	"h": Color("a1e4ff"),
}
const PIXELS := [
	".##.....##.",
	"#hb#...#bh#",
	"#sbh#.#hbs#",
	".#sbh#hbs#.",
	"..#sbhbs#..",
	"...#bbb#...",
	"..#hbsbh#..",
	".#hbs#sbh#.",
	"#hbs#.#sbh#",
	"#bs#...#sb#",
	".##.....##.",
]

var _target: Vector3
var _elapsed := 0.0


func _ready() -> void:
	clear()


func flash(target: Vector3) -> void:
	_target = target
	_elapsed = 0.0
	self_modulate.a = 1.0
	_project_target()
	set_process(true)


func clear() -> void:
	hide()
	set_process(false)


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= LIFETIME:
		clear()
		return
	self_modulate.a = 1.0 - smoothstep(0.24, LIFETIME, _elapsed)
	_project_target()


func _project_target() -> void:
	var camera := get_viewport().get_camera_3d()
	visible = not camera.is_position_behind(_target)
	if visible:
		position = camera.unproject_position(_target).round()


func _draw() -> void:
	for y in PIXELS.size():
		for x in PIXELS[y].length():
			var pixel: String = PIXELS[y][x]
			if pixel != ".":
				draw_rect(Rect2(x * 2 - 11, y * 2 - 11, 2, 2), COLORS[pixel])

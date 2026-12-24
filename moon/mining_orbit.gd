extends Node2D
## This ring only follows the pick's timing. Its center stays transparent.

const RADIUS := 16.0
const FLASH_SECONDS := 0.12
const INK := Color("0a111e")
const TRACK := Color("344a60")
const BLUE := Color("50caff")
const GOLD := Color("ffd263")

var _outline := PackedVector3Array()
var _progress := 0.0
var _flash := false
var _first_swing := true


func begin(rock: MeshInstance3D) -> void:
	# Project the actual silhouette so the orbit clears the rock even from above.
	_outline.clear()
	for vertex in rock.mesh.get_faces():
		var point := rock.to_global(vertex)
		if not _outline.has(point):
			_outline.append(point)
	_first_swing = true
	show()


func update_swing(elapsed: float, contact: float, duration: float, last_hit: bool) -> void:
	var since_hit := elapsed - contact
	if since_hit >= 0.0:
		_first_swing = false
	_flash = since_hit >= 0.0 and since_hit < FLASH_SECONDS
	if _first_swing:
		_progress = elapsed / contact
	elif _flash or last_hit:
		_progress = 1.0
	else:
		# Recovery from the previous hit is part of the next orbit.
		_progress = (fposmod(since_hit, duration) - FLASH_SECONDS) / (duration - FLASH_SECONDS)
	modulate.a = 1.0 - smoothstep(FLASH_SECONDS, 0.35, since_hit) if last_hit else 1.0

	var camera := get_viewport().get_camera_3d()
	var bounds := Rect2(camera.unproject_position(_outline[0]), Vector2.ZERO)
	for point in _outline:
		bounds = bounds.expand(camera.unproject_position(point))
	var center := Vector2(bounds.get_center().x, bounds.position.y - RADIUS - 12.0)
	var screen := get_viewport_rect().grow(-RADIUS - 6.0)
	position = center.clamp(screen.position, screen.end).round()
	queue_redraw()


func _draw() -> void:
	var start := -PI / 2.0
	var end := start + TAU * _progress
	draw_arc(Vector2.ZERO, RADIUS, start, start + TAU, 48, INK, 7.0)
	draw_arc(Vector2.ZERO, RADIUS, start, start + TAU, 48, TRACK, 4.0)
	if _progress > 0.0:
		draw_arc(Vector2.ZERO, RADIUS, start, end, 48, GOLD if _flash else BLUE, 4.0)
	var tip := (Vector2.from_angle(end) * RADIUS).round()
	draw_circle(tip, 4.5, INK)
	draw_circle(tip, 3.2, GOLD)
	draw_circle(tip - Vector2.ONE, 1.4, Color("fff5bf"))

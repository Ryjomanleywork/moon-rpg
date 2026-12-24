extends "res://moon/options_menu.gd"
## Keep the picked rock and ground point fixed while the player keeps walking.

signal walk_requested(point: Vector2, goal: Vector2)
signal mine_requested(point: Vector2, rock: Boulder)
signal examine_requested(point: Vector2, description: String)

const Boulder := preload("res://moon/boulder.gd")

var _click: Vector2
var _goal: Vector2
var _rock: Boulder


func _ready() -> void:
	super()
	$Rows/Walk.pressed.connect(_walk)
	$Rows/Mine.pressed.connect(_mine)
	$Rows/Examine.pressed.connect(_examine)


func open_at(point: Vector2, goal: Vector2, rock: Boulder) -> void:
	_click = point
	_goal = goal
	if _rock != rock:
		if _rock:
			_rock.availability_changed.disconnect(_refresh_mine)
		_rock = rock
		_rock.availability_changed.connect(_refresh_mine)
	$Rows/Mine.visible = rock.has_vein()
	$Rows/Mine.text = "Mine meteoric iron" if rock.item == Boulder.Cargo.METEORIC_IRON else "Mine rock"
	_refresh_mine()
	$Rows/Examine.visible = not rock.description.is_empty()
	present(point)


func _refresh_mine() -> void:
	# Keep the rows in place if the last strike lands with this menu open.
	$Rows/Mine.disabled = not _rock.has_ore()


func _walk() -> void:
	hide()
	walk_requested.emit(_click, _goal)


func _mine() -> void:
	hide()
	mine_requested.emit(_click, _rock)


func _examine() -> void:
	hide()
	var text := "The vein is empty." if _rock.is_depleted() else _rock.description
	examine_requested.emit(_click, text)

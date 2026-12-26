extends "res://moon/options_menu.gd"
## Keep the picked rock and ground point fixed while the player keeps walking.

signal walk_requested(point: Vector2, goal: Vector2)
signal mine_requested(point: Vector2, rock: Boulder)
signal refine_requested(point: Vector2, desk: int)
signal examine_requested(point: Vector2, description: String)

const Boulder := preload("res://moon/boulder.gd")
const Workbench := preload("res://moon/workbench.gd")
const Depot := preload("res://moon/depot/depot.gd")
const Shop := preload("res://moon/shop/shop.gd")

var _click: Vector2
var _goal: Vector2
var _rock: Boulder
var _desk := 0


func _ready() -> void:
	super()
	$Rows/Walk.pressed.connect(_walk)
	$Rows/Mine.pressed.connect(_mine)
	$Rows/Examine.pressed.connect(_examine)


func open_at(point: Vector2, goal: Vector2, rock: Boulder) -> void:
	_desk = 0
	$Rows/Heading.text = "Choose Option"
	$Rows/Examine.text = "Examine rock"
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


func open_desk(point: Vector2, goal: Vector2, desk: int) -> void:
	$Rows/Heading.text = Shop.MERCHANT if desk == Shop.ID else "Choose Option"
	_click = point
	_goal = goal
	_desk = desk
	if _rock:
		_rock.availability_changed.disconnect(_refresh_mine)
		_rock = null
	$Rows/Mine.show()
	$Rows/Mine.text = "Craft pickaxe" if desk == Workbench.ID else "Refine bars"
	$Rows/Mine.disabled = false
	$Rows/Examine.show()
	$Rows/Examine.text = "Examine workbench" if desk == Workbench.ID else "Examine furnace"
	if desk == Depot.ID:
		$Rows/Mine.text = "Open storage"
		$Rows/Examine.text = "Examine lockers"
	if desk == Shop.ID:
		$Rows/Mine.text = "Trade"
		$Rows/Examine.text = "Examine " + Shop.MERCHANT
	present(point)


func _refresh_mine() -> void:
	# Keep the rows in place if the last strike lands with this menu open.
	$Rows/Mine.disabled = not _rock.has_ore()


func _walk() -> void:
	hide()
	walk_requested.emit(_click, _goal)


func _mine() -> void:
	hide()
	if _desk:
		refine_requested.emit(_click, _desk)
	else:
		mine_requested.emit(_click, _rock)


func _examine() -> void:
	hide()
	if _desk == Depot.ID:
		examine_requested.emit(_click, "Personal lockers for ore, bars and spare tools.")
		return
	if _desk == Shop.ID:
		examine_requested.emit(_click, "HOOT buys and sells ore, refined bars and Impact Alloy pickaxes.")
		return
	if _desk == Workbench.ID:
		examine_requested.emit(_click, "A fabrication bench. Fit a new pickaxe head from refined bars.")
		return
	if _desk:
		examine_requested.emit(_click, "An induction furnace. Two pieces of ore make one bar.")
		return
	var text := "The vein is empty." if _rock.is_depleted() else _rock.description
	examine_requested.emit(_click, text)

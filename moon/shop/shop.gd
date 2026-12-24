@tool
extends "res://moon/building.gd"

const Model := preload("res://moon/shop/shop_model.gd")
const Metal := preload("res://moon/refinery/metalwork.gd")
const COLONIST := preload("res://characters/colonist.glb")
const ID := 5
const TITLE := "HOOT & PYLE'S"
const MERCHANT := "HOOT"
const SELLER_Z := -1.76
const W := Model.HALF_WIDTH
const D := Model.HALF_DEPTH
const SHELL := AABB(Vector3(-W, 0, -D), Vector3(2 * W, 4.18, 2 * D))
const AWNING := AABB(Vector3(-2.94, 2.50, D), Vector3(5.88, 1.2, 0.92))
const COAT := {
	"01": "af522c", "02": "dd8a3b", "03": "71311e", "05": "273f42", "06": "183238",
	"11": "56bfa5", "13": "bd825e", "14": "986040", "15": "a49a84", "16": "dbd1b7", "17": "625d53",
}

var _counter: MeshInstance3D
var _tag: Label3D


func _ready() -> void:
	_build_shell(Model, SHELL, [AWNING])
	_entrance_sign(TITLE, Vector3(0, 3.15, 4.25), 0.0085)
	_lamp(Vector3(0, 2.20, 3.90), Model.MINT, 3.3, 1.3)
	_lamp(Vector3(0, 2.65, -0.34), Model.LAMP, 4.8, 2.3)
	_lamp(Vector3(1.55, 2.4, 1.5), Color("b8dff9"), 4.4, 1.3)
	_counter = _section("TradeCounter", Model.counter())
	_trader()


func _trader() -> void:
	var actor := COLONIST.instantiate() as Node3D
	actor.name = MERCHANT
	actor.position = Vector3(0, Model.DECK - 0.018, SELLER_Z)
	actor.rotation_degrees.y = 26
	add_child(actor)
	actor.get_node("Rig/Skeleton3D/LunarPick").hide()
	var coat := actor.get_node("Rig/Skeleton3D/Colonist") as MeshInstance3D
	for i in coat.mesh.get_surface_count():
		var material := coat.mesh.surface_get_material(i) as StandardMaterial3D
		var code := material.resource_name.left(2)
		if COAT.has(code):
			var dyed := material.duplicate() as StandardMaterial3D
			dyed.albedo_color = Color(COAT[code])
			coat.set_surface_override_material(i, dyed)
	var pose := actor.get_node("AnimationPlayer") as AnimationPlayer
	pose.play(&"RESET", 0, 0)
	pose.advance(0)
	# The shopkeeper wears a short-billed freight cap with a brass badge.
	var cap := Metal.new()
	cap.column(0, 0.01, 1.738, 1.84, 0.146, Model.TEAL, 0.122)
	cap.column(0, 0.01, 1.734, 1.76, 0.149, Model.DARK)
	cap.box(Vector3(0, 1.737, 0.133), Vector3(0.266, 0.021, 0.128), Model.DARK, 0.055)
	cap.box(Vector3(0, 1.792, 0.153), Vector3(0.063, 0.036, 0.012), Model.P.GOLD)
	var hat := _section("Cap", cap.finish(), false)
	hat.position = actor.position
	_tag = Label3D.new()
	_tag.text = MERCHANT
	_tag.font = FONT
	_tag.font_size = 56
	_tag.pixel_size = 0.0055
	_tag.outline_size = 9
	_tag.modulate = Color("ffdc88")
	_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tag.position = actor.position + Vector3.UP * 2.10
	_tag.hide()
	add_child(_tag)
	if not Engine.is_editor_hint():
		# Include his name and shoulders in the same target as the counter.
		var target := Metal.new()
		target.box(actor.position + Vector3.UP * 1.15, Vector3(0.91, 2.30, 0.60), Color.WHITE)
		var hit := TriangleMesh.new()
		hit.create_from_faces(_counter.mesh.get_faces() + target.finish().get_faces())
		_surfaces[_counter] = hit


func add_barriers(nav: Navigation) -> void:
	super(nav)
	_barrier(nav, Model.COUNTER)
	_barrier(nav, Rect2(-2.8, -3.09, 5.6, 0.67))


func update_view(pilot: Vector3, camera: Vector3) -> void:
	super(pilot, camera)
	_tag.visible = _inside


func stand(pilot_id := 0) -> Vector2:
	# Give the two test pilots different places along the counter.
	var offset := 0.0 if not pilot_id else (-0.85 if pilot_id % 2 else 0.85)
	return Vector2(position.x + offset, position.z + Model.COUNTER.end.y + 0.50)


func facing(from: Vector3) -> float:
	return atan2(position.x - from.x, position.z + SELLER_Z - from.z)


func _desk_at(part: MeshInstance3D, _point: Vector3) -> int:
	return ID if part == _counter and not _roof.visible else 0


func pick(origin: Vector3, ray: Vector3, world_hit: Dictionary) -> Dictionary:
	var hit := super(origin, ray, world_hit)
	if not hit.is_empty() and not _inside and AWNING.has_point(hit.position - position):
		hit["destination"] = position + Vector3(0, Model.DECK, D - 2.0)
	return hit

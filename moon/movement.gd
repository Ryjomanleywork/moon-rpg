extends Node3D
## Move to a clicked point on the moon or steer directly with WASD.

const Minimap := preload("res://moon/minimap.gd")
const Cargo := preload("res://pack/cargo.gd")
const MoonClient := preload("res://net/client.gd")
const Boulder := preload("res://moon/boulder.gd")
const CameraRig := preload("res://moon/camera_rig.gd")
const ClickMarker := preload("res://moon/click_marker.gd")
const MiningOrbit := preload("res://moon/mining_orbit.gd")
const SkillHUD := preload("res://moon/mining_hud.gd")
const RockNavigation := preload("res://moon/rock_navigation.gd")
const Refinery := preload("res://moon/refinery/refinery.gd")
const Workbench := preload("res://moon/workbench.gd")
const Depot := preload("res://moon/depot/depot.gd")
const StoragePanel := preload("res://moon/depot/storage_panel.gd")
const Shop := preload("res://moon/shop/shop.gd")
const TradePanel := preload("res://moon/shop/trade_panel.gd")
const RefinePanel := preload("res://moon/refinery/refine_panel.gd")
const FabricationPanel := preload("res://moon/refinery/fabrication_panel.gd")
const Pickaxe := preload("res://characters/pickaxe.gd")
const RockMenu := preload("res://moon/rock_menu.gd")
const OrePile := preload("res://moon/ore_pile.gd")
const OptionsMenu := preload("res://moon/options_menu.gd")
const SpacePack := preload("res://pack/space_pack.gd")
const SPEED := 3.0  # World units per second.
const STRIDE_LENGTH := 2.0  # Two steps per loop, measured in world units.
const TURN_RATE := deg_to_rad(900.0)
# In the relaxed Blender pose the torso faces 26 degrees left of local +Z.
const MODEL_YAW := deg_to_rad(26.0)
const BOOT_INSET := 0.018  # Rest the soles just below the terrain at the pivot.
const EDGE_MARGIN := 0.5  # Keep the colonist's boots inside the terrain.
# Right-hand pick tip relative to the boots at the Mine action's contact frame.
const STRIKE_HEIGHT := 1.20
const STRIKE_RIGHT := 0.22
const STRIKE_REACH := 1.0
const STRIKE_TIME := 53.0 / 60.0

var _play_area := preload("res://moon/surface.gd").BOUNDS.grow(-EDGE_MARGIN)
var _session: MoonClient
var _veins: Dictionary[int, Boulder] = {}
var _iron_chips := StandardMaterial3D.new()
var _navigation := RockNavigation.new()
var _click_mesh := TriangleMesh.new()
var _interactive_faces: Dictionary[int, Boulder] = {}
var _workbench_first_face: int
var _route := PackedVector2Array()
var _mining_target: Boulder
var _pickup_target: OrePile
var _desk := 0
var _ore_slot := -1
var _strike_pending := false
var _pickaxes: Dictionary
var _swing_speed := 1.0

@onready var _player: Node3D = $Colonist
@onready var _animation: AnimationPlayer = $Colonist/AnimationPlayer
@onready var _pickaxe: MeshInstance3D = $Colonist/Rig/Skeleton3D/LunarPick
@onready var _chips: CPUParticles3D = $RockChips
@onready var _orbit: MiningOrbit = $MiningOrbit
@onready var _mining_hud: SkillHUD = $MiningHUD
@onready var _refining_hud: SkillHUD = $RefiningHUD
@onready var _fabrication_hud: SkillHUD = $FabricationHUD
@onready var _panel: RefinePanel = $RefinePanel
@onready var _fabrication: FabricationPanel = $FabricationPanel
@onready var _rig: CameraRig = $CameraRig
@onready var _marker: ClickMarker = $ClickMarker
@onready var _menu: RockMenu = $RockMenu
@onready var _drops: Node3D = $DroppedOre
@onready var _ore_menu: OptionsMenu = $OreMenu
@onready var _pack: SpacePack = $SpacePack
@onready var _minimap: Minimap = $Minimap
@onready var _message: Label = $InspectionText
@onready var _message_timer: Timer = $InspectionText/Timer
@onready var _workbench: Workbench = $Workbench
@onready var _depot: Depot = $Depot
@onready var _storage: StoragePanel = $StoragePanel
@onready var _shop: Shop = $TradingPost
@onready var _trade: TradePanel = $TradePanel
@onready var _refinery: Refinery = $Refinery
@onready var _ground := TriangleMesh.new()
@onready var _facing := _player.rotation.y


func _ready() -> void:
	_iron_chips.albedo_color = Color("f06e3f")
	_iron_chips.emission_enabled = true
	_iron_chips.emission = Color("682313")
	# Pick the visible surface of each rock instead of the ground behind it.
	var faces: PackedVector3Array = $Surface.mesh.get_faces()
	faces.append_array(_refinery.deck_faces())
	faces.append_array(_depot.deck_faces())
	faces.append_array(_shop.deck_faces())
	_ground.create_from_faces(faces)
	$Surface.scatter_debris(_ground)
	for child in get_children():
		if child is Boulder:
			if child.has_vein():
				_veins[child.vein_id] = child
			var rock_faces: PackedVector3Array = child.transform * child.mesh.get_faces()
			_navigation.add_rock(rock_faces)
			if child.has_vein() or not child.description.is_empty():
				var first_face := faces.size() / 3
				for i in rock_faces.size() / 3:
					_interactive_faces[first_face + i] = child
			faces.append_array(rock_faces)
	$Outpost.build(_ground, _navigation)
	faces.append_array($Outpost.mesh.get_faces())
	_refinery.add_barriers(_navigation)
	_depot.add_barriers(_navigation)
	_shop.add_barriers(_navigation)
	_navigation.add_barrier(_workbench.bounds())
	_workbench_first_face = faces.size() / 3
	faces.append_array(_workbench.transform * _workbench.mesh.get_faces())
	_navigation.build()
	_click_mesh.create_from_faces(faces)
	_rig.right_clicked.connect(_open_options)
	_menu.walk_requested.connect(_walk_to)
	_menu.mine_requested.connect(_mine)
	_menu.refine_requested.connect(_use_desk)
	_menu.examine_requested.connect(_examine)
	_panel.chosen.connect(_begin_refining)
	_panel.dismissed.connect(_cancel_route)
	_panel.stopped.connect(_stop_batch)
	_fabrication.craft_requested.connect(_craft)
	_fabrication.dismissed.connect(_cancel_route)
	_storage.setup(_pack)
	_storage.requested.connect(_request_storage)
	_storage.message.connect(_show_message)
	_storage.dismissed.connect(_cancel_route)
	_trade.shipment.requested.connect(_request_shipment)
	_trade.requested.connect(_request_trade)
	_trade.message.connect(_show_message)
	_trade.examined.connect(_describe_item)
	_trade.dismissed.connect(_cancel_route)
	_pack.equip_requested.connect(_equip)
	_pack.ore_options_requested.connect(_open_ore_options)
	_pack.ore_drop_requested.connect(_drop_ore)
	_pack.ore_count_changed.connect(_refresh_ore_count)
	$OreMenu/Rows/Examine.pressed.connect(_examine_ore)
	$OreMenu/Rows/Equip.pressed.connect(_equip_selected)
	$OreMenu/Rows/Drop.pressed.connect(_drop_selected_ore.bind(false))
	$OreMenu/Rows/DropAll.pressed.connect(_drop_selected_ore.bind(true))
	_animation.add_animation_library(&"console", preload("res://characters/console.tres"))
	_animation.add_animation_library(&"run", preload("res://characters/sprint.tres"))
	_minimap.walk_requested.connect(_walk_to)
	_animation.mixer_applied.connect(_update_strike)
	_animation.animation_finished.connect(_finish_swing)
	_pickaxe.hide()

	# Use this frame's camera yaw, even while turning and walking together.
	process_priority = _rig.process_priority + 1
	_animation.process_priority = process_priority + 1
	_animation.play(&"RESET", 0.0, 0.0)
	_place_player(Vector2(_player.position.x, _player.position.z))
	_rig.position = _player.position
	_update_buildings()
	# Standalone game sessions connect automatically. Isolated scene tests can
	# still exercise the controls and animation without opening a real profile.
	if get_tree().current_scene == self:
		var args := OS.get_cmdline_user_args()
		var pilot := 2 if "--pilot=2" in args else 1
		if "--pair" in args:
			_arrange_window(pilot)
		_begin_online(pilot)


func _arrange_window(pilot: int) -> void:
	var screen := DisplayServer.screen_get_usable_rect()
	var width := mini(1280, screen.size.x / 2 - 12)
	var height := mini(screen.size.y - 60, roundi(width * 9.0 / 16.0))
	get_window().size = Vector2i(width, height)
	get_window().position = screen.get_center() + Vector2i(-width - 5 if pilot == 1 else 5, -height / 2)


func _begin_online(pilot: int, port := MoonClient.PORT) -> void:
	_session = MoonClient.new()
	add_child(_session)
	_session.received.connect(_on_message)
	_session.failed.connect(_connection_notice)
	_connection_notice("Connecting to the moon…")
	_session.begin(_player, _ground, pilot, port)


func _connection_notice(reason: String) -> void:
	set_process(false)
	set_process_unhandled_input(false)
	_rig.set_process_unhandled_input(false)
	_cancel_route()
	_mining_hud.clear()
	_refining_hud.clear()
	_fabrication_hud.clear()
	$JobTracker.hide()
	_pack.hide()
	_minimap.hide()
	_player.hide()
	_menu.hide()
	_ore_menu.hide()
	_message_timer.stop()
	_message.text = reason
	_message.show()


func _on_moon(point: Vector2) -> Vector2:
	return point.clamp(_play_area.position, _play_area.end)


func _restore_position(state: Dictionary) -> void:
	var target := _on_moon(Vector2(state.x, state.z))
	_place_player(_navigation.nearest_walkable(target))
	_player.rotation.y = state.yaw
	_facing = _player.rotation.y
	_rig.position = _player.position
	_update_buildings()


func _update_buildings() -> void:
	_refinery.update_view(_player.position, _rig.camera.global_position)
	_depot.update_view(_player.position, _rig.camera.global_position)
	_shop.update_view(_player.position, _rig.camera.global_position)


func _on_message(data: Dictionary) -> void:
	var pickup: bool = data.type in ["strike", "taken", "bar", "crafted"] or (data.type == "traded" and data.side == "buy")
	if data.has("storage"):
		_storage.sync(data.storage)
	if data.type == "stored" and data.side == "withdraw":
		pickup = true
	if data.has("market"):
		_trade.configure(data.market, _pack)
	if data.has("shipment"):
		_trade.set_shipment(data.shipment)
	if data.has("credits"):
		_pack.set_credits(int(data.credits))
	if data.has("stock"):
		_trade.update_stock(data.stock)
	if data.has("pickaxes"):
		_pickaxes = data.pickaxes
		_fabrication.configure(_pickaxes, _pack)
	if data.has("equipped"):
		var seconds: float = _pickaxes[data.equipped].seconds
		_swing_speed = _pickaxes.lunar_pickaxe.seconds / seconds
		Pickaxe.fit(_pickaxe, data.equipped)
		_pack.show_equipment(Cargo.ITEMS[data.equipped], seconds)
	if data.has("slots"):
		var selected_item := _pack.cargo.item_at(_ore_slot)
		if not _pack.apply_server_pack(data, pickup):
			_connection_notice("Could not load the Space Pack.")
			return
		# The last two pieces of ore can become a bar in the same slot.
		if _ore_menu.visible and selected_item != _pack.cargo.item_at(_ore_slot):
			_ore_menu.hide()
	if data.has("piles"):
		_sync_piles(data.piles)
	for state in data.get("veins", []):
		_sync_vein(state)
	if data.has("available"):
		_sync_vein(data)
	match data.type:
		"welcome":
			get_window().title = "Astro Void · Pilot %d" % _session.pilot_id
			_restore_position(data)
			_mining_hud.restore(data.mining)
			_refining_hud.restore(data.refining)
			_fabrication_hud.restore(data.fabrication)
			_panel.configure(data.recipes, data.bar_seconds, _pack.cargo)
			_pack.transfer_requested.connect(_request_transfer)
			_pack.view_changed.connect(_save_view)
			_message.hide()
			_player.show()
			_pack.show()
			_trade.shipment.refresh()
			_minimap.show()
			_rig.set_process_unhandled_input(true)
			set_process_unhandled_input(true)
			set_process(true)
		"correct":
			_cancel_route()
			_restore_position(data)
		"shipment":
			if data.shipment.status == "delivered":
				_show_message("Shipment delivered. HOOT paid %d credits." % data.shipment.reward)
			else:
				_show_message("Job accepted. Take the bars to HOOT.")
		"shipment_denied":
			if data.reason == "distance":
				_cancel_route()
				_show_message("Return to HOOT's counter.")
			elif data.reason == "materials":
				_show_message("Bring the required bars in your Space Pack.")
			else:
				_show_message("Check the latest shipment status.")
		"stored":
			var verb := "Deposited" if data.side == "deposit" else "Withdrew"
			_show_message("%s %d × %s." % [verb, data.amount, Cargo.ITEMS[data.item]])
		"storage_denied":
			_storage.finish()
			match data.reason:
				"distance":
					_cancel_route()
					_show_message("Return to the cargo depot.")
				"full": _show_message("Make room in your Space Pack or withdraw fewer tools.")
				_: _show_message("That cargo is no longer available.")
		"traded":
			_trade.finish()
			var verb := "Bought" if data.side == "buy" else "Sold"
			_show_message("%s %d × %s for %d credits." % [verb, data.amount, Cargo.ITEMS[data.item], data.total])
		"trade_denied":
			_trade.finish()
			match data.reason:
				"distance":
					_cancel_route()
					_show_message("Return to HOOT's counter.")
				"full": _show_message("Make room in your Space Pack.")
				"stock": _show_message("HOOT no longer has that many.")
				"credits": _show_message("You need more credits.")
				_: _show_message("That offer is no longer available.")
		"crafted":
			var before := _fabrication_hud.level
			_fabrication_hud.award(data.fabrication)
			_fabrication.finish()
			_pack.reveal_pickaxe()
			if _fabrication_hud.level > before:
				_show_message("Fabrication level %d! Impact Alloy pickaxe crafted." % _fabrication_hud.level)
			elif _pack.equipped == Cargo.IMPACT_PICK:
				_show_message("Impact Alloy pickaxe crafted. %d in your Space Pack." % _pack.ore_count(Cargo.IMPACT_PICK))
			else:
				_show_message("Click your new Impact Alloy pickaxe in the Space Pack to equip it.")
		"craft_denied":
			_fabrication.finish()
			match data.reason:
				"full": _show_message("Make room in your Space Pack for a pickaxe.")
				"materials": _show_message("You need more bars.")
				"level": _show_message("This pickaxe requires Mining level 3.")
				_:
					_cancel_route()
					_show_message("Return to the workbench.")
		"equipped":
			_show_message("Equipped %s." % Cargo.ITEMS[data.equipped])
		"equip_denied":
			_show_message("That pickaxe is no longer available in this slot.")
		"refining":
			if _desk and _panel.product == data.product:
				_animation.play(&"console/Refine", 0.16)
		"bar":
			_confirm_bar(data)
		"refine_stopped":
			if _desk and _desk not in [Workbench.ID, Shop.ID, Depot.ID]:
				_finish_batch()
				match data.reason:
					"ore": _show_message("You need two pieces of ore for another bar.")
					"full": _show_message("Make room in your Space Pack for a bar.")
					"level": _show_message("Meteoric iron requires Refining level 2.")
					_:
						_cancel_route()
						_show_message("Return to the furnace.")
		"strike":
			var before := _mining_hud.level
			_mining_hud.award(data.mining)
			_confirm_strike(data.available, _veins[int(data.get("vein", 1))].item)
			if before < 2 and _mining_hud.level >= 2:
				_show_message("Mining level 2! You can now mine meteoric iron.")
			elif before < 3 and _mining_hud.level >= 3:
				_show_message("Mining level 3! Craft an Impact Alloy pickaxe at the outdoor workbench.")
		"stop":
			_cancel_route()
			if data.has("required"):
				_show_message("You need Mining level %d to mine meteoric iron." % data.required)
		"full":
			if data.has("vein"):
				_cancel_route()
			_show_message("Your Space Pack is full.")
		"blocked":
			_show_message("There's no room to drop that here.")
		"dropped":
			_confirm_drop(int(data.amount), Cargo.ITEMS[data.item])
		"taken":
			_confirm_pickup(Cargo.ITEMS[data.item], int(data.amount))


func _sync_vein(state: Dictionary) -> void:
	var rock: Boulder = _veins.get(int(state.get("vein", 1)))
	if not rock:
		return
	rock.sync_availability(state.available)
	if not state.available and _mining_target == rock and _animation.current_animation != &"Mine":
		_cancel_route()
		_show_message("The vein is empty.")


func _request_transfer(source: int, destination: int, one: bool) -> void:
	_session.send({"type": "split" if one else "move_stack", "src": source, "dst": destination})


func _save_view(bay: int, folded: bool) -> void:
	_session.send({"type": "view", "bay": bay, "folded": folded})


func _sync_piles(piles: Array) -> void:
	var previous := {}
	for pile: OrePile in _drops.get_children():
		previous[pile.pile_id] = pile
	for state in piles:
		var id := int(state.id)
		var pile: OrePile = previous.get(id)
		if not pile:
			var hit := _ground.intersect_ray(Vector3(state.x, 5.0, state.z), Vector3.DOWN)
			if hit.is_empty():
				continue
			pile = OrePile.new()
			pile.pile_id = id
			pile.item = Cargo.ITEMS[state.item]
			pile.position = hit.position
			if pile.item in Cargo.PICKS:
				pile.lay_pickaxe(_pickaxe.mesh, hit.normal)
			_drops.add_child(pile)
		pile.amount = int(state.amount)
		previous.erase(id)
	for pile in previous.values():
		if _pickup_target == pile:
			_cancel_route()
		pile.free()


func _unhandled_input(event: InputEvent) -> void:
	# Even a tap between frames cancels the trip.
	if event is InputEventKey and event.pressed:
		if _desk and event.is_action_pressed(&"ui_cancel"):
			_cancel_route()
			get_viewport().set_input_as_handled()
		elif event.physical_keycode in [KEY_W, KEY_A, KEY_S, KEY_D]:
			_cancel_route()
		return
	if not event is InputEventMouseButton or not event.pressed:
		return
	if event.button_index != MOUSE_BUTTON_LEFT or event.alt_pressed or event.ctrl_pressed:
		return
	if event.button_mask & CameraRig.ORBIT_BUTTONS:
		return

	var hit := _pick(event.position)
	if _drops.get_child_count() > 0:
		var pile := _pick_ore(event.position, hit)
		if pile:
			_take_ore(event.position, pile)
			get_viewport().set_input_as_handled()
			return
	if hit.is_empty():
		return
	var rock: Boulder = _interactive_faces.get(hit.face_index)
	if hit.has("desk"):
		_use_desk(event.position, hit.desk)
	elif rock and rock.has_vein():
		_mine(event.position, rock)
	else:
		var goal: Vector3 = hit.get("destination", hit.position)
		_walk_to(event.position, Vector2(goal.x, goal.z))
	get_viewport().set_input_as_handled()


func _open_options(point: Vector2) -> void:
	var hit := _pick(point)
	if hit.is_empty():
		return
	var rock: Boulder = _interactive_faces.get(hit.face_index)
	if hit.has("desk"):
		_menu.open_desk(point, _desk_position(hit.desk), hit.desk)
	elif rock:
		_menu.open_at(point, Vector2(hit.position.x, hit.position.z), rock)


func _walk_to(point: Vector2, goal: Vector2) -> void:
	_cancel_route()
	var start := Vector2(_player.position.x, _player.position.z)
	_route = _navigation.path(start, _on_moon(goal))
	if not _route.is_empty():
		_marker.flash(point)


func _desk_position(desk: int) -> Vector2:
	if desk == Depot.ID:
		return _depot.stand(_session.pilot_id if _session else 0)
	if desk == Shop.ID:
		return _shop.stand(_session.pilot_id if _session else 0)
	return _workbench.stand() if desk == Workbench.ID else _refinery.desk_position(desk)


func _use_desk(point: Vector2, desk: int) -> void:
	if _desk != desk:
		_walk_to(point, _desk_position(desk))
		if not _route.is_empty():
			_desk = desk
	_marker.flash(point, ClickMarker.Kind.INTERACT)


func _request_shipment(action: String) -> void:
	if _session and _desk == Shop.ID and _route.is_empty():
		_session.send_position()
		_session.send({"type": "shipment", "action": action})


func _request_storage(side: String, key: String, amount: int, slot: int) -> void:
	if _session and _desk == Depot.ID and _route.is_empty():
		_session.send_position()
		_session.send({"type": "storage", "side": side, "item": key, "amount": amount, "slot": slot})


func _request_trade(side: String, item: String, amount: int, slot: int) -> void:
	if _session and _desk == Shop.ID and _route.is_empty():
		_session.send_position()
		var order := {"type": "trade", "side": side, "item": item, "amount": amount}
		if side == "sell":
			order.slot = slot
		_session.send(order)


func _craft(product: String) -> void:
	if _session and _desk == Workbench.ID and _route.is_empty():
		_session.send_position()
		_session.send({"type": "craft", "product": product})


func _equip_selected() -> void:
	_ore_menu.hide()
	_equip(_ore_slot)


func _equip(slot: int) -> void:
	var item := _pack.cargo.item_at(slot)
	if _session and item in Cargo.PICKS:
		if item == _pack.equipped:
			_show_message("%s already equipped." % item)
			return
		var key: String = Cargo.ITEMS.find_key(item)
		var required: int = _pickaxes[key].level
		if _mining_hud.level < required:
			_show_message("You need Mining level %d to equip this pickaxe." % required)
			return
		if _mining_target:
			_cancel_route()
		_session.send({"type": "equip", "slot": slot, "item": key})


func _begin_refining(product: String) -> void:
	if not _session or not _desk or not _panel.product.is_empty():
		return
	_session.send_position()
	_panel.begin(product)
	_session.send({"type": "refine", "desk": _desk, "product": product})


func _stop_batch() -> void:
	if _session and not _panel.product.is_empty():
		_session.send({"type": "stop"})
	_finish_batch()


func _finish_batch() -> void:
	if _animation.assigned_animation == &"console/Refine":
		_animation.play(&"RESET", 0.14, 0.0)
	if _desk and _desk not in [Workbench.ID, Shop.ID, Depot.ID]:
		_panel.show_recipes(_refining_hud.level)


func _confirm_bar(data: Dictionary) -> void:
	# A completed bar can arrive just after a click to leave. Keep its reward
	# without reopening the panel or interrupting the new route.
	var before := _refining_hud.level
	_refining_hud.award(data.refining)
	var bar: String = Cargo.ITEMS[data.product].to_lower()
	if before < 2 and _refining_hud.level >= 2:
		_show_message("Refining level 2! You can now cast meteoric iron bars.")
	elif data.reason == "full":
		_show_message("Bar complete. Your Space Pack is full.")
	elif data.reason == "ore":
		_show_message("You cast a %s. Not enough ore for another." % bar)
	else:
		_show_message("You cast a %s." % bar)
	if _desk and _panel.product == data.product:
		_panel.completed()
		if data.reason:
			_finish_batch()


func _mine(point: Vector2, rock: Boulder) -> void:
	if not rock.has_vein():
		return
	if rock.is_depleted():
		_show_message("The vein is empty.")
	elif _mining_hud.level < rock.required_level:
		_show_message("You need Mining level %d to mine %s." % [rock.required_level, rock.item.to_lower()])
	elif _mining_target != rock:
		_start_mining(rock)
	# Repeated clicks confirm the target without restarting a swing.
	_marker.flash(point, ClickMarker.Kind.INTERACT)


func _start_mining(rock: Boulder) -> void:
	if not _pack.can_store_ore(rock.item):
		_show_message("Your Space Pack is full.")
		return

	# Sample the ground on the near side. The player may still be on a
	# crater rim, far above the spot where the pick will actually strike.
	var forward := rock.position - _player.position
	forward.y = 0.0
	forward = forward.normalized()
	var right := forward.cross(Vector3.UP)
	var near_side := rock.position - forward * 2.0
	var floor_hit := _ground.intersect_ray(near_side + Vector3.UP * 5.0, Vector3.DOWN)
	if floor_hit.is_empty():
		return
	# Aim the pick at the sloping face, above the wider collision boundary.
	var origin: Vector3 = floor_hit.position + right * STRIKE_RIGHT
	origin.y += STRIKE_HEIGHT - BOOT_INSET
	var hit := _click_mesh.intersect_ray(origin, forward)
	if hit.is_empty() or _interactive_faces.get(hit.face_index) != rock:
		return
	var stand: Vector3 = hit.position - right * STRIKE_RIGHT - forward * STRIKE_REACH
	# At the crater rim the ground at the boots can differ from the estimate.
	# Sample it again so the pick meets the same face on an uphill swing.
	for attempt in 2:
		var floor_at_boots := _ground.intersect_ray(stand + Vector3.UP * 5.0, Vector3.DOWN)
		if floor_at_boots.is_empty():
			return
		var height: float = floor_at_boots.position.y + STRIKE_HEIGHT - BOOT_INSET
		if absf(height - origin.y) < 0.01:
			break
		origin.y = height
		hit = _click_mesh.intersect_ray(origin, forward)
		if hit.is_empty() or _interactive_faces.get(hit.face_index) != rock:
			return
		stand = hit.position - right * STRIKE_RIGHT - forward * STRIKE_REACH
	var start := Vector2(_player.position.x, _player.position.z)
	var goal := Vector2(stand.x, stand.z)
	if start.distance_to(goal) < 0.02:
		goal = start
	var path := _navigation.path(start, goal)
	if path.is_empty():
		return
	_cancel_route()
	_route = path
	_mining_target = rock
	_chips.material_override = _iron_chips if rock.item == Cargo.METEORIC_IRON else null
	_chips.position = hit.position - forward * 0.04
	_chips.direction = (Vector3.UP - forward).normalized()


func _update_strike() -> void:
	# The animation drives the ring. A connected game waits for confirmed hits.
	if not _mining_target or _animation.current_animation != &"Mine":
		return
	var elapsed := _animation.current_animation_position
	if not _session and _strike_pending and elapsed >= STRIKE_TIME:
		_strike_pending = false
		if not _pack.can_store_ore(_mining_target.item):
			_stop_mining()
			_show_message("Your Space Pack is full.")
			return
		if _mining_target.take_ore():
			_pack.store_ore(1, _mining_target.item)
			_confirm_strike(_mining_target.has_ore(), _mining_target.item)
	_orbit.update_swing(elapsed, STRIKE_TIME, _animation.current_animation_length,
			_mining_target.is_depleted())


func _confirm_strike(available: bool, item: StringName) -> void:
	_chips.restart()
	if available:
		_show_message("You collect a piece of %s." % item.to_lower())
	else:
		_show_message("You collect the last piece of %s. The vein is empty." % item.to_lower())


func _finish_swing(action: StringName) -> void:
	if action != &"Mine" or not _mining_target:
		return
	if _mining_target.has_ore():
		_strike_pending = true
		_animation.play(&"Mine", 0.0, _swing_speed)
	else:
		_stop_mining()


func _stop_mining() -> void:
	if _session and _mining_target:
		_session.send({"type": "stop"})
	_mining_target = null
	_strike_pending = false
	_orbit.hide()
	_mining_hud.finish()
	_pickaxe.hide()
	if _animation.assigned_animation == &"Mine":
		_animation.play(&"RESET", 0.10, 0.0)


func _examine(point: Vector2, description: String) -> void:
	# Reading a description doesn't change the current walk or facing.
	_marker.flash(point, ClickMarker.Kind.INTERACT)
	_show_message(description)


func _open_ore_options(point: Vector2, slot: int) -> void:
	_ore_slot = slot
	_refresh_ore_count()
	_ore_menu.present(point)


func _refresh_ore_count() -> void:
	_trade.shipment.refresh()
	if _trade.visible:
		_trade.refresh()
	if _fabrication.visible:
		_fabrication.refresh()
	if _panel.visible:
		_panel.refresh(_refining_hud.level)
	if _pack.cargo.count_at(_ore_slot) == 0:
		_ore_menu.hide()
		return
	var item := _pack.cargo.item_at(_ore_slot)
	var tool := item in Cargo.PICKS
	$OreMenu/Rows/Equip.visible = tool and item != _pack.equipped
	$OreMenu/Rows/Drop.visible = item != Cargo.LUNAR_PICK
	$OreMenu/Rows/Drop.text = "Drop" if tool else "Drop one"
	$OreMenu/Rows/DropAll.visible = not tool
	$OreMenu/Rows/Heading.text = item if tool else "%s × %d" % [item, _pack.cargo.count_at(_ore_slot)]


func _examine_ore() -> void:
	_ore_menu.hide()
	_describe_item(_pack.cargo.item_at(_ore_slot), _pack.cargo.count_at(_ore_slot))


func _describe_item(item: StringName, amount: int) -> void:
	match item:
		Cargo.LUNAR_PICK, Cargo.IMPACT_PICK:
			var stats: Dictionary = _pickaxes[Cargo.ITEMS.find_key(item)]
			_show_message("%s. Mining level %d. %s seconds per swing." % [item, stats.level, String.num(stats.seconds, 2)])
		Cargo.LUNAR_BAR: _show_message("Lunar bar × %d. A pale ingot stamped with a crescent." % amount)
		Cargo.IRON_BAR: _show_message("Meteoric iron bar × %d. Twin grooves mark the warm metal." % amount)
		Cargo.METEORIC_IRON: _show_message("Meteoric iron × %d. A dark metal flecked with rust." % amount)
		_: _show_message("Lunar ore × %d. Silver threads run through the blue crystals." % amount)


func _drop_selected_ore(whole_stack: bool) -> void:
	_ore_menu.hide()
	_drop_ore(_ore_slot, whole_stack)


func _drop_ore(slot: int, whole_stack := true) -> void:
	var item := _pack.cargo.item_at(slot)
	if item.is_empty() or item == Cargo.LUNAR_PICK:
		return
	var amount := _pack.cargo.count_at(slot) if whole_stack else 1
	# Aim just to the left of the boots in camera space. Try another side at a wall.
	var start := Vector2(_player.position.x, _player.position.z)
	var offset := Vector2(-0.78, 0.18).rotated(-_rig.rotation.y)
	for turn in [0, 2, -1, 1]:
		var goal := _on_moon(_navigation.slide(start, offset.rotated(turn * PI / 2.0)))
		if goal.distance_to(start) < 0.55 or _blocked_drop(goal, item):
			continue
		var ground := _ground.intersect_ray(Vector3(goal.x, 5.0, goal.y), Vector3.DOWN)
		if ground.is_empty():
			return
		if _session:
			_session.send_position()
			_session.send({"type": "drop", "slot": slot, "all": whole_stack, "x": goal.x, "z": goal.y})
		elif _pack.remove_ore(slot, amount):
			_place_ore(ground.position, amount, item, ground.normal)
			_confirm_drop(amount, item)
		return
	_show_message("There's no room to drop that here.")


func _blocked_drop(goal: Vector2, item: StringName) -> bool:
	for pile: OrePile in _drops.get_children():
		var can_merge := pile.item == item and item not in Cargo.PICKS
		if not can_merge and Vector2(pile.position.x, pile.position.z).distance_to(goal) < 0.55:
			return true
	return false


func _confirm_drop(amount: int, item: StringName) -> void:
	if item in Cargo.PICKS:
		_show_message("You drop an Impact Alloy pickaxe.")
	elif item in [Cargo.LUNAR_BAR, Cargo.IRON_BAR]:
		_show_message("You drop %d %s%s." % [amount, item.to_lower(), "" if amount == 1 else "s"])
	elif amount == 1:
		_show_message("You drop one piece of %s." % item.to_lower())
	else:
		_show_message("You drop %d pieces of %s." % [amount, item.to_lower()])


func _place_ore(point: Vector3, amount: int, item := Cargo.LUNAR_ORE, normal := Vector3.UP) -> void:
	for pile: OrePile in _drops.get_children():
		if item not in Cargo.PICKS and pile.item == item and pile.position.distance_to(point) < 0.45:
			pile.amount += amount
			return
	var pile := OrePile.new()
	pile.item = item
	pile.position = point
	pile.amount = amount
	if item in Cargo.PICKS:
		pile.lay_pickaxe(_pickaxe.mesh, normal)
	_drops.add_child(pile)


func _pick_ore(point: Vector2, hit: Dictionary) -> OrePile:
	# Stop at the first surface, or extend over the horizon for drops at the edge.
	var camera := get_viewport().get_camera_3d()
	var origin := to_local(camera.project_ray_origin(point))
	var surface: Vector3 = hit.position if not hit.is_empty() else to_local(camera.project_position(point, camera.far))
	var nearest: OrePile
	var distance := INF
	for pile: OrePile in _drops.get_children():
		var center := pile.position + OrePile.CENTER
		var closest := Geometry3D.get_closest_point_to_segment(center, origin, surface)
		var radius := 0.43 if pile.item in Cargo.PICKS else OrePile.RADIUS
		if closest.distance_to(center) < radius and origin.distance_to(center) < distance:
			nearest = pile
			distance = origin.distance_to(center)
	return nearest


func _take_ore(point: Vector2, pile: OrePile) -> void:
	if not _pack.can_store_ore(pile.item):
		_show_message("Your Space Pack is full.")
		return
	_cancel_route()
	_marker.flash(point, ClickMarker.Kind.INTERACT)
	if _player.position.distance_to(pile.position) <= 1.25:
		_collect(pile)
		return
	var start := Vector2(_player.position.x, _player.position.z)
	_route = _navigation.path(start, Vector2(pile.position.x, pile.position.z))
	if not _route.is_empty():
		_pickup_target = pile


func _collect(pile: OrePile) -> void:
	if _session:
		_session.send_position()
		_session.send({"type": "take", "id": pile.pile_id})
		return
	if _pack.store_ore(pile.amount, pile.item):
		_confirm_pickup(pile.item, pile.amount)
		pile.free()
	else:
		_show_message("Your Space Pack is full.")


func _confirm_pickup(item: StringName, amount: int) -> void:
	if item in Cargo.PICKS:
		_show_message("You pick up an Impact Alloy pickaxe.")
	else:
		_show_message("You pick up %s × %d." % [item.to_lower(), amount])


func _show_message(text: String) -> void:
	_message.text = text
	_message.show()
	_message_timer.start()


func _pick(point: Vector2) -> Dictionary:
	var camera := get_viewport().get_camera_3d()
	var origin := to_local(camera.project_ray_origin(point))
	var ray := global_basis.inverse() * camera.project_ray_normal(point)
	var hit := _refinery.pick(origin, ray, _click_mesh.intersect_ray(origin, ray))
	hit = _depot.pick(origin, ray, hit)
	hit = _shop.pick(origin, ray, hit)
	if not hit.is_empty() and hit.face_index >= _workbench_first_face:
		hit["desk"] = Workbench.ID
	return hit


func _cancel_route() -> void:
	if _route.is_empty() and not _mining_target and not _desk:
		return
	if _desk:
		_desk = 0
		_stop_batch()
		_panel.close()
		_fabrication.hide()
		if _storage.visible:
			_storage.close()
		if _trade.visible:
			_trade.close()
		_refining_hud.finish()
		_fabrication_hud.finish()
	_route.clear()
	_pickup_target = null
	_marker.clear()
	if _mining_target:
		_stop_mining()


func _begin_skill(tracker: SkillHUD) -> void:
	# Only one skill can use the space beside the minimap, even during a fade.
	for other: SkillHUD in [_mining_hud, _refining_hud, _fabrication_hud]:
		if other != tracker:
			other.clear()
	tracker.begin()


func _process(delta: float) -> void:
	var x := int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A))
	var z := int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W))
	var input := Vector2(x, z)
	var current := Vector2(_player.position.x, _player.position.z)
	var next_point := current
	var sprinting := _minimap.sprinting()
	var distance := SPEED * delta * (2.0 if sprinting else 1.0)
	if _session:
		_session.sprinting = sprinting
	if input != Vector2.ZERO:
		_cancel_route()
		var direction := input.normalized().rotated(-_rig.rotation.y)
		next_point = _on_moon(_navigation.slide(current, direction * distance))
	elif not _route.is_empty():
		next_point = _follow_route(current, distance)

	var motion := next_point - current
	var moving := not motion.is_zero_approx()
	if moving:
		_place_player(next_point)
		_facing = atan2(motion.x, motion.y) + MODEL_YAW
	if _pickup_target and _route.is_empty():
		_collect(_pickup_target)
		_pickup_target = null
	var at_rock := _mining_target != null and _route.is_empty()
	var at_desk := _desk != 0 and _route.is_empty()
	if at_desk:
		_facing = (_shop.facing(_player.position) if _desk == Shop.ID else PI) + MODEL_YAW
	if at_rock:
		var toward := _mining_target.position - _player.position
		_facing = atan2(toward.x, toward.z) + MODEL_YAW

	# Slow the stride to match the part of the input that slides along a face.
	_animation.speed_scale = 1.0
	if moving and input != Vector2.ZERO:
		_animation.speed_scale = minf(motion.length() / distance, 1.0)
	_update_walk(moving, sprinting)
	var yaw := rotate_toward(_player.rotation.y, _facing, TURN_RATE * delta)
	_player.rotation.y = wrapf(yaw, -PI, PI)
	if at_desk and not moving and not _panel.visible and not _fabrication.visible and not _trade.visible and not _storage.visible \
			and is_zero_approx(angle_difference(yaw, _facing)):
		if _desk == Shop.ID:
			if _trade.open():
				_ore_menu.hide()
				_menu.hide()
			else:
				_cancel_route()
				_show_message("HOOT is offline.")
		elif _desk == Depot.ID:
			_ore_menu.hide()
			_menu.hide()
			_storage.open()
		elif _desk == Workbench.ID:
			_begin_skill(_fabrication_hud)
			_fabrication.open(_mining_hud.level)
		else:
			_begin_skill(_refining_hud)
			_panel.show_recipes(_refining_hud.level)
	if at_rock and not moving and _animation.current_animation != &"Mine" \
			and is_zero_approx(angle_difference(yaw, _facing)):
		_pickaxe.show()
		_orbit.begin(_mining_target)
		_begin_skill(_mining_hud)
		_strike_pending = true
		_animation.play(&"Mine", 0.10, _swing_speed)
		if _session:
			_session.send_position()
			_session.send({"type": "mine", "vein": _mining_target.vein_id})

	# Keep the player centered horizontally and soften height changes at crater rims.
	_rig.position.x = _player.position.x
	_rig.position.z = _player.position.z
	_rig.position.y = lerpf(_rig.position.y, _player.position.y, 1.0 - exp(-12.0 * delta))
	_update_buildings()


func _follow_route(point: Vector2, remaining: float) -> Vector2:
	# Carry unused distance around corners so short segments don't slow the walk.
	while not _route.is_empty():
		var distance := point.distance_to(_route[0])
		if distance > remaining:
			return point.move_toward(_route[0], remaining)
		remaining -= distance
		point = _route[0]
		_route.remove_at(0)
	return point


func _update_walk(moving: bool, sprinting: bool) -> void:
	var current := _animation.current_animation
	if not moving:
		if current == &"Walk" or current == &"run/Sprint":
			_animation.play(&"RESET", 0.10, 0.0)
		return
	if sprinting:
		if current != &"run/Sprint":
			_animation.play(&"run/Sprint", 0.10)
	elif current != &"Walk":
		var duration := _animation.get_animation(&"Walk").length
		_animation.play(&"Walk", 0.10, SPEED * duration / STRIDE_LENGTH)
		# Start with the right boot planted, matching the relaxed stance.
		_animation.seek(0.65 * duration)


func _place_player(point: Vector2) -> void:
	# Sample the actual triangles, including the sloping crater rims.
	var hit := _ground.intersect_ray(Vector3(point.x, 5.0, point.y), Vector3.DOWN)
	if not hit.is_empty():
		_player.position = hit.position - Vector3.UP * BOOT_INSET

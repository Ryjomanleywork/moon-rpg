extends SceneTree
## Click through the actual storefront, NPC, context menu and trade screen.

const Moon := preload("res://moon/movement.gd")
const Cargo := Moon.Cargo

class Session extends "res://net/client.gd":
	var sent: Array[Dictionary] = []

	func send(packet: Dictionary) -> void:
		sent.append(packet)

	func send_position() -> void:
		pass

var _failures := 0
var _moon: Moon


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_moon = load("res://moon/moon.tscn").instantiate()
	root.add_child(_moon)
	var session := Session.new()
	_moon._session = session
	_moon.add_child(session)
	session.set_process(false)
	_moon.set_process(false)
	var trade := _moon._trade
	var shop := _moon._shop
	var pack := _moon._pack
	var camera := root.get_camera_3d()
	var slots := []
	var items := []
	slots.resize(Cargo.CAPACITY)
	slots.fill(0)
	items.resize(Cargo.CAPACITY)
	slots[2] = 1
	items[2] = "lunar_pickaxe"
	slots[28] = 1
	items[28] = "impact_pickaxe"
	slots[35] = 4
	items[35] = "lunar_ore"
	pack.show_equipment(Cargo.IMPACT_PICK, 1.25)
	pack._toggle()  # Trading temporarily unfolds a closed pack.
	_moon._pickaxes = {"impact_pickaxe": {"level": 3, "seconds": 1.25}}
	var stock := {"impact_pickaxe": 2, "lunar_ore": 12}
	_moon._on_message({"type": "pack", "credits": 0, "market": {
			"impact_pickaxe": {"buy": 125, "sell": 100}, "lunar_ore": {"buy": 5, "sell": 3}},
			"stock": stock, "slots": slots, "items": items, "primary": 28})
	await process_frame
	_check(shop._roof.get_node("Sign").text == "HOOT & PYLE'S", "Trading post has its own sign.")
	_check(shop._tag.text == "HOOT" and shop.has_node("HOOT"), "HOOT runs the trading post.")
	_check(shop.stand(1).distance_to(shop.stand(2)) > 1.0, "Two pilots can stand side by side.")
	_check(shop.stand().distance_to(Vector2(-38.0, -34.90)) < 0.01, "Counter agrees with server.")
	for height: float in [0.1, 1.0, 3.15]:
		_moon._restore_position({"x": shop.position.x + 4.15, "z": shop.position.z + 9.45, "yaw": 0.0})
		_check(shop._roof.visible, "Shop exterior is solid.")
		_click(camera.unproject_position(shop.position + Vector3(0, height, 4.24)))
		_walk()
		_check(shop._inside and not shop._roof.visible and not shop._walls[0].visible, "Walk into the shop.")
		_check(not trade.visible and shop._tag.visible, "Find the trader before trading.")
	var npc := shop.position + Vector3(0, 1.65, -1.76)
	for angle in [-50, 0, 50]:
		_moon._rig.rotation_degrees.y = angle
		_moon._process(0.016)
		_check(_moon._pick(camera.unproject_position(npc)).get("desk") == Moon.Shop.ID, "Trader is clickable.")
	_moon._rig.rotation_degrees.y = 0
	_moon._process(0.016)
	var point := camera.unproject_position(npc)
	_click(point, MOUSE_BUTTON_RIGHT)
	await process_frame
	var option := _moon._menu.get_node("Rows/Mine") as Button
	_check(_moon._menu.get_node("Rows/Heading").text == "HOOT", "Right-click names the trader.")
	_check(option.is_visible_in_tree() and option.text == "Trade", "Right-click offers Trade.")
	_click(option.get_global_rect().get_center())
	_check(not trade.visible and _moon._desk == Moon.Shop.ID, "Walk to the counter before opening trade.")
	_walk()
	_check(trade.visible and pack.visible and pack._case.visible and not session.sent, "Open both without trading.")
	_check(trade._amount == 0, "Check prices by default.")
	_press("buy_impact_pickaxe")
	_check(_moon._message.text.contains("125 credits") and session.sent.is_empty(), "Quote HOOT's unit price.")
	_click(_slot(2))
	_check(_moon._message.text.contains("starter") and session.sent.is_empty(), "Keep the starter.")
	_click(pack._tabs[1].get_global_rect().get_center())
	_click(_slot(28))
	_check(_moon._message.text.contains("100 credits") and session.sent.is_empty(), "Quote a spare in Bay B.")
	_click(_slot(28), MOUSE_BUTTON_RIGHT)
	await process_frame
	var menu := trade._menu
	_check(menu.visible and not _moon._ore_menu.visible and not pack._ghost.visible, "Sell instead of dropping.")
	_check(menu.get_node("Rows/Trade1").text == "Sell 1 Impact Alloy pickaxe", "Name the tool.")
	_click(menu.get_node("Rows/Examine").get_global_rect().get_center())
	_check(_moon._message.text.contains("1.25 seconds") and not menu.visible, "Examine without selling.")
	_click(_slot(28), MOUSE_BUTTON_RIGHT)
	await process_frame
	_click(menu.get_node("Rows/Trade1").get_global_rect().get_center())
	_check(session.sent.back() == {"type": "trade", "side": "sell", "item": "impact_pickaxe", "amount": 1, "slot": 28},
			"Sell the copy that was clicked.")
	_click(_slot(28))
	_check(session.sent.size() == 1 and trade._pending and pack.credits == 0, "Wait for the server.")
	slots[28] = 0
	items[28] = null
	stock.impact_pickaxe = 3
	_moon._on_message({"type": "traded", "side": "sell", "item": "impact_pickaxe", "amount": 1,
			"total": 100, "credits": 100, "stock": stock, "slots": slots, "items": items, "primary": 35})
	_check(pack.credits == 100 and pack.equipped == Cargo.IMPACT_PICK and pack.ore_count(Cargo.LUNAR_PICK) == 1,
			"Wallet updated, equipped and starter retained.")
	_check(not trade._pending and trade._amount == 0, "Right-click leaves Value selected.")
	_press("Quantity50")
	_click(_slot(35))
	_check(session.sent.back().amount == 4 and session.sent.back().side == "sell", "Limit sale to cargo.")
	_moon._on_message({"type": "trade_denied", "reason": "pack"})
	_press("Quantity5")
	_press("buy_lunar_ore")
	_check(session.sent.back().amount == 5 and session.sent.back().side == "buy", "One-click purchase.")
	_moon._on_message({"type": "trade_denied", "reason": "stock", "stock": {"lunar_ore": 0, "impact_pickaxe": 3}})
	var orders := session.sent.size()
	_press("buy_lunar_ore")
	_check(not trade._pending and session.sent.size() == orders and pack.credits == 100, "No order on sold-out stock.")
	_moon._on_message({"type": "stock", "stock": {"lunar_ore": 12, "impact_pickaxe": 3}})
	_click(trade.get_node("buy_lunar_ore").get_global_rect().get_center(), MOUSE_BUTTON_RIGHT)
	await process_frame
	_check(menu.visible and menu.get_node("Rows/Trade10").text == "Buy 10 Lunar ore", "Stock menu offers Buy.")
	_click(menu.get_node("Rows/Trade10").get_global_rect().get_center())
	_check(session.sent.back().amount == 10 and trade._amount == 5, "Buy 10 once without changing mode.")
	_moon._on_message({"type": "trade_denied", "reason": "credits"})
	_press("Value")
	_press("buy_lunar_ore")
	_check(_moon._message.text.contains("5 credits") and not trade._pending, "Return to Value.")
	_press("Quantity1")
	_press("Close")
	_walk()
	_check(not trade.visible and pack._quick.visible and not _moon._desk, "Close restores folded view.")
	_click(camera.unproject_position(npc))
	_walk()
	_check(trade.visible and trade._amount == 0, "Left-click reopens in Value mode.")
	var event := InputEventKey.new()
	event.keycode = KEY_ESCAPE
	event.pressed = true
	root.push_input(event, true)
	_walk()
	_check(not trade.visible and pack.visible and is_zero_approx(camera.v_offset), "Escape restores framing.")
	_click(camera.unproject_position(shop.position + Vector3(0, 0.08, 4.3)))
	_walk()
	_check(not shop._inside and shop._roof.visible and not shop._tag.visible, "Exit shop through the door.")
	quit(_failures)


func _walk() -> void:
	for i in 400:
		_moon._process(1.0 / 60)
		if _moon._route.is_empty():
			break
	for i in 40:
		_moon._process(1.0 / 60)


func _slot(index: int) -> Vector2:
	return _moon._pack.global_position + _moon._pack._slot_rect(index).get_center()


func _press(key: String) -> void:
	var b := _moon._trade.get_node(key) as Button
	_click(b.get_global_rect().get_center())


func _click(point: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.button_index = button
	for down in [true, false]:
		event.pressed = down
		event.button_mask = (1 << (button - 1)) if down else 0
		root.push_input(event, true)


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failures += 1
		push_error(message)

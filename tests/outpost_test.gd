extends SceneTree
## Walk through both outpost doors, exercise the real controls and replay server replies.

const Moon := preload("res://moon/movement.gd")
const Cargo := Moon.Cargo

class Session extends "res://net/client.gd":
	var sent: Array[Dictionary] = []

	func send(packet: Dictionary) -> void:
		sent.append(packet)

	func send_position() -> void:
		pass

var _moon: Moon
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_moon = load("res://moon/moon.tscn").instantiate()
	root.add_child(_moon)
	_moon.set_process(false)
	var session := Session.new()
	_moon.add_child(session)
	_moon._session = session
	session.set_process(false)
	var pack := _moon._pack
	var storage := _moon._storage
	var depot := _moon._depot
	var trade := _moon._trade
	var job := trade.shipment
	var camera := root.get_camera_3d()
	var slots := []
	var items := []
	slots.resize(Cargo.CAPACITY)
	slots.fill(0)
	items.resize(Cargo.CAPACITY)
	slots[0] = 6
	items[0] = "lunar_bar"
	slots[20] = 2
	items[20] = "meteoric_iron_bar"
	var shipment := {"status": "offered", "cost": {"lunar_bar": 4, "meteoric_iron_bar": 2}, "reward": 125}
	_moon._on_message({"type": "pack", "credits": 0, "market": {"lunar_bar": {"buy": 12, "sell": 8}},
			"stock": {"lunar_bar": 2}, "storage": {}, "shipment": shipment, "slots": slots,
			"items": items, "primary": 0})
	pack._toggle()
	await process_frame
	_check(depot.stand().distance_to(Vector2(-24.5, -37.9)) < 0.01, "Hatch lines up with server")
	_check(depot.stand(1).distance_to(depot.stand(2)) > 1.0, "Two pilots can use the hatch")
	_moon._restore_position({"x": -24.5, "z": -29.0, "yaw": 0.0})
	_click(camera.unproject_position(depot.position + Vector3(0, 3.25, 4.4)))
	_walk()
	_check(depot._inside and not depot._roof.visible, "Enter through the depot sign")
	var hatch := camera.unproject_position(depot.position + Vector3(0, 1.7, -1.1))
	_click(hatch, MOUSE_BUTTON_RIGHT)
	await process_frame
	var option := _moon._menu.get_node("Rows/Mine") as Button
	_check(option.is_visible_in_tree() and option.text == "Open storage", "Right-click locker action")
	_press(option)
	_walk()
	_check(storage.visible and pack._case.visible and not trade.visible, "Open personal storage")
	_press(storage.get_node("Quantity5"))
	_click(_slot(0))
	_check(session.sent == [{"type": "storage", "side": "deposit", "item": "lunar_bar", "amount": 5, "slot": 0}],
			"Clicking the pack deposits without selling")
	_click(_slot(0))
	_check(session.sent.size() == 1, "Wait for the server")
	slots[0] = 1
	_moon._on_message({"type": "stored", "side": "deposit", "item": "lunar_bar", "amount": 5,
			"storage": {"lunar_bar": 5}, "slots": slots, "items": items, "primary": 0})
	_click(storage.get_node("withdraw_lunar_bar").get_global_rect().get_center(), MOUSE_BUTTON_RIGHT)
	await process_frame
	_press(storage._menu.get_node("Rows/Move0"))
	_check(session.sent.size() == 2 and session.sent[-1].side == "withdraw" and session.sent[-1].amount == 5,
			"Right-click withdraw all")
	slots[0] = 6
	_moon._on_message({"type": "stored", "side": "withdraw", "item": "lunar_bar", "amount": 5,
			"storage": {}, "slots": slots, "items": items, "primary": 0})
	_press(pack._tabs[1])
	_click(_slot(20), MOUSE_BUTTON_RIGHT)
	await process_frame
	_check(storage._menu.visible and not trade._menu.visible, "Bay B uses the depot menu")
	_press(storage._menu.get_node("Rows/Cancel"))
	_press(storage._close)
	_check(not storage.visible and pack._quick.visible, "Restore the folded pack")
	_click(camera.unproject_position(depot.position + Vector3(0, 1.4, -1.25)))
	_walk()
	_check(storage.visible, "Left-click the hatch to reopen")
	_moon._walk_to(Vector2.ZERO, _moon._shop.stand())
	_walk()
	_check(not storage.visible and not depot._inside and _moon._shop._inside, "Walk around freight to HOOT")
	_click(camera.unproject_position(_moon._shop.position + Vector3(0, 1.65, -1.76)))
	_walk()
	_check(trade.visible and trade._jobs.is_visible_in_tree(), "HOOT offers Jobs in the trade panel")
	_press(trade._jobs)
	_check(job.is_visible_in_tree(), "Open job details")
	session.sent.clear()
	_click(_slot(20))
	_press(job._action)
	_press(job._action)
	_check(session.sent == [{"type": "shipment", "action": "accept"}], "Only one acceptance and no pack sale")
	shipment.status = "active"
	_moon._on_message({"type": "shipment", "shipment": shipment, "credits": 0, "slots": slots,
			"items": items, "primary": 0})
	_press(job._back)
	_check(job._tracker.visible and job._ready_to_deliver(), "Tracker counts both bays")
	slots[0] = 1
	_moon._on_message({"type": "pack", "slots": slots, "items": items, "primary": 0})
	_press(trade._jobs)
	_press(job._action)
	_check(job._action.disabled and session.sent.size() == 1, "Only carried bars count")
	slots[0] = 6
	_moon._on_message({"type": "pack", "slots": slots, "items": items, "primary": 0})
	_press(job._action)
	_check(session.sent.size() == 2 and session.sent[-1] == {"type": "shipment", "action": "deliver"},
			"Explicit handoff sends no client-chosen reward")
	shipment.status = "delivered"
	slots[0] = 2
	slots[20] = 0
	items[20] = null
	_moon._on_message({"type": "shipment", "shipment": shipment, "credits": 125, "slots": slots,
			"items": items, "primary": 0})
	_press(job._action)
	_check(pack.credits == 125 and not job.visible and not job._tracker.visible and session.sent.size() == 2,
			"Finish and return to trade without collecting twice")
	quit(_failures)


func _press(button: Button) -> void:
	_click(button.get_global_rect().get_center())


func _walk() -> void:
	for i in 900:
		_moon._process(1.0 / 60)
		if _moon._route.is_empty():
			break
	for i in 24:
		_moon._process(1.0 / 60)


func _slot(index: int) -> Vector2:
	return _moon._pack.global_position + _moon._pack._slot_rect(index).get_center()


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

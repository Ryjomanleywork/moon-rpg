extends SceneTree
## Run with godot --headless --script res://tests/space_pack_test.gd

const Cargo := preload("res://pack/cargo.gd")
const Moon := preload("res://moon/movement.gd")
const Boulder := preload("res://moon/boulder.gd")
var _moon: Moon
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_capacity()
	_moon = load("res://moon/moon.tscn").instantiate()
	var rock := _moon.get_node("Spire") as Boulder
	rock.ore_yield = Vector2i(3, 3)
	root.add_child(_moon)
	_moon.set_process(false)
	_moon._animation.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	await process_frame
	var pack := _moon._pack
	var cargo := pack.cargo
	var lid := pack.get_node("Case/Title") as Button
	var first := pack.get_node("Case/BayA") as Button
	var second := pack.get_node("Case/BayB") as Button
	var quick := pack.get_node("Quick") as Button
	var slot := pack.global_position + Vector2(35, 128)
	_check(cargo.used_slots() == 0 and first.button_pressed, "Start empty in Bay A.")
	_click(slot)
	_click(second.get_global_rect().get_center())
	_click(second.get_global_rect().get_center())
	_check(second.button_pressed and not first.button_pressed, "Exactly one bay stays selected.")
	_check(_moon._route.is_empty(), "Clicking a tab or slot never walks.")

	_click(root.get_camera_3d().unproject_position(rock.position + Vector3.UP))
	_advance(110)
	_check(cargo.used_slots() == 0, "No ore before the first hit.")
	var swing := _moon._animation.current_animation_position
	var face := root.get_camera_3d().unproject_position(rock.position + Vector3.UP * 1.4)
	_click(face)
	_check(_moon._marker.position == face.round() and _moon._animation.current_animation_position == swing,
			"Clicking again marks the new point without restarting the swing.")
	_advance(40)
	_check(cargo.item_at(20) == Cargo.LUNAR_ORE and cargo.item_at(0).is_empty(),
			"First pickup goes into the selected bay.")
	_click(first.get_global_rect().get_center())
	_advance(90)
	_check(cargo.count(Cargo.LUNAR_ORE) == 2 and cargo.used_slots() == 1,
			"Viewing the other bay preserves both mining and the original stack.")
	_click(lid.get_global_rect().get_center())
	_check(quick.visible and not lid.is_visible_in_tree(), "Clicking the lid folds the pack.")
	_advance(120)
	_check(cargo.count(Cargo.LUNAR_ORE) == 3 and cargo.used_slots() == 1,
			"Mining keeps stacking when folded.")
	_check(rock.is_depleted() and _moon._route.is_empty(), "Pack clicks leave the route alone.")
	_click(root.get_camera_3d().unproject_position(rock.position + Vector3.UP))
	_check(_moon._message.text == "The vein is empty." and _moon._mining_target == null
			and _moon._route.is_empty(), "Clicking an empty vein gives feedback without walking.")
	_click(quick.get_global_rect().get_center())
	_check(lid.is_visible_in_tree() and first.button_pressed, "Reopen in the last viewed bay.")
	_click(second.get_global_rect().get_center())
	_click(slot)
	_check(_moon._route.is_empty() and cargo.item_at(20) == Cargo.LUNAR_ORE,
			"Clicking an occupied slot leaves the player and stack alone.")

	# Godot decodes JSON numbers as floats. Preserve gaps and the receiving stack.
	var slots := []
	slots.resize(Cargo.CAPACITY)
	slots.fill(0.0)
	slots[7] = 2.0
	slots[39] = 1.0
	var state := {"slots": slots, "primary": 7.0, "bay": 1.0, "folded": true}
	_check(pack.apply_server_pack(state) and pack._quick.visible and pack._bay == 1,
			"Restore the folded pack and selected drawer.")
	_check(cargo.count_at(7) == 2 and cargo.count_at(39) == 1 and cargo.used_slots() == 2
			and pack._latest == 7, "Keep split stacks in their own slots.")
	slots[7] = 0.0
	_check(not pack.apply_server_pack(state) and cargo.count_at(7) == 2,
			"Reject an empty receiving slot without losing the current pack.")
	slots[7] = 2.5
	_check(not pack.apply_server_pack(state) and pack.ore_count() == 3,
			"Reject an invalid quantity before updating any slot.")

	# Supply test stacks to fill the final slot during a swing.
	var full := Cargo.new()
	for i in Cargo.CAPACITY - 1:
		full.add(StringName("Sample%d" % i), 0)
	pack.cargo = full
	rock._refill()
	_moon._mine(Vector2.ZERO, rock)
	_advance(20)
	full.add(&"Last sample", 1)
	_advance(80)
	_check(rock._ore_left == 3 and not _moon._orbit.visible and not _moon._pickaxe.visible,
			"A full pack stops mining without consuming ore.")
	_moon._mine(Vector2.ZERO, rock)
	_check(_moon._mining_target == null and _moon._message.text == "Your Space Pack is full.",
			"Block new trips when there is no room for ore.")
	quit(_failures)


func _test_capacity() -> void:
	var cargo := Cargo.new()
	for i in 20:
		cargo.add(StringName("Sample%d" % i), 1)
	_check(cargo.item_at(0).is_empty() and not cargo.item_at(39).is_empty(), "20 slots per bay.")
	cargo.add(Cargo.LUNAR_ORE, 1)
	_check(cargo.item_at(0) == Cargo.LUNAR_ORE, "Use the other drawer when one fills up.")
	for i in range(20, 39):
		cargo.add(StringName("Sample%d" % i), 0)
	_check(cargo.used_slots() == 40 and not cargo.add(&"Extra", 0), "Limit to 40 stacks.")
	_check(cargo.add(Cargo.LUNAR_ORE, 1) and cargo.count(Cargo.LUNAR_ORE) == 2,
			"An existing stack still accepts ore at full capacity.")


func _click(point: Vector2) -> void:
	var button := InputEventMouseButton.new()
	button.button_index = MOUSE_BUTTON_LEFT
	button.position = point
	for down in [true, false]:
		button.pressed = down
		button.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		root.push_input(button, true)


func _advance(frames: int) -> void:
	for i in frames:
		_moon._process(1.0 / 60.0)
		_moon._animation.advance(1.0 / 60.0)


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failures += 1
		push_error(message)

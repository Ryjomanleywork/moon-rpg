extends RefCounted
## One stack per item, shared by both drawers for this play session.

signal added(slot: int)

const LUNAR_ORE := &"Lunar ore"
const BAY_SIZE := 20
const CAPACITY := 2 * BAY_SIZE

var _slots: Array[StringName] = []
var _counts: Dictionary[StringName, int] = {}


func _init() -> void:
	_slots.resize(CAPACITY)


func item_at(slot: int) -> StringName:
	return _slots[slot]


func slot_of(item: StringName) -> int:
	return _slots.find(item)


func first_empty(bay: int) -> int:
	for slot in range(bay * BAY_SIZE, (bay + 1) * BAY_SIZE):
		if _slots[slot].is_empty():
			return slot
	return -1


func count(item: StringName) -> int:
	return _counts.get(item, 0)


func used_slots() -> int:
	return _counts.size()


func can_add(item: StringName) -> bool:
	return not item.is_empty() and (_counts.has(item) or used_slots() < CAPACITY)


func add(item: StringName, bay: int, amount := 1) -> bool:
	if amount <= 0 or not can_add(item) or bay not in [0, 1]:
		return false
	var slot := slot_of(item)
	if slot == -1:
		# Start in the selected bay and wrap to the other if it's full.
		slot = first_empty(bay)
		if slot == -1:
			slot = first_empty(1 - bay)
		_slots[slot] = item
	_counts[item] = count(item) + amount
	added.emit(slot)
	return true


func move_stack(source: int, destination: int) -> bool:
	if source < 0 or source >= CAPACITY or destination < 0 or destination >= CAPACITY:
		return false
	var item := item_at(source)
	if item.is_empty() or source == destination:
		return false
	# Counts stay with the item, including any pickups that arrived during the drag.
	_slots[source] = _slots[destination]
	_slots[destination] = item
	return true


func remove(item: StringName, amount: int) -> bool:
	if amount <= 0 or count(item) < amount:
		return false
	_counts[item] -= amount
	if _counts[item] == 0:
		_counts.erase(item)
		_slots[slot_of(item)] = &""
	return true

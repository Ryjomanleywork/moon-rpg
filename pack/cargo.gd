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


func count(item: StringName) -> int:
	return _counts.get(item, 0)


func used_slots() -> int:
	return _counts.size()


func can_add(item: StringName) -> bool:
	return not item.is_empty() and (_counts.has(item) or used_slots() < CAPACITY)


func add(item: StringName, bay: int) -> bool:
	if not can_add(item) or bay not in [0, 1]:
		return false
	var slot := _slots.find(item)
	if slot == -1:
		# Start in the selected bay and wrap to the other if it's full.
		slot = _slots.find(&"", bay * BAY_SIZE)
		if slot == -1:
			slot = _slots.find(&"")
		_slots[slot] = item
	_counts[item] = count(item) + 1
	added.emit(slot)
	return true

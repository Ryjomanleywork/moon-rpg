extends RefCounted
## Each slot holds an independent stack, including splits of the same item.

signal added(slot: int)

const LUNAR_ORE := &"Lunar ore"
const METEORIC_IRON := &"Meteoric iron"
const LUNAR_BAR := &"Lunar bar"
const IRON_BAR := &"Meteoric iron bar"
const LUNAR_PICK := &"Lunar pickaxe"
const IMPACT_PICK := &"Impact Alloy pickaxe"
const PICKS := [LUNAR_PICK, IMPACT_PICK]
const ITEMS := {
	"lunar_ore": LUNAR_ORE, "meteoric_iron": METEORIC_IRON,
	"lunar_bar": LUNAR_BAR, "meteoric_iron_bar": IRON_BAR,
	"lunar_pickaxe": LUNAR_PICK, "impact_pickaxe": IMPACT_PICK,
}
const BAY_SIZE := 20
const CAPACITY := 2 * BAY_SIZE

class Stack:
	var item: StringName
	var amount := 0

	func _init(kind: StringName) -> void:
		item = kind


var _slots: Array[Stack] = []


func _init() -> void:
	_slots.resize(CAPACITY)


func restore_slots(slots: Array, primary: int, items: Array = []) -> bool:
	if slots.size() != CAPACITY or primary < -1 or primary >= CAPACITY:
		return false
	if not items.is_empty() and items.size() != CAPACITY:
		return false
	# Validate the whole pack before replacing it. add() would merge split stacks.
	var restored: Array[Stack] = []
	for i in CAPACITY:
		var amount: Variant = slots[i]
		if not (amount is int or amount is float) or not is_finite(amount) \
				or amount < 0 or amount > 9007199254740991 or amount != floor(amount):
			return false
		if amount == 0:
			if not items.is_empty() and items[i] != null:
				return false
			restored.append(null)
			continue
		var item: StringName = LUNAR_ORE if items.is_empty() else ITEMS.get(items[i], &"")
		if item.is_empty() or (item in PICKS and amount != 1):
			return false
		var stack := Stack.new(item)
		stack.amount = int(amount)
		restored.append(stack)
	if primary == -1 and restored.count(null) != CAPACITY:
		return false
	if primary >= 0 and not restored[primary]:
		return false
	_slots = restored
	return true


func item_at(slot: int) -> StringName:
	if slot < 0 or slot >= CAPACITY or not _slots[slot]:
		return &""
	return _slots[slot].item


func count_at(slot: int) -> int:
	return 0 if item_at(slot).is_empty() else _slots[slot].amount


func slot_of(item: StringName) -> int:
	for i in CAPACITY:
		if item_at(i) == item:
			return i
	return -1


func first_empty(bay: int) -> int:
	for slot in range(bay * BAY_SIZE, (bay + 1) * BAY_SIZE):
		if not _slots[slot]:
			return slot
	return -1


func count(item: StringName) -> int:
	var total := 0
	for stack in _slots:
		if stack and stack.item == item:
			total += stack.amount
	return total


func used_slots() -> int:
	return CAPACITY - _slots.count(null)


func can_add(item: StringName) -> bool:
	if item in PICKS:
		return used_slots() < CAPACITY and (item != LUNAR_PICK or slot_of(item) < 0)
	return not item.is_empty() and (used_slots() < CAPACITY or slot_of(item) >= 0)


func add(item: StringName, bay: int, amount := 1, preferred := -1) -> bool:
	if amount <= 0 or (item in PICKS and amount != 1) or not can_add(item) or bay not in [0, 1]:
		return false
	# New ore keeps going to the original stack after a player splits pieces off.
	var slot := -1
	if item not in PICKS:
		slot = preferred if item_at(preferred) == item else slot_of(item)
	if slot == -1:
		slot = first_empty(bay)
		if slot == -1:
			slot = first_empty(1 - bay)
		_slots[slot] = Stack.new(item)
	_slots[slot].amount += amount
	added.emit(slot)
	return true


func move_stack(source: int, destination: int) -> bool:
	if count_at(source) == 0 or source == destination or destination < 0 or destination >= CAPACITY:
		return false
	if item_at(destination) == item_at(source):
		if item_at(source) in PICKS:
			return false
		_slots[destination].amount += count_at(source)
		_slots[source] = null
	else:
		var stack := _slots[source]
		_slots[source] = _slots[destination]
		_slots[destination] = stack
	return true


func place_one(source: int, destination: int) -> bool:
	if count_at(source) == 0 or source == destination or destination < 0 or destination >= CAPACITY:
		return false
	var item := item_at(source)
	if not _slots[destination]:
		_slots[destination] = Stack.new(item)
	elif item in PICKS or item_at(destination) != item:
		return false
	_slots[destination].amount += 1
	return remove_at(source, 1)


func remove_at(slot: int, amount: int) -> bool:
	if amount <= 0 or count_at(slot) < amount:
		return false
	_slots[slot].amount -= amount
	if _slots[slot].amount == 0:
		_slots[slot] = null
	return true

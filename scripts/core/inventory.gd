class_name Inventory
extends RefCounted
## Slot based inventory. Used for personal inventories and shared storages.
## Pure logic, no networking: the host owns the authoritative copies.

var size: int
var slots: Array = []
## Player bags: the first N slots are the hotbar. New stacks of ordinary items
## go to the bag part first; tools and weapons go to the hotbar first.
var reserved_front := 0

func _init(p_size: int = 24) -> void:
	size = p_size
	slots.resize(size)
	for i in size:
		slots[i] = {}

func count(id: String) -> int:
	var n := 0
	for s in slots:
		if s.get("id", "") == id:
			n += int(s.n)
	return n

func has_all(cost: Dictionary) -> bool:
	for k in cost:
		if count(k) < int(cost[k]):
			return false
	return true

## Adds items, returns how many did NOT fit.
func add(id: String, n: int) -> int:
	var stack := ItemDB.stack_size(id)
	for s in slots:
		if n <= 0:
			break
		if s.get("id", "") == id and int(s.n) < stack:
			var put := mini(n, stack - int(s.n))
			s.n = int(s.n) + put
			n -= put
	for i in _fill_order(id):
		if n <= 0:
			break
		if slots[i].is_empty():
			var put := mini(n, stack)
			slots[i] = {"id": id, "n": put}
			var dur := int(ItemDB.ITEMS.get(id, {}).get("dur", 0))
			if dur > 0:
				slots[i]["d"] = dur
			n -= put
	return n

## Puts a whole slot (keeps a tool's wear). Returns how many did NOT fit.
func add_slot(s: Dictionary) -> int:
	if not s.has("d"):
		return add(s.id, int(s.n))
	for i in _fill_order(s.id):
		if slots[i].is_empty():
			slots[i] = s.duplicate()
			return 0
	return int(s.n)

## Wears the first (or the given) slot holding `id`. Returns true when it broke.
func wear(id: String, amount := 1, slot_i := -1) -> bool:
	var idx := slot_i
	if idx < 0 or idx >= size or slots[idx].get("id", "") != id:
		idx = -1
		for i in size:
			if slots[i].get("id", "") == id and slots[i].has("d"):
				idx = i
				break
	if idx < 0:
		return false
	var s: Dictionary = slots[idx]
	s.d = int(s.d) - amount
	if int(s.d) <= 0:
		slots[idx] = {}
		return true
	return false

## Wear fraction 0..1 of a slot (1 = new); -1 when it does not wear.
func condition(i: int) -> float:
	var s: Dictionary = slots[i]
	if not s.has("d"):
		return -1.0
	return clampf(float(s.d) / float(ItemDB.ITEMS.get(s.id, {}).get("dur", 1)), 0.0, 1.0)

func _fill_order(id: String) -> Array:
	var order := range(size)
	if reserved_front <= 0 or reserved_front >= size:
		return order
	var it: Dictionary = ItemDB.ITEMS.get(id, {})
	if it.has("tool") or it.has("weapon"):
		return order
	return range(reserved_front, size) + range(0, reserved_front)

## Removes n items if available. Returns false (and changes nothing) otherwise.
func remove(id: String, n: int) -> bool:
	if count(id) < n:
		return false
	for i in range(size - 1, -1, -1):
		if n <= 0:
			break
		var s: Dictionary = slots[i]
		if s.get("id", "") == id:
			var take := mini(n, int(s.n))
			s.n = int(s.n) - take
			n -= take
			if int(s.n) <= 0:
				slots[i] = {}
	return true

func remove_all(cost: Dictionary) -> bool:
	if not has_all(cost):
		return false
	for k in cost:
		remove(k, int(cost[k]))
	return true

func can_fit(id: String, n: int) -> bool:
	var stack := ItemDB.stack_size(id)
	var room := 0
	for s in slots:
		if s.is_empty():
			room += stack
		elif s.id == id:
			room += stack - int(s.n)
	return room >= n

func to_array() -> Array:
	return slots.duplicate(true)

func from_array(a: Array) -> void:
	for i in size:
		slots[i] = (a[i] as Dictionary).duplicate() if i < a.size() and a[i] is Dictionary else {}

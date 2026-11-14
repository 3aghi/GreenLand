# STATUS: DONE
# PHASE: 0
# DEPENDS:
# SPEC: Static helpers over an inventory Dictionary {item_id: count}. All inventory changes in the
#   simulation go through these functions so rules (limits, weight, slots) can be added later in
#   one place. The phase-1 InventorySystem may extend these but must keep these signatures.
class_name InventoryOps
extends RefCounted

static func count(inv: Dictionary, item_id: String) -> int:
	return int(inv.get(item_id, 0))

static func add(inv: Dictionary, item_id: String, n: int) -> void:
	if n <= 0 or item_id == "":
		return
	inv[item_id] = count(inv, item_id) + n

static func remove(inv: Dictionary, item_id: String, n: int) -> bool:
	if n <= 0:
		return true
	var have := count(inv, item_id)
	if have < n:
		return false
	if have == n:
		inv.erase(item_id)
	else:
		inv[item_id] = have - n
	return true

static func has_all(inv: Dictionary, cost: Dictionary) -> bool:
	for id in cost:
		if count(inv, str(id)) < int(cost[id]):
			return false
	return true

## Removes every item in cost, or nothing at all. Returns true when removed.
static func take_all(inv: Dictionary, cost: Dictionary) -> bool:
	if not has_all(inv, cost):
		return false
	for id in cost:
		remove(inv, str(id), int(cost[id]))
	return true

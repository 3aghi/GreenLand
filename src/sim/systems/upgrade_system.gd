# STATUS: DONE
# PHASE: 7
# DEPENDS: sim/systems/equipment_system.gd
# SPEC: Anvil tempering. An equipped weapon/armour piece can be tempered up to MAX_LEVEL at a nearby anvil: each level adds
#   BONUS_PER_LEVEL of the item's base damage/armour. Levels are remembered per item id (so swapping back keeps them).
#   Levels 1-3 always succeed; later levels can fail (materials are lost, the level never drops).
class_name UpgradeSystem
extends SimSystem

const MAX_LEVEL := 6
const BONUS_PER_LEVEL := 0.10
const ANVIL_REACH := 5.0
const SLOTS := ["weapon", "head", "chest", "legs", "feet"]
## cost[level-1] = {item: n}; chance[level-1] = success probability.
const COSTS := [
	{"coin": 20, "iron_ingot": 2}, {"coin": 40, "iron_ingot": 4}, {"coin": 80, "steel_ingot": 2},
	{"coin": 150, "steel_ingot": 4}, {"coin": 300, "gold_ingot": 3}, {"coin": 600, "mythril_ingot": 3}]
const CHANCE := [1.0, 1.0, 1.0, 0.8, 0.6, 0.4]

func setup(sim: Simulation) -> void:
	sim.register_command(Ids.CMD_UPGRADE_ITEM, _cmd_upgrade)

static func level_of(player: Dictionary, item_id: String) -> int:
	return int(player.get("upgrades", {}).get(item_id, 0))

static func near_anvil(sim: Simulation, player: Dictionary) -> bool:
	var pos: Vector3 = player.get("pos", Vector3.ZERO)
	for sid in sim.world.structures:
		var st: Dictionary = sim.world.structures[sid]
		if str(st.get("building_id", "")) != "anvil": continue
		var sp: Vector3 = st.get("pos", Vector3.ZERO)
		if Vector2(sp.x - pos.x, sp.z - pos.z).length() <= ANVIL_REACH: return true
	return false

## Cost of the next level of an item, empty when already maxed.
static func next_cost(level: int) -> Dictionary:
	return {} if level >= MAX_LEVEL else COSTS[level]

func _cmd_upgrade(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var slot := str(cmd.get("slot", ""))
	var player: Dictionary = sim.world.players[pid]
	var equip: Dictionary = player.get("equip", {})
	if not slot in SLOTS or not equip.has(slot): return Simulation.fail("empty_slot")
	if not near_anvil(sim, player): return Simulation.fail("need_anvil")
	var item_id := str(equip[slot])
	var level := level_of(player, item_id)
	if level >= MAX_LEVEL: return Simulation.fail("max_level")
	var cost: Dictionary = next_cost(level)
	for k in cost:
		if InventoryOps.count(player["inv"], str(k)) < int(cost[k]): return Simulation.fail("missing_materials")
	for k in cost: InventoryOps.remove(player["inv"], str(k), int(cost[k]))
	var success := sim.rng.randf() < float(CHANCE[level])
	if success:
		var ups: Dictionary = player.get("upgrades", {})
		ups[item_id] = level + 1
		player["upgrades"] = ups
	sim.emit_event({"type": Ids.EVT_EQUIPMENT, "player": pid, "equip": equip.duplicate(true), "affixes": player.get("affixes", {}).duplicate(true),
		"upgrades": player.get("upgrades", {}).duplicate(true), "stats": EquipmentSystem.stats_of(sim, pid), "to": pid})
	sim.emit_event({"type": Ids.EVT_INVENTORY, "player": pid, "inv": player["inv"].duplicate(true), "hotbar": player.get("hotbar", []).duplicate(true), "to": pid})
	sim.emit_event({"type": "EVT_ANVIL_RESULT", "player": pid, "success": success, "level": level + (1 if success else 0), "to": pid})
	return Simulation.ok({"success": success, "level": level + (1 if success else 0)})

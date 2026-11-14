# STATUS: DONE
# PHASE: 3
# DEPENDS: sim/systems/equipment_system.gd
# SPEC: Adds rarity-scaled elemental affixes to equipped items using enchant stones.
class_name EnchantSystem
extends SimSystem

const AFFIXES := ["fire", "frost", "storm", "ancient"]

func setup(sim: Simulation) -> void:
	sim.register_command(Ids.CMD_ENCHANT, _cmd_enchant)

func _cmd_enchant(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var slot := str(cmd.get("item_slot", ""))
	var player: Dictionary = sim.world.players[pid]
	var equipped: Dictionary = player.get("equip", {})
	if not equipped.has(slot): return Simulation.fail("empty_slot")
	var stone_id := str(cmd.get("stone_id", "enchant_stone"))
	if stone_id != "enchant_stone" or not InventoryOps.remove(player["inv"], stone_id, 1): return Simulation.fail("need_enchant_stone")
	var affixes: Dictionary = player.get("affixes", {})
	var item_id := str(equipped[slot])
	var rarity := str(sim.data.get_def("items", item_id).get("rarity", "common"))
	var multiplier := float(sim.data.get_def("rarity", rarity).get("stat_multiplier", 1.0))
	var affix: String = AFFIXES[sim.rng.randi_range(0, AFFIXES.size() - 1)]
	affixes[slot] = {"id": affix, "power": multiplier}
	player["affixes"] = affixes
	sim.emit_event({"type": Ids.EVT_EQUIPMENT, "player": pid, "equip": equipped.duplicate(true), "affixes": affixes.duplicate(true), "stats": EquipmentSystem.stats_of(sim, pid), "to": pid})
	sim.emit_event({"type": Ids.EVT_INVENTORY, "player": pid, "inv": player["inv"].duplicate(true), "hotbar": player.get("hotbar", []).duplicate(true), "to": pid})
	return Simulation.ok()

# STATUS: DONE
# PHASE: 2
# DEPENDS: sim/systems/inventory_system.gd
# SPEC: Authoritative equipment slots and aggregated combat/defence/warmth statistics.
# API: setup(sim); static func stats_of(sim, pid) -> Dictionary; CMD_SHOW_ARMOR {value} toggles the visible armour (EVT_LOOK, public)
class_name EquipmentSystem
extends SimSystem

func setup(sim: Simulation) -> void:
	sim.register_command(Ids.CMD_EQUIP, _cmd_equip)
	sim.register_command(Ids.CMD_UNEQUIP, _cmd_unequip)
	sim.register_command(Ids.CMD_SHOW_ARMOR, _cmd_show_armor)

func _cmd_equip(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var item_id := str(cmd.get("item_id", ""))
	var def := sim.data.get_def("items", item_id)
	if def.is_empty(): return Simulation.fail("unknown_item")
	var slot := str(cmd.get("slot", def.get("slot", "")))
	if slot.is_empty() or str(def.get("slot", "")) != slot: return Simulation.fail("wrong_slot")
	var player: Dictionary = sim.world.players[pid]
	if InventoryOps.count(player["inv"], item_id) < 1: return Simulation.fail("missing_item")
	var equip: Dictionary = player.get("equip", {})
	var previous := str(equip.get(slot, ""))
	if not previous.is_empty(): InventoryOps.add(player["inv"], previous, 1)
	InventoryOps.remove(player["inv"], item_id, 1)
	equip[slot] = item_id
	player["equip"] = equip
	_clear_affix(player, slot)
	_emit(sim, pid, player)
	return Simulation.ok()

func _cmd_unequip(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var slot := str(cmd.get("slot", ""))
	var player: Dictionary = sim.world.players[pid]
	var equip: Dictionary = player.get("equip", {})
	if not equip.has(slot): return Simulation.fail("empty_slot")
	InventoryOps.add(player["inv"], str(equip[slot]), 1)
	equip.erase(slot)
	_clear_affix(player, slot)
	_emit(sim, pid, player)
	return Simulation.ok()

## An enchant belongs to the item it was applied to: it is lost when the slot's item changes.
static func _clear_affix(player: Dictionary, slot: String) -> void:
	var affixes: Dictionary = player.get("affixes", {})
	if affixes.has(slot): affixes.erase(slot)

func _cmd_show_armor(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var player: Dictionary = sim.world.players[pid]
	player["show_armor"] = bool(cmd.get("value", true))
	_emit_look(sim, pid, player)
	return Simulation.ok()

static func _emit_look(sim: Simulation, pid: String, player: Dictionary) -> void:
	sim.emit_event({"type": Ids.EVT_LOOK, "player": pid, "equip": player.get("equip", {}).duplicate(true), "show_armor": bool(player.get("show_armor", true))})

static func stats_of(sim: Simulation, pid: String) -> Dictionary:
	var player: Dictionary = sim.world.players.get(pid, {})
	var result := {"damage": 2.0, "armor": 0.0, "warmth": 0.0, "reach": 2.0, "speed": 1.0}
	for slot in player.get("equip", {}):
		var item_id := str(player["equip"][slot])
		var def := sim.data.get_def("items", item_id)
		var rarity := str(def.get("rarity", "common"))
		var multiplier := float(sim.data.get_def("rarity", rarity).get("stat_multiplier", 1.0))
		var temper := 1.0 + UpgradeSystem.BONUS_PER_LEVEL * UpgradeSystem.level_of(player, item_id)
		result["damage"] = float(result.damage) + float(def.get("damage", 0.0)) * multiplier * temper
		result["armor"] = float(result.armor) + float(def.get("armor", 0.0)) * multiplier * temper
		result["warmth"] = float(result.warmth) + float(def.get("warmth", 0.0)) * multiplier
		if slot == "weapon":
			result["reach"] = float(def.get("reach", ranged_default_reach(def) if bool(def.get("ranged", false)) else result.reach))
			result["speed"] = float(def.get("speed", result.speed))
	var affixes: Dictionary = player.get("affixes", {})
	for slot in affixes:
		if not player.get("equip", {}).has(slot): continue
		var affix: Dictionary = affixes[slot]
		var power := float(affix.get("power", 1.0))
		if slot == "weapon": result["damage"] = float(result.damage) + 3.0 * power
		if slot in ["head", "chest", "legs", "feet"]: result["armor"] = float(result.armor) + power
	return result

func _emit(sim: Simulation, pid: String, player: Dictionary) -> void:
	_emit_look(sim, pid, player)
	sim.emit_event({"type": Ids.EVT_EQUIPMENT, "player": pid, "equip": player["equip"].duplicate(true), "dur": player.get("dur", {}).duplicate(true), "affixes": player.get("affixes", {}).duplicate(true), "upgrades": player.get("upgrades", {}).duplicate(true), "stats": stats_of(sim, pid), "to": pid})
	sim.emit_event({"type": Ids.EVT_INVENTORY, "player": pid, "inv": player["inv"].duplicate(true), "hotbar": player.get("hotbar", []).duplicate(true), "to": pid})

## Bows / crossbows without an explicit `reach` used to inherit the 2 m fist reach (they could only "shoot" point blank).
static func ranged_default_reach(def: Dictionary) -> float:
	match str(def.get("ammo_class", "")):
		"arrow": return 16.0 + float(def.get("ammo_tier", 1)) * 0.5
		"bolt": return 20.0
		"sniper": return 26.0
		_: return 14.0

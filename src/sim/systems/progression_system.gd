# STATUS: DONE
# PHASE: 6
# DEPENDS: sim/simulation.gd, sim/inventory_ops.gd, data/progression.json
# SPEC: Player-level progression and the "survival loop glue":
#   - starter kit + equipped tool/weapon for NEW players (without it nobody could chop the first tree:
#     axes need wood, trees need an axe),
#   - cumulative XP -> character level (+max HP, +damage), EVT_LEVEL_UP / EVT_XP,
#   - hotbar auto-fill (tools, weapons, food, consumables) and clean-up,
#   - durability wear/break/repair for equipped items.
# API:
#   static func init_new_player(sim, p) -> void
#   static func level_for_xp(data_table: Dictionary, total_xp: int) -> int
#   static func xp_for_level(levels: Dictionary, level: int) -> int       # xp needed to go from `level` to level+1
#   static func wear(sim, pid, slot, amount := 1) -> void                   # reduces durability, breaks at 0
#   static func durability_of(sim, player, item_id) -> float
#   static func crit_roll(sim, player) -> bool ; static func damage_bonus(sim, player) -> float
# COMMANDS: repair {slot} (consumes the repair kit item from data/progression.json)
class_name ProgressionSystem
extends SimSystem

const CHECK_EVERY_TICKS := 10

func setup(sim: Simulation) -> void:
	sim.register_command(Ids.CMD_REPAIR, _cmd_repair)

func tick(sim: Simulation, _dt: float) -> void:
	if sim.world.tick % CHECK_EVERY_TICKS != 0: return
	for pid in sim.world.players:
		var p: Dictionary = sim.world.players[pid]
		_update_level(sim, str(pid), p)
		if _fill_hotbar(sim, p):
			sim.emit_event({"type": Ids.EVT_INVENTORY, "player": str(pid), "inv": p["inv"].duplicate(true), "hotbar": p["hotbar"].duplicate(true), "to": str(pid)})

# ---- new player ----------------------------------------------------------------

static func init_new_player(sim: Simulation, p: Dictionary) -> void:
	var starter: Dictionary = sim.data.get_def("progression", "starter")
	var kit: Dictionary = starter.get("kit", {})
	for item_id in kit: InventoryOps.add(p["inv"], str(item_id), int(kit[item_id]))
	p["canteen"] = InventorySystem.canteen_cap(sim, p)   # the starter waterskin begins full
	var equip_def: Dictionary = starter.get("equip", {})
	var equip: Dictionary = {}
	for slot in equip_def:
		var item_id := str(equip_def[slot])
		if InventoryOps.remove(p["inv"], item_id, 1): equip[str(slot)] = item_id
	p["equip"] = equip
	p["dur"] = {}
	p["hotbar"] = []
	_fill_hotbar(sim, p)

# ---- levels ----------------------------------------------------------------------

static func xp_for_level(levels: Dictionary, level: int) -> int:
	return int(round(float(levels.get("xp_base", 100)) * pow(float(levels.get("xp_growth", 1.22)), float(maxi(0, level - 1)))))

static func level_for_xp(sim_data_levels: Dictionary, total_xp: int) -> int:
	var level := 1
	var remaining := total_xp
	var max_level := int(sim_data_levels.get("max_level", 60))
	while level < max_level:
		var need := xp_for_level(sim_data_levels, level)
		if remaining < need: break
		remaining -= need
		level += 1
	return level

## {level, into, need} for the HUD experience bar.
static func level_progress(levels: Dictionary, total_xp: int) -> Dictionary:
	var level := 1
	var remaining := total_xp
	var max_level := int(levels.get("max_level", 60))
	while level < max_level:
		var need := xp_for_level(levels, level)
		if remaining < need: return {"level": level, "into": remaining, "need": need}
		remaining -= need
		level += 1
	return {"level": level, "into": 0, "need": 1}

func _update_level(sim: Simulation, pid: String, p: Dictionary) -> void:
	var levels: Dictionary = sim.data.get_def("progression", "levels")
	var new_level := level_for_xp(levels, int(p.get("xp", 0)))
	var old_level := int(p.get("level", 1))
	if new_level == old_level and p.has("max_hp"): return
	p["level"] = new_level
	p["max_hp"] = Rules.max_hp(new_level) + elixir_hp(p)
	if new_level > old_level:
		p["hp"] = p["max_hp"]
		sim.emit_event({"type": Ids.EVT_LEVEL_UP, "player": pid, "level": new_level, "to": pid})
		# Milestone unlock feedback (Utopia Origin style)
		var unlocks: Dictionary = sim.data.table("progression").get("unlocks", {})
		for lv in range(old_level + 1, new_level + 1):
			var entry = unlocks.get(str(lv), {})
			if typeof(entry) == TYPE_DICTIONARY and entry.has("toast"):
				sim.emit_event({"type": "toast", "player": pid, "text": "toast.unlock_%d" % lv, "args": [], "to": pid})
	sim.emit_event({"type": Ids.EVT_XP, "player": pid, "xp": int(p.get("xp", 0)), "level": new_level, "max_hp": p["max_hp"], "skills": p.get("skills", {}).duplicate(true), "skill_xp": p.get("skill_xp", {}).duplicate(true), "to": pid})

static func damage_bonus(sim: Simulation, player: Dictionary) -> float:
	var levels: Dictionary = sim.data.get_def("progression", "levels")
	return (1.0 + float(levels.get("damage_per_level", 0.03)) * float(int(player.get("level", 1)) - 1)) * (1.0 + ELIXIR_MIGHT_PCT * float(elixir_count(player, "might")))

## Permanent attribute elixirs (Utopia "internal elixir" idea): each absorbed bottle is a lasting bonus, capped per stat.
const ELIXIR_VIGOR_HP := 10.0
const ELIXIR_MIGHT_PCT := 0.04

static func elixir_count(player: Dictionary, stat: String) -> int:
	return int((player.get("elixirs", {}) as Dictionary).get(stat, 0))

static func elixir_hp(player: Dictionary) -> float:
	return ELIXIR_VIGOR_HP * float(elixir_count(player, "vigor"))

static func crit_roll(sim: Simulation, player: Dictionary) -> bool:
	var combat: Dictionary = sim.data.get_def("progression", "combat")
	var level := int(player.get("skills", {}).get("combat", 1))
	var chance := float(combat.get("crit_base", 0.05)) + float(combat.get("crit_per_combat_level", 0.004)) * float(level - 1)
	return sim.rng.randf() < chance

# ---- hotbar ----------------------------------------------------------------------------

static func _fill_hotbar(sim: Simulation, p: Dictionary) -> bool:
	var starter: Dictionary = sim.data.get_def("progression", "starter")
	var allowed: Array = starter.get("hotbar_categories", ["tool", "weapon", "food"])
	var hotbar: Array = p.get("hotbar", [])
	var changed := false
	while hotbar.size() < 10:
		hotbar.append("")
		changed = true
	var equipped: Array = p.get("equip", {}).values()
	for i in hotbar.size():
		var item_id := str(hotbar[i])
		if item_id.is_empty(): continue
		if InventoryOps.count(p["inv"], item_id) < 1 and not (item_id in equipped):
			hotbar[i] = ""
			changed = true
	for item_id in p["inv"]:
		if str(item_id) in hotbar: continue
		var def := sim.data.get_def("items", str(item_id))
		if str(def.get("category", "")) not in allowed: continue
		if str(def.get("category", "")) == "food" and float(def.get("food", 0.0)) <= 0.0 and float(def.get("water", 0.0)) <= 0.0 and float(def.get("heal", 0.0)) <= 0.0: continue
		var slot := hotbar.find("")
		if slot < 0: break
		hotbar[slot] = str(item_id)
		changed = true
	# equipped gear stays reachable from the bar
	for item_id in equipped:
		if str(item_id) in hotbar: continue
		var slot2 := hotbar.find("")
		if slot2 < 0: break
		hotbar[slot2] = str(item_id)
		changed = true
	p["hotbar"] = hotbar
	return changed

# ---- durability ------------------------------------------------------------------------

static func max_durability(sim: Simulation, item_id: String) -> float:
	return float(sim.data.get_def("items", item_id).get("durability", 0.0))

static func durability_of(sim: Simulation, player: Dictionary, item_id: String) -> float:
	var maximum := max_durability(sim, item_id)
	if maximum <= 0.0: return -1.0
	var dur: Dictionary = player.get("dur", {})
	return float(dur.get(item_id, maximum))

static func wear(sim: Simulation, pid: String, slot: String, amount: float = 1.0) -> void:
	var player: Dictionary = sim.world.players.get(pid, {})
	if player.is_empty(): return
	var equip: Dictionary = player.get("equip", {})
	var item_id := str(equip.get(slot, ""))
	if item_id.is_empty() or max_durability(sim, item_id) <= 0.0: return
	var dur: Dictionary = player.get("dur", {})
	var remaining := float(dur.get(item_id, max_durability(sim, item_id))) - amount
	if remaining <= 0.0:
		equip.erase(slot)
		dur.erase(item_id)
		player["equip"] = equip
		player["dur"] = dur
		sim.emit_event({"type": Ids.EVT_ITEM_BROKEN, "player": pid, "item": item_id, "slot": slot, "to": pid})
		emit_equipment(sim, pid, player)
		return
	dur[item_id] = remaining
	player["dur"] = dur
	# throttle: tell the owner every 5 points of wear
	if int(remaining) % 5 == 0: emit_equipment(sim, pid, player)

static func emit_equipment(sim: Simulation, pid: String, player: Dictionary) -> void:
	sim.emit_event({"type": Ids.EVT_EQUIPMENT, "player": pid, "equip": player.get("equip", {}).duplicate(true), "dur": player.get("dur", {}).duplicate(true), "stats": EquipmentSystem.stats_of(sim, pid), "to": pid})

func _cmd_repair(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var player: Dictionary = sim.world.players[pid]
	var slot := str(cmd.get("slot", ""))
	var item_id := str(player.get("equip", {}).get(slot, ""))
	if item_id.is_empty(): return Simulation.fail("empty_slot")
	var maximum := max_durability(sim, item_id)
	if maximum <= 0.0: return Simulation.fail("not_repairable")
	var repair: Dictionary = sim.data.get_def("progression", "repair")
	var kit := str(repair.get("kit_item", "repair_kit"))
	if InventoryOps.count(player["inv"], kit) < 1: return Simulation.fail("missing_item")
	var dur: Dictionary = player.get("dur", {})
	if float(dur.get(item_id, maximum)) >= maximum: return Simulation.fail("already_full")
	InventoryOps.remove(player["inv"], kit, 1)
	dur[item_id] = minf(maximum, float(dur.get(item_id, maximum)) + maximum * float(repair.get("restore_fraction", 0.6)))
	player["dur"] = dur
	emit_equipment(sim, pid, player)
	sim.emit_event({"type": Ids.EVT_INVENTORY, "player": pid, "inv": player["inv"].duplicate(true), "hotbar": player.get("hotbar", []).duplicate(true), "to": pid})
	return Simulation.ok()

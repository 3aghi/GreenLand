# STATUS: DONE
# PHASE: 3
# DEPENDS: sim/systems/equipment_system.gd
# SPEC: Adds rarity-scaled elemental affixes to equipped items using enchant stones.
class_name EnchantSystem
extends SimSystem

const AFFIXES := ["fire", "frost", "storm", "ancient"]

func setup(sim: Simulation) -> void:
	sim.register_command(Ids.CMD_ENCHANT, _cmd_enchant)

const RUNES := {"rune_fire": "fire", "rune_frost": "frost", "rune_storm": "storm", "rune_ancient": "ancient"}
const TABLE_REACH := 5.0

## True when a rune table stands within TABLE_REACH of the player.
static func near_table(sim: Simulation, player: Dictionary) -> bool:
	var pos: Vector3 = player.get("pos", Vector3.ZERO)
	for sid in sim.world.structures:
		var st: Dictionary = sim.world.structures[sid]
		if str(st.get("building_id", "")) != "rune_table": continue
		var sp: Vector3 = st.get("pos", Vector3.ZERO)
		if Vector2(sp.x - pos.x, sp.z - pos.z).length() <= TABLE_REACH: return true
	return false

## Enchant an equipped slot at a rune table. cmd: {item_slot, rune?}. A rune picks the element; without one an enchant stone rolls it.
func _cmd_enchant(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var slot := str(cmd.get("item_slot", ""))
	var player: Dictionary = sim.world.players[pid]
	var equipped: Dictionary = player.get("equip", {})
	if not equipped.has(slot): return Simulation.fail("empty_slot")
	if not near_table(sim, player): return Simulation.fail("need_rune_table")
	var rune := str(cmd.get("rune", ""))
	var affix: String
	if rune.is_empty():
		var stone_id := str(cmd.get("stone_id", "enchant_stone"))
		if stone_id != "enchant_stone" or not InventoryOps.remove(player["inv"], stone_id, 1): return Simulation.fail("need_enchant_stone")
		affix = AFFIXES[sim.rng.randi_range(0, AFFIXES.size() - 1)]
	else:
		if not RUNES.has(rune): return Simulation.fail("unknown_rune")
		if not InventoryOps.remove(player["inv"], rune, 1): return Simulation.fail("need_rune")
		affix = str(RUNES[rune])
	var affixes: Dictionary = player.get("affixes", {})
	var item_id := str(equipped[slot])
	var rarity := str(sim.data.get_def("items", item_id).get("rarity", "common"))
	var multiplier := float(sim.data.get_def("rarity", rarity).get("stat_multiplier", 1.0))
	affixes[slot] = {"id": affix, "power": multiplier}
	player["affixes"] = affixes
	sim.emit_event({"type": Ids.EVT_EQUIPMENT, "player": pid, "equip": equipped.duplicate(true), "affixes": affixes.duplicate(true), "stats": EquipmentSystem.stats_of(sim, pid), "to": pid})
	sim.emit_event({"type": Ids.EVT_INVENTORY, "player": pid, "inv": player["inv"].duplicate(true), "hotbar": player.get("hotbar", []).duplicate(true), "to": pid})
	return Simulation.ok({"affix": affix})

const FIRE_SHARE := 0.35
const FROST_STUN_CHANCE := 0.25
const FROST_STUN_S := 2.0
const STORM_SHARE := 0.4
const STORM_RADIUS := 7.0
const ANCIENT_LIFESTEAL := 0.08

## Elemental weapon affix procs after a landed hit (called by CombatSystem._cmd_attack).
## fire: burn bonus damage; frost: chance to freeze (stun) a non-boss; storm: lightning arcs to nearby foes; ancient: lifesteal.
static func on_hit(sim: Simulation, pid: String, target_id: String, damage: float) -> void:
	var player: Dictionary = sim.world.players.get(pid, {})
	var affix: Dictionary = player.get("affixes", {}).get("weapon", {})
	if affix.is_empty() or not sim.world.creatures.has(target_id): return
	var power := float(affix.get("power", 1.0))
	var creature: Dictionary = sim.world.creatures[target_id]
	match str(affix.get("id", "")):
		"fire":
			if bool(creature.get("alive", true)): CombatSystem.deal_damage(sim, pid, target_id, roundf(maxf(1.0, damage * FIRE_SHARE * power)), false, false)
		"frost":
			if bool(creature.get("alive", true)) and not bool(creature.get("boss", false)) and sim.rng.randf() < FROST_STUN_CHANCE:
				creature["stunned"] = true
				creature["stunned_until"] = sim.world.tick + int(FROST_STUN_S * Simulation.TICK_RATE)
				sim.emit_event({"type": Ids.EVT_CREATURE_STATE, "creature": target_id, "stunned": true, "tame_progress": float(creature.get("tame_progress", 0.0))})
		"storm":
			CombatSystem._splash(sim, pid, target_id, creature.get("pos", Vector3.ZERO), STORM_RADIUS, damage * STORM_SHARE * power)
		"ancient":
			var mx := float(player.get("max_hp", Rules.PLAYER_MAX_HP))
			player["hp"] = minf(mx, float(player.get("hp", mx)) + damage * ANCIENT_LIFESTEAL * power)

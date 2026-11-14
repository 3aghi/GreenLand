# STATUS: DONE
# PHASE: 7
# DEPENDS: sim/systems/combat_system.gd, data/progression.json ("pets")
# SPEC: Tamed companion pets fight for their owner and level up. Every PET_THINK_TICKS each pet in
#   "follow" mode attacks the nearest hostile/provoked creature near it. Pet xp comes from kills made
#   by the owner or the pet near the pet. Levels raise pet damage and max hp.
class_name PetSystem
extends SimSystem

const PET_THINK_TICKS := 10

func setup(sim: Simulation) -> void:
	sim.register_command(Ids.CMD_COLLECT_PRODUCE, _cmd_collect_produce)


func tick(sim: Simulation, _dt: float) -> void:
	# Livestock production (Utopia hearth animals)
	if sim.world.tick % Simulation.TICK_RATE == 0:
		for cid in sim.world.creatures:
			var c: Dictionary = sim.world.creatures[cid]
			if str(c.get("role", "")) != "livestock": continue
			if not bool(c.get("tamed", false)): continue
			var ready := int(c.get("produce_ready_tick", 0))
			if ready > 0 and sim.world.tick >= ready:
				c["produce_pending"] = str(c.get("produce", "egg"))
				c["produce_ready_tick"] = 0

	if sim.world.tick % PET_THINK_TICKS != 0: return
	var cfg := sim.data.get_def("progression", "pets")
	var interval := int(float(cfg.get("attack_interval_s", 2.0)) * Simulation.TICK_RATE)
	var pet_range := float(cfg.get("range", 6.0))
	var owner_range := float(cfg.get("owner_range", 16.0))
	for pid in sim.world.creatures:
		var pet: Dictionary = sim.world.creatures[pid]
		if not bool(pet.get("alive", true)) or not bool(pet.get("tamed", false)): continue
		if not (pet.get("expedition", {}) as Dictionary).is_empty(): continue
		if str(pet.get("role", "")) != "companion" or str(pet.get("pet_command", "follow")) != "follow": continue
		if sim.world.tick < int(pet.get("pet_next_attack", 0)): continue
		var owner_id := str(pet.get("owner", ""))
		if not sim.world.players.has(owner_id): continue
		var owner_pos: Vector3 = sim.world.players[owner_id].get("pos", Vector3.ZERO)
		var pet_pos: Vector3 = pet.get("pos", Vector3.ZERO)
		var best := ""
		var best_d := pet_range
		for cid in sim.world.creatures:
			var target: Dictionary = sim.world.creatures[cid]
			if not bool(target.get("alive", true)) or bool(target.get("tamed", false)): continue
			var tdef := sim.data.get_def("creatures", str(target.get("type", "")))
			var hostile := str(tdef.get("behavior", "")) == "hostile" or bool(target.get("provoked", false))
			if not hostile: continue
			var tpos: Vector3 = target.get("pos", Vector3.ZERO)
			if Vector2(tpos.x - owner_pos.x, tpos.z - owner_pos.z).length() > owner_range: continue
			var d := Vector2(tpos.x - pet_pos.x, tpos.z - pet_pos.z).length()
			if d < best_d:
				best_d = d
				best = str(cid)
		if best.is_empty(): continue
		var pdef := sim.data.get_def("creatures", str(pet.get("type", "")))
		var level := int(pet.get("pet_level", 1))
		var star := int(pet.get("pet_star", 0))
		var dmg := maxf(2.0, float(pdef.get("damage", 2.0))) * (1.0 + float(cfg.get("damage_per_level", 0.12)) * float(level - 1)) * (1.0 + 0.10 * float(star))
		pet["pet_next_attack"] = sim.world.tick + interval
		CombatSystem.deal_damage(sim, owner_id, best, roundf(dmg), false, false)
		sim.emit_event({"type": Ids.EVT_ATTACK, "player": str(pid), "target": best, "damage": roundf(dmg), "crit": false, "pet": true})

## Called after any creature kill; every companion pet of that player near the kill earns xp.
static func on_kill(sim: Simulation, owner_id: String, kill_pos: Vector3) -> void:
	var cfg := sim.data.get_def("progression", "pets")
	var per_kill := int(cfg.get("xp_per_kill", 6))
	var per_level := maxi(1, int(cfg.get("xp_per_level", 40)))
	var max_level := int(cfg.get("max_level", 10))
	for cid in sim.world.creatures:
		var pet: Dictionary = sim.world.creatures[cid]
		if not bool(pet.get("tamed", false)) or not bool(pet.get("alive", true)): continue
		if str(pet.get("owner", "")) != owner_id or str(pet.get("role", "")) != "companion": continue
		var pos: Vector3 = pet.get("pos", Vector3.ZERO)
		if Vector2(pos.x - kill_pos.x, pos.z - kill_pos.z).length() > 24.0: continue
		var level := int(pet.get("pet_level", 1))
		if level >= max_level: continue
		pet["pet_xp"] = int(pet.get("pet_xp", 0)) + per_kill
		sim.emit_event({"type": Ids.EVT_CREATURE_SPAWNED, "creature": pet.duplicate(true)})
		var new_level := mini(max_level, 1 + int(pet["pet_xp"]) / per_level)
		if new_level > level:
			pet["pet_level"] = new_level
			var base_hp := float(pet.get("base_max_hp", pet.get("max_hp", 20.0)))
			pet["base_max_hp"] = base_hp
			pet["max_hp"] = roundf(base_hp * (1.0 + float(cfg.get("hp_per_level", 0.1)) * float(new_level - 1)) * (1.0 + 0.12 * float(pet.get("pet_star", 0))))
			pet["hp"] = pet["max_hp"]
			sim.emit_event({"type": Ids.EVT_PET_LEVEL, "creature": str(cid), "level": new_level, "max_hp": pet["max_hp"], "owner": owner_id})


func _cmd_collect_produce(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var cid := str(cmd.get("creature_id", ""))
	if not sim.world.creatures.has(cid): return Simulation.fail("no_such_creature")
	var c: Dictionary = sim.world.creatures[cid]
	if str(c.get("owner", "")) != pid: return Simulation.fail("not_owner")
	var item := str(c.get("produce_pending", ""))
	if item.is_empty(): return Simulation.fail("nothing_ready")
	var player: Dictionary = sim.world.players[pid]
	InventoryOps.add(player["inv"], item, 1)
	c["produce_pending"] = ""
	c["produce_ready_tick"] = sim.world.tick + int(180.0 * Simulation.TICK_RATE)
	sim.emit_event({"type": Ids.EVT_INVENTORY, "player": pid, "inv": player["inv"].duplicate(true), "hotbar": player.get("hotbar", []).duplicate(true), "to": pid})
	return Simulation.ok()

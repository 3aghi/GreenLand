# STATUS: DONE
# PHASE: 2
# DEPENDS: sim/simulation.gd, sim/systems/equipment_system.gd
# SPEC: Lightweight deterministic creature chase/flee/follow behavior and hostile melee attacks.
class_name CreatureAISystem
extends SimSystem

const THINK_TICKS := 4
const AGGRO_RANGE := 18.0
const MELEE_RANGE := 1.7

func tick(sim: Simulation, _dt: float) -> void:
	if sim.world.tick % THINK_TICKS != 0: return
	for cid in sim.world.creatures:
		var creature: Dictionary = sim.world.creatures[cid]
		if not bool(creature.get("alive", true)): continue
		if bool(creature.get("stunned", false)):
			if sim.world.tick < int(creature.get("stunned_until", 0)): continue
			creature["stunned"] = false
			creature["hp"] = float(creature.get("max_hp", 10.0)) * 0.5
			sim.emit_event({"type": Ids.EVT_CREATURE_STATE, "creature": str(cid), "stunned": false, "tame_progress": float(creature.get("tame_progress", 0.0))})
		var def := sim.data.get_def("creatures", str(creature.get("type", "")))
		var owner := str(creature.get("owner", ""))
		var target_id := owner if bool(creature.get("tamed", false)) else _nearest_player(sim, creature)
		# Habitat creatures are leashed: with no target, or when dragged past the leash, they walk back home.
		if creature.has("home") and not bool(creature.get("tamed", false)):
			var home: Vector3 = creature["home"]
			var here: Vector3 = creature.get("pos", Vector3.ZERO)
			var away := Vector2(here.x - home.x, here.z - home.z).length()
			var leash := float(creature.get("leash", 0.0))
			if leash > 0.0 and away > leash * 0.5 and (target_id.is_empty() or away > leash):
				var back := Vector2(home.x - here.x, home.z - here.z).normalized()
				var back_step := minf(away, float(def.get("speed", 2.0)) * THINK_TICKS * Simulation.TICK_DT)
				var bx := here.x + back.x * back_step
				var bz := here.z + back.y * back_step
				if not TerrainSampler.is_water(sim.world.world_seed, bx, bz):
					creature["pos"] = Vector3(bx, TerrainSampler.height_at(sim.world.world_seed, bx, bz), bz)
					sim.emit_event({"type": Ids.EVT_CREATURE_MOVED, "creature": str(cid), "pos": creature["pos"]})
				continue
		if target_id.is_empty(): continue
		if not sim.world.players.has(target_id): continue
		var player: Dictionary = sim.world.players[target_id]
		var from: Vector3 = creature.get("pos", Vector3.ZERO)
		var to: Vector3 = player.get("pos", Vector3.ZERO)
		var delta := Vector2(to.x - from.x, to.z - from.z)
		var distance := delta.length()
		if bool(player.get("climbing", false)): continue
		var behavior := str(def.get("behavior", "passive"))
		var command := str(creature.get("pet_command", "follow"))
		if bool(creature.get("tamed", false)) and command == "stay": continue
		if bool(creature.get("tamed", false)) and distance <= 2.5: continue
		# Campfire / hearth protection (Utopia Origin style): hostiles avoid fire and hearth
		var near_safe := false
		if not bool(creature.get("tamed", false)) and behavior in ["hostile", "neutral"]:
			for sid in sim.world.structures:
				var st: Dictionary = sim.world.structures[sid]
				var bid := str(st.get("building_id", st.get("type", "")))
				if bid not in ["campfire", "bonfire", "hearth_cornerstone", "hut"]: continue
				var spos: Vector3 = st.get("pos", Vector3.ZERO)
				var safe_r := 10.0 if bid in ["campfire", "bonfire"] else 14.0
				if Vector2(from.x - spos.x, from.z - spos.z).length() <= safe_r:
					near_safe = true
					break
		var should_chase := bool(creature.get("tamed", false)) or behavior == "hostile" or (behavior == "neutral" and bool(creature.get("provoked", false)))
		if near_safe and not bool(creature.get("tamed", false)):
			# flee from the safe zone / player
			delta = -delta
			should_chase = true
		elif not should_chase and behavior == "passive" and distance < 5.0:
			delta = -delta
			should_chase = true
		elif not should_chase:
			continue
		if near_safe and distance <= MELEE_RANGE and not bool(creature.get("tamed", false)):
			continue  # do not attack while player is near fire/hearth
		if distance <= MELEE_RANGE and not bool(creature.get("tamed", false)) and behavior != "passive":
			_attack_player(sim, str(cid), creature, def, target_id, player)
			continue
		if distance < 0.1: continue
		var speed := float(def.get("speed", 2.0)) * float(creature.get("speed_mult", 1.0))
		var direction := delta.normalized()
		var step := minf(distance - MELEE_RANGE * 0.75, speed * THINK_TICKS * Simulation.TICK_DT)
		var next_x := from.x + direction.x * step
		var next_z := from.z + direction.y * step
		if TerrainSampler.is_water(sim.world.world_seed, next_x, next_z): continue
		creature["pos"] = Vector3(next_x, TerrainSampler.height_at(sim.world.world_seed, next_x, next_z), next_z)
		sim.emit_event({"type": Ids.EVT_CREATURE_MOVED, "creature": str(cid), "pos": creature["pos"]})

func _nearest_player(sim: Simulation, creature: Dictionary) -> String:
	var best := ""
	var best_distance := AGGRO_RANGE
	var from: Vector3 = creature.get("pos", Vector3.ZERO)
	for pid in sim.world.players:
		var player: Dictionary = sim.world.players[pid]
		if not bool(player.get("online", true)): continue
		var pos: Vector3 = player.get("pos", Vector3.ZERO)
		var distance := Vector2(pos.x - from.x, pos.z - from.z).length()
		if distance < best_distance:
			best_distance = distance
			best = str(pid)
	return best

func _attack_player(sim: Simulation, creature_id: String, creature: Dictionary, def: Dictionary, pid: String, player: Dictionary) -> void:
	if sim.world.tick < int(creature.get("next_attack_tick", 0)): return
	var stats := EquipmentSystem.stats_of(sim, pid)
	var damage := maxf(1.0, float(def.get("damage", 1)) - float(stats.armor) - float(player.get("petui_defense_bonus", 0.0)))
	player["hp"] = maxf(0.0, float(player.get("hp", 0.0)) - damage)
	var chest: String = str(player.get("equip", {}).get("chest", ""))
	if not chest.is_empty(): ProgressionSystem.wear(sim, pid, "chest", 1.0)
	sim.emit_event({"type": Ids.EVT_PLAYER_HURT, "player": pid, "damage": damage, "cause": creature_id})
	creature["next_attack_tick"] = sim.world.tick + Simulation.TICK_RATE * 2
	sim.emit_event({"type": Ids.EVT_VITALS, "player": pid, "hp": player["hp"], "food": player["food"], "water": player["water"], "to": pid})
	if float(player["hp"]) <= 0.0:
		sim.emit_event({"type": Ids.EVT_PLAYER_DIED, "player": pid, "cause": creature_id})

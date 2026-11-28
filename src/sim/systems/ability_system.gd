# STATUS: DONE
# PHASE: 7
# DEPENDS: data/abilities.json, combat_system.gd, status_effect_system.gd
# SPEC: Active skills bound to the HUD skill buttons. Command {type: CMD_USE_ABILITY, ability_id, target_id?}.
#   Kinds: strike (single target), aoe (all creatures in radius), heal (self + owned pets), dash (forward
#   burst), grapple (hook onto the highest ledge ahead and swing up to it), leap (jump forward, shockwave on landing), blink
#   (step behind the target), buff (status effect), restore (food/water). Cooldowns live in player["cooldowns"] {id: ready_tick}
#   and are mirrored to the owner with EVT_PLAYER_STATE.
class_name AbilitySystem
extends SimSystem

func setup(sim: Simulation) -> void:
	sim.register_command(Ids.CMD_USE_ABILITY, _cmd_use)

static func unlocked(sim: Simulation, player: Dictionary) -> Array:
	var out: Array = []
	var level := int(player.get("level", 1))
	for id in sim.data.table("abilities"):
		if int(sim.data.get_def("abilities", str(id)).get("unlock_level", 1)) <= level: out.append(str(id))
	return out

func _cmd_use(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var ability_id := str(cmd.get("ability_id", ""))
	var def := sim.data.get_def("abilities", ability_id)
	if def.is_empty(): return Simulation.fail("unknown_ability")
	var player: Dictionary = sim.world.players[pid]
	if int(player.get("level", 1)) < int(def.get("unlock_level", 1)): return Simulation.fail("ability_locked")
	var cooldowns: Dictionary = player.get("cooldowns", {})
	if sim.world.tick < int(cooldowns.get(ability_id, 0)): return Simulation.fail("cooldown")
	var kind := str(def.get("kind", ""))
	var result := Simulation.fail("bad_kind")
	match kind:
		"strike": result = _strike(sim, pid, player, def, str(cmd.get("target_id", "")))
		"aoe": result = _aoe(sim, pid, player, def)
		"heal": result = _heal(sim, pid, player, def)
		"dash": result = _dash(sim, pid, player, def)
		"grapple": result = _grapple(sim, pid, player, def)
		"leap": result = _leap(sim, pid, player, def, str(cmd.get("target_id", "")))
		"blink": result = _blink(sim, pid, player, def, str(cmd.get("target_id", "")))
		"buff":
			StatusEffectSystem.apply(sim, pid, str(def.get("effect", "")), float(def.get("seconds", 10.0)))
			result = Simulation.ok()
		"restore":
			player["food"] = minf(100.0, float(player.get("food", 0.0)) + float(def.get("food", 0.0)))
			player["water"] = minf(100.0, float(player.get("water", 0.0)) + float(def.get("water", 0.0)))
			sim.emit_event({"type": Ids.EVT_VITALS, "player": pid, "hp": player["hp"], "food": player["food"], "water": player["water"], "to": pid})
			result = Simulation.ok()
	if not bool(result.get("ok", false)): return result
	var ready := sim.world.tick + int(float(def.get("cooldown_s", 5.0)) * Simulation.TICK_RATE)
	cooldowns[ability_id] = ready
	player["cooldowns"] = cooldowns
	sim.emit_event({"type": Ids.EVT_ABILITY, "player": pid, "ability": ability_id})
	sim.emit_event({"type": Ids.EVT_PLAYER_STATE, "player": pid, "fields": {"cooldowns": cooldowns.duplicate(true)}, "to": pid})
	SkillSystem.add_xp(player, "combat", 2)
	return Simulation.ok()

func _base_damage(sim: Simulation, pid: String, player: Dictionary, mult: float) -> float:
	var stats := EquipmentSystem.stats_of(sim, pid)
	var level := int(player.get("skills", {}).get("combat", 1))
	var dmg := float(stats.damage) * (1.0 + float(level - 1) * 0.02) * ProgressionSystem.damage_bonus(sim, player) * mult
	if StatusEffectSystem.has(player, "strength"): dmg *= Rules.STRENGTH_MULT
	return roundf(maxf(1.0, dmg))

func _creatures_near(sim: Simulation, pos: Vector3, radius: float) -> Array:
	var out: Array = []
	for cid in sim.world.creatures:
		var c: Dictionary = sim.world.creatures[cid]
		if not bool(c.get("alive", true)) or bool(c.get("tamed", false)): continue
		var cpos: Vector3 = c.get("pos", Vector3.ZERO)
		var d := Vector2(cpos.x - pos.x, cpos.z - pos.z).length()
		if d <= radius: out.append([d, str(cid)])
	out.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
	return out

func _strike(sim: Simulation, pid: String, player: Dictionary, def: Dictionary, target_id: String) -> Dictionary:
	var stats := EquipmentSystem.stats_of(sim, pid)
	var pos: Vector3 = player.get("pos", Vector3.ZERO)
	var reach := float(stats.reach) + 0.8
	var chosen := ""
	if not target_id.is_empty() and sim.world.creatures.has(target_id):
		var t: Dictionary = sim.world.creatures[target_id]
		var tpos: Vector3 = t.get("pos", Vector3.ZERO)
		if bool(t.get("alive", true)) and not bool(t.get("tamed", false)) and Vector2(tpos.x - pos.x, tpos.z - pos.z).length() <= reach: chosen = target_id
	if chosen.is_empty():
		var near := _creatures_near(sim, pos, reach)
		if not near.is_empty(): chosen = str(near[0][1])
	if chosen.is_empty(): return Simulation.fail("no_target")
	ProgressionSystem.wear(sim, pid, "weapon")
	var crit := ProgressionSystem.crit_roll(sim, player)
	var dmg := _base_damage(sim, pid, player, float(def.get("damage_mult", 2.0)))
	if crit: dmg = roundf(dmg * float(sim.data.get_def("progression", "combat").get("crit_multiplier", 1.75)))
	CombatSystem.deal_damage(sim, pid, chosen, dmg, crit, true)
	return Simulation.ok()

func _aoe(sim: Simulation, pid: String, player: Dictionary, def: Dictionary) -> Dictionary:
	var pos: Vector3 = player.get("pos", Vector3.ZERO)
	var near := _creatures_near(sim, pos, float(def.get("radius", 4.0)))
	if near.is_empty(): return Simulation.fail("no_target")
	ProgressionSystem.wear(sim, pid, "weapon")
	var dmg := _base_damage(sim, pid, player, float(def.get("damage_mult", 0.9)))
	for entry in near: CombatSystem.deal_damage(sim, pid, str(entry[1]), dmg, false, true)
	return Simulation.ok()

func _heal(sim: Simulation, pid: String, player: Dictionary, def: Dictionary) -> Dictionary:
	var max_hp := Rules.max_hp(int(player.get("level", 1)))
	player["hp"] = minf(max_hp, float(player.get("hp", 0.0)) + float(def.get("heal", 20.0)))
	sim.emit_event({"type": Ids.EVT_VITALS, "player": pid, "hp": player["hp"], "food": player["food"], "water": player["water"], "to": pid})
	var pos: Vector3 = player.get("pos", Vector3.ZERO)
	var radius := float(def.get("radius", 8.0))
	for cid in sim.world.creatures:
		var pet: Dictionary = sim.world.creatures[cid]
		if not bool(pet.get("tamed", false)) or not bool(pet.get("alive", true)) or str(pet.get("owner", "")) != pid: continue
		var ppos: Vector3 = pet.get("pos", Vector3.ZERO)
		if Vector2(ppos.x - pos.x, ppos.z - pos.z).length() > radius: continue
		pet["hp"] = minf(float(pet.get("max_hp", 20.0)), float(pet.get("hp", 1.0)) + float(def.get("pet_heal", 30.0)))
		sim.emit_event({"type": Ids.EVT_CREATURE_DAMAGED, "creature": str(cid), "hp": pet["hp"], "damage": 0, "crit": false})
	return Simulation.ok()

func _dash(sim: Simulation, pid: String, player: Dictionary, def: Dictionary) -> Dictionary:
	var pos: Vector3 = player.get("pos", Vector3.ZERO)
	var yaw := float(player.get("yaw", 0.0))
	var fwd := Basis(Vector3.UP, yaw) * Vector3(0, 0, -1)
	var distance := float(def.get("distance", 6.0))
	var target := pos + fwd * distance
	# Walk back from the full distance until the landing spot is dry ground.
	var step := distance
	while step > 0.5 and TerrainSampler.is_water(sim.world.world_seed, pos.x + fwd.x * step, pos.z + fwd.z * step):
		step -= 1.0
	if step <= 0.5: return Simulation.fail("blocked")
	target = pos + fwd * step
	target.y = TerrainSampler.height_at(sim.world.world_seed, target.x, target.z)
	player["pos"] = target
	player["last_move_tick"] = sim.world.tick
	sim.emit_event({"type": Ids.EVT_PLAYER_TELEPORT, "player": pid, "pos": target, "yaw": yaw, "to": pid})
	return Simulation.ok()

func _land(sim: Simulation, pid: String, player: Dictionary, target: Vector3) -> void:
	player["pos"] = target
	player["last_move_tick"] = sim.world.tick
	sim.emit_event({"type": Ids.EVT_PLAYER_TELEPORT, "player": pid, "pos": target, "yaw": float(player.get("yaw", 0.0)), "to": pid})

## Grappling hook: scans the line ahead for the highest dry ground that rises at least `min_rise` m above the player and pulls
## them onto it (cliff tops, mesa edges, peak shoulders). No anchor in range -> fails without using the cooldown.
func _grapple(sim: Simulation, pid: String, player: Dictionary, def: Dictionary) -> Dictionary:
	var pos: Vector3 = player.get("pos", Vector3.ZERO)
	var fwd := Basis(Vector3.UP, float(player.get("yaw", 0.0))) * Vector3(0, 0, -1)
	var best := Vector3.INF
	var d := 3.0
	while d <= float(def.get("range", 32.0)):
		var x := pos.x + fwd.x * d
		var z := pos.z + fwd.z * d
		if not TerrainSampler.is_water(sim.world.world_seed, x, z):
			var h := TerrainSampler.height_at(sim.world.world_seed, x, z)
			if h - pos.y >= float(def.get("min_rise", 1.5)) and (best == Vector3.INF or h >= best.y): best = Vector3(x, h, z)
		d += 1.5
	if best == Vector3.INF: return Simulation.fail("no_anchor")
	_land(sim, pid, player, best)
	return Simulation.ok()

## Leap slam: jump forward over dry ground and hit everything near the landing spot.
func _leap(sim: Simulation, pid: String, player: Dictionary, def: Dictionary, _target_id: String) -> Dictionary:
	var pos: Vector3 = player.get("pos", Vector3.ZERO)
	var fwd := Basis(Vector3.UP, float(player.get("yaw", 0.0))) * Vector3(0, 0, -1)
	var step := float(def.get("distance", 8.0))
	while step > 1.0 and TerrainSampler.is_water(sim.world.world_seed, pos.x + fwd.x * step, pos.z + fwd.z * step): step -= 1.0
	if step <= 1.0: return Simulation.fail("blocked")
	var target := pos + fwd * step
	target.y = TerrainSampler.height_at(sim.world.world_seed, target.x, target.z)
	_land(sim, pid, player, target)
	var dmg := _base_damage(sim, pid, player, float(def.get("damage_mult", 1.2)))
	for entry in _creatures_near(sim, target, float(def.get("radius", 4.0))): CombatSystem.deal_damage(sim, pid, str(entry[1]), dmg, false, true)
	return Simulation.ok()

## Shadow step: vanish and reappear right behind the chosen (else nearest) creature within `range`, empowered for a few seconds.
func _blink(sim: Simulation, pid: String, player: Dictionary, def: Dictionary, target_id: String) -> Dictionary:
	var pos: Vector3 = player.get("pos", Vector3.ZERO)
	var rng := float(def.get("range", 14.0))
	var chosen := ""
	if not target_id.is_empty() and sim.world.creatures.has(target_id):
		var t: Dictionary = sim.world.creatures[target_id]
		var tp: Vector3 = t.get("pos", Vector3.ZERO)
		if bool(t.get("alive", true)) and not bool(t.get("tamed", false)) and Vector2(tp.x - pos.x, tp.z - pos.z).length() <= rng: chosen = target_id
	if chosen.is_empty():
		var near := _creatures_near(sim, pos, rng)
		if not near.is_empty(): chosen = str(near[0][1])
	if chosen.is_empty(): return Simulation.fail("no_target")
	var cpos: Vector3 = sim.world.creatures[chosen].get("pos", Vector3.ZERO)
	var away := Vector2(cpos.x - pos.x, cpos.z - pos.z)
	var dir := away.normalized() if away.length() > 0.1 else Vector2(0, -1)
	var spot := Vector2(cpos.x, cpos.z) + dir * 1.6
	if TerrainSampler.is_water(sim.world.world_seed, spot.x, spot.y): return Simulation.fail("blocked")
	player["yaw"] = atan2(-dir.x, -dir.y)
	_land(sim, pid, player, Vector3(spot.x, TerrainSampler.height_at(sim.world.world_seed, spot.x, spot.y), spot.y))
	StatusEffectSystem.apply(sim, pid, str(def.get("effect", "strength")), float(def.get("seconds", 6.0)))
	return Simulation.ok()

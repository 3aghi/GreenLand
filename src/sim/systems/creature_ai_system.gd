# STATUS: DONE
# PHASE: 2
# DEPENDS: sim/simulation.gd, sim/systems/equipment_system.gd
# SPEC: Lightweight deterministic creature chase/flee/follow behavior and hostile melee attacks.
class_name CreatureAISystem
extends SimSystem

const THINK_TICKS := 4
const AGGRO_RANGE := 18.0
const MELEE_RANGE := 1.7
const WANDER_ACTIVE_M := 90.0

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
		if def.has("phases"): _phase_think(sim, str(cid), creature, def)
		var owner := str(creature.get("owner", ""))
		var medium := CreatureMedium.medium_of(def)
		if bool(def.get("ship", false)):
			_ship_think(sim, str(cid), creature, def, medium)
			continue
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
				if CreatureMedium.can_enter(medium, sim.world.world_seed, bx, bz):
					creature["pos"] = CreatureMedium.place(creature, def, sim.world.world_seed, bx, bz)
					sim.emit_event({"type": Ids.EVT_CREATURE_MOVED, "creature": str(cid), "pos": creature["pos"]})
				continue
		if target_id.is_empty():
			if bool(def.get("wander", false)) and not bool(creature.get("tamed", false)): _wander(sim, str(cid), creature, def, medium)
			continue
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
		var fleeing := false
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
			fleeing = true
		elif not should_chase and behavior == "passive" and distance < 5.0:
			delta = -delta
			should_chase = true
			fleeing = true
		elif not should_chase:
			if bool(def.get("wander", false)) and not bool(creature.get("tamed", false)): _wander(sim, str(cid), creature, def, medium)
			continue
		var charge: Dictionary = creature.get("charge_override", def.get("charge", {}))
		if not charge.is_empty() and not bool(creature.get("tamed", false)) and not near_safe and should_chase:
			if _charge_think(sim, str(cid), creature, def, charge, target_id, player, delta, distance): continue
		if near_safe and distance <= MELEE_RANGE and not bool(creature.get("tamed", false)):
			continue  # do not attack while player is near fire/hearth
		if distance <= MELEE_RANGE and not bool(creature.get("tamed", false)) and behavior != "passive":
			_attack_player(sim, str(cid), creature, def, target_id, player)
			continue
		if distance < 0.1: continue
		var speed := float(def.get("speed", 2.0)) * float(creature.get("speed_mult", 1.0))
		var direction := delta.normalized()
		var step := speed * THINK_TICKS * Simulation.TICK_DT
		if not fleeing: step = minf(distance - MELEE_RANGE * 0.75, step)    # chasers stop at melee range; runaways never "arrive"
		var next_x := from.x + direction.x * step
		var next_z := from.z + direction.y * step
		if not CreatureMedium.can_enter(medium, sim.world.world_seed, next_x, next_z): continue
		if CreatureMedium.swims(medium) and TerrainSampler.is_water(sim.world.world_seed, next_x, next_z):
			creature["swim_y"] = to.y + 0.6                    # swimmers follow a diver up and down
		creature["pos"] = CreatureMedium.place(creature, def, sim.world.world_seed, next_x, next_z)
		sim.emit_event({"type": Ids.EVT_CREATURE_MOVED, "creature": str(cid), "pos": creature["pos"]})

const SHIP_AGGRO := 70.0
const SHIP_STANDOFF := 11.0
const SHIP_FIRE_RANGE := 16.0
const SHIP_FIRE_TICKS := 100

## Pirate ships hunt player vessels: close to broadside range, then shell the hull.
func _ship_think(sim: Simulation, cid: String, creature: Dictionary, def: Dictionary, medium: String) -> void:
	var from: Vector3 = creature.get("pos", Vector3.ZERO)
	var best := ""
	var best_d := SHIP_AGGRO
	for sid in sim.world.structures:
		var st: Dictionary = sim.world.structures[sid]
		if not VesselDeck.is_vessel(sim.data, st) or str(VesselDeck.def_of(sim.data, st).get("medium", "")) != "sea": continue
		var sp: Vector3 = st["pos"]
		var d := Vector2(sp.x - from.x, sp.z - from.z).length()
		if d < best_d:
			best_d = d
			best = str(sid)
	if best.is_empty(): return
	var target: Vector3 = sim.world.structures[best]["pos"]
	if best_d > SHIP_STANDOFF:
		var dir := Vector2(target.x - from.x, target.z - from.z).normalized()
		var step := minf(best_d - SHIP_STANDOFF, float(def.get("speed", 3.0)) * THINK_TICKS * Simulation.TICK_DT)
		var nx := from.x + dir.x * step
		var nz := from.z + dir.y * step
		if CreatureMedium.can_enter(medium, sim.world.world_seed, nx, nz):
			creature["pos"] = CreatureMedium.place(creature, def, sim.world.world_seed, nx, nz)
			sim.emit_event({"type": Ids.EVT_CREATURE_MOVED, "creature": cid, "pos": creature["pos"]})
	if best_d <= SHIP_FIRE_RANGE and sim.world.tick >= int(creature.get("next_attack_tick", 0)):
		creature["next_attack_tick"] = sim.world.tick + SHIP_FIRE_TICKS
		sim.emit_event({"type": Ids.EVT_CANNON_FIRED, "player": "", "from": from + Vector3(0, 1.5, 0), "to": target, "fired": 1})
		VesselSystem.damage_hull(sim, best, float(def.get("damage", 10)), cid)

## Who a wild creature may hunt: online, alive, in the same map and the same dungeon (or none), and not hiding in a
## beacon sanctuary (safe zones used to be ignored by creatures, which made them pointless against animals).
static func can_target(creature: Dictionary, player: Dictionary) -> bool:
	if not bool(player.get("online", true)): return false
	if float(player.get("hp", 1.0)) <= 0.0 or bool(player.get("in_safe_zone", false)): return false
	var cmap := int(creature.get("map_id", 1))
	if cmap != 0 and cmap != int(player.get("map_id", 1)): return false
	return str(creature.get("dungeon", "")) == str(player.get("dungeon", ""))

func _nearest_player(sim: Simulation, creature: Dictionary) -> String:
	var best := ""
	var best_distance := AGGRO_RANGE
	var from: Vector3 = creature.get("pos", Vector3.ZERO)
	for pid in sim.world.players:
		var player: Dictionary = sim.world.players[pid]
		if not can_target(creature, player): continue
		var pos: Vector3 = player.get("pos", Vector3.ZERO)
		var distance := Vector2(pos.x - from.x, pos.z - from.z).length()
		if distance < best_distance:
			best_distance = distance
			best = str(pid)
	return best

func _attack_player(sim: Simulation, creature_id: String, creature: Dictionary, def: Dictionary, pid: String, player: Dictionary, mult: float = 1.0, force: bool = false) -> void:
	if not force and sim.world.tick < int(creature.get("next_attack_tick", 0)): return
	var stats := EquipmentSystem.stats_of(sim, pid)
	var damage := maxf(1.0, float(def.get("damage", 1)) * mult * float(creature.get("dmg_mult", 1.0)) - StatusEffectSystem.armor_after_curse(player, float(stats.armor)) - float(player.get("petui_defense_bonus", 0.0)))
	if float(def.get("curse_s", 0.0)) > 0.0: StatusEffectSystem.apply(sim, pid, "cursed", float(def["curse_s"]))
	player["hp"] = maxf(0.0, float(player.get("hp", 0.0)) - damage)
	var chest: String = str(player.get("equip", {}).get("chest", ""))
	if not chest.is_empty(): ProgressionSystem.wear(sim, pid, "chest", 1.0)
	sim.emit_event({"type": Ids.EVT_PLAYER_HURT, "player": pid, "damage": damage, "cause": creature_id})
	creature["next_attack_tick"] = sim.world.tick + Simulation.TICK_RATE * 2
	sim.emit_event({"type": Ids.EVT_VITALS, "player": pid, "hp": player["hp"], "food": player["food"], "water": player["water"], "to": pid})
	if float(player["hp"]) <= 0.0:
		sim.emit_event({"type": Ids.EVT_PLAYER_DIED, "player": pid, "cause": creature_id})

## Idle roaming for creatures with `wander` (water / amphibious animals, birds): a slowly changing heading, kept inside the leash
## and inside the creature's medium. Only near players (no point simulating empty ocean).
func _wander(sim: Simulation, cid: String, creature: Dictionary, def: Dictionary, medium: String) -> void:
	var here: Vector3 = creature.get("pos", Vector3.ZERO)
	var watched := false
	for pid in sim.world.players:
		var pp: Vector3 = (sim.world.players[pid] as Dictionary).get("pos", Vector3.ZERO)
		if Vector2(pp.x - here.x, pp.z - here.z).length() < WANDER_ACTIVE_M:
			watched = true
			break
	if not watched: return
	if not creature.has("wander_dir") or sim.rng.randf() < 0.07: creature["wander_dir"] = sim.rng.randf_range(0.0, TAU)
	var ang := float(creature["wander_dir"])
	if creature.has("home"):
		var home: Vector3 = creature["home"]
		var leash := float(creature.get("leash", 0.0))
		if leash > 0.0 and Vector2(here.x - home.x, here.z - home.z).length() > leash:
			ang = atan2(home.z - here.z, home.x - here.x)
	var step := float(def.get("speed", 2.0)) * 0.35 * THINK_TICKS * Simulation.TICK_DT
	var nx := here.x + cos(ang) * step
	var nz := here.z + sin(ang) * step
	if not CreatureMedium.can_enter(medium, sim.world.world_seed, nx, nz):
		creature["wander_dir"] = ang + PI * (0.5 + sim.rng.randf())          # turn away from the shore / the open sea
		return
	if sim.rng.randf() < 0.12: creature["swim_y"] = lerpf(-1.0, Seabed.height_at(sim.world.world_seed, nx, nz) + 1.0, sim.rng.randf())
	creature["pos"] = CreatureMedium.place(creature, def, sim.world.world_seed, nx, nz)
	sim.emit_event({"type": Ids.EVT_CREATURE_MOVED, "creature": cid, "pos": creature["pos"]})


## Charge attack (def["charge"] = {range, min_range, windup, dash, cooldown, damage_mult}): the creature lowers its head and stands
## still for `windup` seconds (telegraph, event "creature_charge" phase windup), then rushes `dash` m along the line it locked at the
## start. Anyone still on that line is hit hard; sidestepping makes it overshoot, which is the opening to strike back.
## Returns true when the creature spent this think on the charge.
func _charge_think(sim: Simulation, cid: String, creature: Dictionary, def: Dictionary, charge: Dictionary, pid: String, player: Dictionary, delta: Vector2, distance: float) -> bool:
	var st: Dictionary = creature.get("charge_state", {})
	if not st.is_empty():
		if sim.world.tick < int(st["go_tick"]): return true
		var dir: Vector2 = st["dir"]
		var from: Vector3 = creature.get("pos", Vector3.ZERO)
		var medium := CreatureMedium.medium_of(def)
		var end := Vector2(from.x, from.z)
		var travelled := 0.0
		var dash := float(charge.get("dash", 12.0))
		while travelled < dash:
			var nxt := end + dir * 1.0
			if not CreatureMedium.can_enter(medium, sim.world.world_seed, nxt.x, nxt.y): break
			end = nxt
			travelled += 1.0
		creature["pos"] = CreatureMedium.place(creature, def, sim.world.world_seed, end.x, end.y)
		sim.emit_event({"type": Ids.EVT_CREATURE_MOVED, "creature": cid, "pos": creature["pos"]})
		sim.emit_event({"type": "creature_charge", "creature": cid, "phase": "release"})
		var pp: Vector3 = player.get("pos", Vector3.ZERO)
		var line_dist := _distance_to_segment(Vector2(pp.x, pp.z), Vector2(from.x, from.z), end)
		if line_dist <= float(charge.get("hit_radius", 2.0)) and not bool(player.get("climbing", false)):
			_attack_player(sim, cid, creature, def, pid, player, float(charge.get("damage_mult", 2.0)), true)
		creature.erase("charge_state")
		creature["charge_ready"] = sim.world.tick + int(float(charge.get("cooldown", 8.0)) * Simulation.TICK_RATE)
		creature["next_attack_tick"] = sim.world.tick + Simulation.TICK_RATE * 2
		return true
	if distance < float(charge.get("min_range", 5.0)) or distance > float(charge.get("range", 14.0)): return false
	if sim.world.tick < int(creature.get("charge_ready", 0)): return false
	creature["charge_state"] = {"go_tick": sim.world.tick + int(float(charge.get("windup", 1.4)) * Simulation.TICK_RATE), "dir": delta.normalized()}
	sim.emit_event({"type": "creature_charge", "creature": cid, "phase": "windup", "dir": delta.normalized(), "dash": float(charge.get("dash", 12.0))})
	return true

static func _distance_to_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var len2 := ab.length_squared()
	if len2 < 0.0001: return p.distance_to(a)
	return p.distance_to(a + ab * clampf((p - a).dot(ab) / len2, 0.0, 1.0))


## Boss phases (def["phases"], each {hp_below: 0..1, speed_mult?, damage_mult?, charge?, summon?: {type, count}}): the first time the
## creature's health falls to a threshold it enters that phase for good: faster, harder-hitting, a charge attack and/or a brood of
## minions around it. Event "creature_phase" {creature, phase} lets clients announce it.
func _phase_think(sim: Simulation, cid: String, creature: Dictionary, def: Dictionary) -> void:
	var max_hp := maxf(1.0, float(creature.get("max_hp", 1.0)))
	var ratio := float(creature.get("hp", max_hp)) / max_hp
	var phases: Array = def["phases"]
	var done := int(creature.get("phase", 0))
	for i in range(done, phases.size()):
		var ph: Dictionary = phases[i]
		if ratio > float(ph.get("hp_below", 0.0)): break
		creature["phase"] = i + 1
		if ph.has("speed_mult"): creature["speed_mult"] = float(ph["speed_mult"])
		if ph.has("damage_mult"): creature["dmg_mult"] = float(ph["damage_mult"])
		if ph.has("charge"): creature["charge_override"] = ph["charge"]
		if ph.has("summon"):
			var sm: Dictionary = ph["summon"]
			var base: Vector3 = creature.get("pos", Vector3.ZERO)
			var minion_def := sim.data.get_def("creatures", str(sm.get("type", "")))
			for k in int(sm.get("count", 1)):
				if minion_def.is_empty(): break
				var ang := TAU * float(k) / maxf(1.0, float(sm.get("count", 1))) + 0.7
				var mx := base.x + cos(ang) * 4.0
				var mz := base.z + sin(ang) * 4.0
				if TerrainSampler.is_water(sim.world.world_seed, mx, mz): continue
				var mid := sim.world.new_id("c")
				var mhp := int(minion_def.get("hp", 10))
				var minion := {"id": mid, "type": str(sm["type"]), "pos": Vector3(mx, TerrainSampler.height_at(sim.world.world_seed, mx, mz), mz), "hp": mhp, "max_hp": mhp, "alive": true,
					"owner": "", "tamed": false, "map_id": int(creature.get("map_id", 1)), "provoked": true}
				sim.world.creatures[mid] = minion
				sim.emit_event({"type": Ids.EVT_CREATURE_SPAWNED, "creature": minion.duplicate(true)})
		sim.emit_event({"type": "creature_phase", "creature": cid, "phase": i + 2})

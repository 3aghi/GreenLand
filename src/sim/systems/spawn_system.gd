# STATUS: DONE
# PHASE: 2
# DEPENDS: sim/simulation.gd
# SPEC: Periodically spawns biome-weighted creatures near players with day/night and water checks.
class_name SpawnSystem
extends SimSystem

const SPAWN_INTERVAL_TICKS := 200
const MAX_CREATURES := 36
const NIGHT_SPAWN_MULT := 2  # more dangerous at night like Utopia Origin

func tick(sim: Simulation, _dt: float) -> void:
	if sim.world.tick % SPAWN_INTERVAL_TICKS != 0 or _alive_count(sim) >= MAX_CREATURES: return
	var night := TimeSystem.is_night(sim.world.hour)
	var attempts_extra := NIGHT_SPAWN_MULT if night else 1
	for pid in sim.world.players:
		if _alive_count(sim) >= MAX_CREATURES: return
		var player: Dictionary = sim.world.players[pid]
		if not bool(player.get("online", true)): continue
		for attempt in (3 * attempts_extra if night else 3):
			var angle := sim.rng.randf_range(0.0, TAU)
			var distance := sim.rng.randf_range(18.0, 34.0)
			var ppos: Vector3 = player.get("pos", Vector3.ZERO)
			var x := ppos.x + cos(angle) * distance
			var z := ppos.z + sin(angle) * distance
			if TerrainSampler.is_water(sim.world.world_seed, x, z): continue
			if TerrainSampler.slope_at(sim.world.world_seed, x, z) > 0.8: continue
			var map_id := int(player.get("map_id", 1))
			var map_profile: Dictionary = sim.data.get_def("maps", str(map_id))
			var profile_biome := str(map_profile.get("biome", ""))
			var biome := profile_biome if sim.data.has_def("biomes", profile_biome) else TerrainSampler.biome_at(sim.world.world_seed, x, z)
			var weights: Dictionary = sim.data.get_def("biomes", biome).get("creatures", {})
			var creature_id := _choose(sim, weights)
			if night and sim.rng.randf() < 0.35:
				creature_id = "skeleton" if sim.rng.randf() < 0.5 else "imp"
			if creature_id.is_empty(): continue
			var def := sim.data.get_def("creatures", creature_id)
			if bool(def.get("night_only", false)) and not TimeSystem.is_night(sim.world.hour): continue
			var id := sim.world.new_id("c")
			var creature := {"id": id, "type": creature_id, "pos": Vector3(x, TerrainSampler.height_at(sim.world.world_seed, x, z), z), "hp": int(def.get("hp", 10)), "max_hp": int(def.get("hp", 10)), "alive": true, "owner": "", "tamed": false, "map_id": int(player.get("map_id", 1))}
			sim.world.creatures[id] = creature
			sim.emit_event({"type": Ids.EVT_CREATURE_SPAWNED, "creature": creature.duplicate(true)})
			break

func _choose(sim: Simulation, weights: Dictionary) -> String:
	var total := 0.0
	for key in weights: total += float(weights[key])
	if total <= 0.0: return ""
	var roll := sim.rng.randf() * total
	for key in weights:
		roll -= float(weights[key])
		if roll <= 0.0: return str(key)
	return str(weights.keys()[0])

func _alive_count(sim: Simulation) -> int:
	var count := 0
	for creature_id in sim.world.creatures:
		var c: Dictionary = sim.world.creatures[creature_id]
		if bool(c.get("alive", true)) and not c.has("habitat"): count += 1   # authored habitat creatures do not use the ambient cap
	return count

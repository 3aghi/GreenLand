# STATUS: DONE
# PHASE: 3
# DEPENDS: sim/creature_medium.gd, sim/seabed.gd, sim/modules/dive_system.gd
# SPEC: Sea life around players who are at, in or under water. Every SPAWN_TICKS: for each online player within WATCH_M of water,
#   top up to LOCAL_CAP wild water creatures within AREA_M (creature def `spawn.water {min_depth, max_depth, weight}` chooses what fits the
#   depth), at 20-45 m. A diver at depth >= BOSS_DEPTH may meet the KRAKEN (one per map, BOSS_RESPAWN_S after it dies). The world keeps at
#   most WORLD_CAP ambient sea creatures: the one farthest from every player is retired (alive=false, no loot) to make room.
#   Everything spawned here carries habitat "open_sea" so SpawnSystem's land cap ignores it.
class_name AquaticSpawnSystem
extends SimSystem

const SPAWN_TICKS := 80
const WATCH_M := 30.0
const AREA_M := 120.0
const LOCAL_CAP := 6
const WORLD_CAP := 28
const BOSS_DEPTH := 9.0
const BOSS_RESPAWN_S := 900.0
const HABITAT := "open_sea"

func tick(sim: Simulation, _dt: float) -> void:
	if sim.world.tick % SPAWN_TICKS != 0: return
	for pid in sim.world.players:
		var p: Dictionary = sim.world.players[pid]
		if not bool(p.get("online", true)) or float(p.get("hp", 1.0)) <= 0.0: continue
		var pos: Vector3 = p["pos"]
		if not DiveSystem.water_nearby(sim.world.world_seed, pos.x, pos.z) and not DiveSystem.is_diving(p): continue
		var mid := int(p.get("map_id", 1))
		if DiveSystem.is_diving(p) and Seabed.depth_at(sim.world.world_seed, pos.x, pos.z) >= BOSS_DEPTH: _maybe_boss(sim, pos, mid)
		if _local_count(sim, pos, mid) >= LOCAL_CAP: continue
		_spawn_one(sim, pos, mid)

func _local_count(sim: Simulation, pos: Vector3, mid: int) -> int:
	var n := 0
	for cid in sim.world.creatures:
		var c: Dictionary = sim.world.creatures[cid]
		if str(c.get("habitat", "")) != HABITAT or not bool(c.get("alive", true)) or int(c.get("map_id", 1)) != mid: continue
		var cp: Vector3 = c["pos"]
		if Vector2(cp.x - pos.x, cp.z - pos.z).length() <= AREA_M: n += 1
	return n

static func weights_at(data: GameData, depth: float) -> Dictionary:
	var out := {}
	var all: Dictionary = data.tables["creatures"]
	for id in all:
		var w: Dictionary = (all[id] as Dictionary).get("spawn", {}).get("water", {})
		if w.is_empty() or bool((all[id] as Dictionary).get("boss", false)): continue
		if depth >= float(w.get("min_depth", 0.0)) and depth <= float(w.get("max_depth", 99.0)): out[id] = float(w.get("weight", 1.0))
	return out

func _spawn_one(sim: Simulation, pos: Vector3, mid: int) -> void:
	for attempt in 6:
		var a := sim.rng.randf_range(0.0, TAU)
		var d := sim.rng.randf_range(20.0, 45.0)
		var x := pos.x + cos(a) * d
		var z := pos.z + sin(a) * d
		if not TerrainSampler.is_water(sim.world.world_seed, x, z): continue
		var depth := Seabed.depth_at(sim.world.world_seed, x, z)
		var weights := weights_at(sim.data, depth)
		var type := _choose(sim, weights)
		if type.is_empty(): continue
		_make(sim, type, x, z, mid, false)
		return

func _maybe_boss(sim: Simulation, pos: Vector3, mid: int) -> void:
	var key := "kraken_next@%d" % mid
	var flags: Dictionary = sim.world.flags
	if int(flags.get(key, 0)) > sim.world.tick: return
	for cid in sim.world.creatures:
		var c: Dictionary = sim.world.creatures[cid]
		if str(c.get("type", "")) == "kraken" and bool(c.get("alive", true)) and int(c.get("map_id", 1)) == mid: return
	var a := sim.rng.randf_range(0.0, TAU)
	var x := pos.x + cos(a) * 38.0
	var z := pos.z + sin(a) * 38.0
	if not TerrainSampler.is_water(sim.world.world_seed, x, z) or Seabed.depth_at(sim.world.world_seed, x, z) < BOSS_DEPTH: return
	_make(sim, "kraken", x, z, mid, true)
	flags[key] = sim.world.tick + int(BOSS_RESPAWN_S * Simulation.TICK_RATE)

func _make(sim: Simulation, type: String, x: float, z: float, mid: int, boss_home: bool) -> void:
	_retire_surplus(sim)
	var def := sim.data.get_def("creatures", type)
	if def.is_empty(): return
	var id := sim.world.new_id("c")
	var hp := int(def.get("hp", 10))
	var c := {"id": id, "type": type, "hp": hp, "max_hp": hp, "alive": true, "owner": "", "tamed": false, "map_id": mid, "habitat": HABITAT}
	c["pos"] = CreatureMedium.place(c, def, sim.world.world_seed, x, z)
	if boss_home or bool(def.get("boss", false)):
		c["home"] = Vector3(x, 0.0, z)
		c["leash"] = 70.0
		c["boss"] = true
	sim.world.creatures[id] = c
	sim.emit_event({"type": Ids.EVT_CREATURE_SPAWNED, "creature": c.duplicate(true)})

func _retire_surplus(sim: Simulation) -> void:
	var ambient: Array = []
	for cid in sim.world.creatures:
		var c: Dictionary = sim.world.creatures[cid]
		if str(c.get("habitat", "")) == HABITAT and bool(c.get("alive", true)) and not bool(c.get("tamed", false)) and not bool(c.get("boss", false)): ambient.append(str(cid))
	if ambient.size() < WORLD_CAP: return
	var worst := ""
	var worst_d := -1.0
	for cid in ambient:
		var cp: Vector3 = sim.world.creatures[cid]["pos"]
		var nearest := INF
		for pid in sim.world.players:
			var pp: Vector3 = (sim.world.players[pid] as Dictionary).get("pos", Vector3.ZERO)
			nearest = minf(nearest, Vector2(pp.x - cp.x, pp.z - cp.z).length())
		if nearest > worst_d:
			worst_d = nearest
			worst = cid
	if worst.is_empty(): return
	sim.world.creatures[worst]["alive"] = false
	sim.emit_event({"type": Ids.EVT_CREATURE_DIED, "creature": worst, "silent": true})

func _choose(sim: Simulation, weights: Dictionary) -> String:
	var total := 0.0
	for k in weights: total += float(weights[k])
	if total <= 0.0: return ""
	var roll := sim.rng.randf() * total
	for k in weights:
		roll -= float(weights[k])
		if roll <= 0.0: return str(k)
	return str(weights.keys()[0])

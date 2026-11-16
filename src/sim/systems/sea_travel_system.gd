# STATUS: DONE
# PHASE: 9
# DEPENDS: sim/terrain_sampler.gd, sim/world_def.gd, building_system.gd (dock interaction), movement_system.gd
# SPEC: Reaching the other islands of the canonical world.
#   * Every island gets harbour docks (building "boat_dock") on its coast facing its two nearest neighbours,
#     and every `beacon` landmark of data/world.json gets a beacon + portal stall (so discovered beacons
#     fast-travel between islands). Seeded once per world (flag sea_world_v1); older saves get them on load.
#   * Interacting with a dock boards a boat: player.vehicle = "boat", the player is placed on the water next
#     to the dock and may move over water at BOAT_SPEED (MovementSystem). Moving the boat into the shore, or
#     interacting with a dock while sailing, disembarks. Boats cannot enter land otherwise.
class_name SeaTravelSystem
extends SimSystem

const FLAG := "sea_world_v1"
const DOCKS_PER_ISLAND := 2

func tick(sim: Simulation, _dt: float) -> void:
	if not bool(sim.world.flags.get(FLAG, false)): ensure_world(sim)

static func ensure_world(sim: Simulation) -> void:
	sim.world.flags[FLAG] = true
	var seed_value: int = sim.world.world_seed
	TerrainSampler.warm_up()
	var count := TerrainSampler.island_count()
	for i in count:
		var c := TerrainSampler.island_center(i)
		# Neighbours sorted by distance between centres.
		var others: Array = []
		for j in count:
			if j != i: others.append({"j": j, "d": c.distance_to(TerrainSampler.island_center(j))})
		others.sort_custom(func(a, b): return a["d"] < b["d"])
		for n in mini(DOCKS_PER_ISLAND, others.size()):
			var target := TerrainSampler.island_center(int(others[n]["j"]))
			var coast := TerrainSampler.coast_along(seed_value, i, c - target)   # approach from the neighbour's side
			if coast.is_empty(): continue
			_place_dock(sim, TerrainSampler.island_id(i), coast["land"], coast["sea"], TerrainSampler.island_id(int(others[n]["j"])))
	var world := WorldDef.load_default()
	for lm in world.landmarks():
		if str(lm["kind"]) != "beacon" or str(lm["id"]) == "lm_world_beacon": continue
		var land := TerrainSampler.nearest_land(seed_value, float(lm["pos"][0]), float(lm["pos"][1]), 3000.0, 1.5)
		if land == Vector2.INF: continue
		_place_beacon(sim, str(lm["id"]), land)

static func _structure(sim: Simulation, building_id: String, x: float, z: float, extra: Dictionary) -> String:
	var id := sim.world.new_id("s")
	var st := {
		"id": id, "building_id": building_id, "type": building_id, "owner": "",
		"pos": Vector3(x, TerrainSampler.height_at(sim.world.world_seed, x, z), z), "yaw": 0.0, "hp": 999,
		"born_tick": sim.world.tick, "map_id": 0, "harvest": 0, "last_produce_tick": sim.world.tick,
	}
	st.merge(extra, true)
	sim.world.structures[id] = st
	sim.emit_event({"type": Ids.EVT_STRUCTURE_PLACED, "structure": st.duplicate(true)})
	return id

static func _place_dock(sim: Simulation, island: String, land: Vector2, sea: Vector2, towards: String) -> void:
	_structure(sim, "boat_dock", land.x, land.y, {"sea_pos": Vector3(sea.x, Rules.BOAT_WATER_Y, sea.y), "island": island, "towards": towards, "world_dock": true})

static func _place_beacon(sim: Simulation, landmark_id: String, land: Vector2) -> void:
	_structure(sim, "beacon", land.x, land.y, {"landmark": landmark_id})
	var sx := land.x + 8.0
	var sz := land.y + 4.0
	if TerrainSampler.height_at(sim.world.world_seed, sx, sz) < 1.0: sx = land.x - 8.0
	_structure(sim, "portal_shop", sx, sz, {"shop_id": "portal_vendor"})

static func is_sailing(player: Dictionary) -> bool:
	return str(player.get("vehicle", "")) == "boat"

## Interaction with a dock structure: board when on foot, disembark when sailing.
static func interact_dock(sim: Simulation, pid: String, structure: Dictionary) -> Dictionary:
	var player: Dictionary = sim.world.players[pid]
	var seed_value: int = sim.world.world_seed
	if is_sailing(player):
		var land: Vector3 = structure.get("pos", Vector3.ZERO)
		player["vehicle"] = ""
		player["pos"] = Vector3(land.x, TerrainSampler.height_at(seed_value, land.x, land.z), land.z)
		_sync(sim, pid, player, "You step onto the dock.")
		return Simulation.ok()
	if not str(player.get("mount_id", "")).is_empty(): return Simulation.fail("already_mounted")
	var sea: Vector3 = structure.get("sea_pos", Vector3.INF)
	if sea == Vector3.INF:
		# Player-built dock: find open water within 60 m.
		var base: Vector3 = structure.get("pos", Vector3.ZERO)
		for r: float in [8.0, 16.0, 30.0, 45.0, 60.0]:
			for k in 12:
				var a := TAU * float(k) / 12.0
				var px := base.x + cos(a) * r
				var pz := base.z + sin(a) * r
				if TerrainSampler.is_water(seed_value, px, pz):
					sea = Vector3(px, Rules.BOAT_WATER_Y, pz)
					break
			if sea != Vector3.INF: break
		if sea == Vector3.INF: return Simulation.fail("no_water")
	player["vehicle"] = "boat"
	player["pos"] = sea
	player["on_raft"] = false
	_sync(sim, pid, player, "You board the boat. Sail into a shore to land.")
	return Simulation.ok()

static func _sync(sim: Simulation, pid: String, player: Dictionary, text: String) -> void:
	player["last_move_tick"] = sim.world.tick
	sim.emit_event({"type": Ids.EVT_PLAYER_STATE, "player": pid, "fields": {"vehicle": str(player.get("vehicle", ""))}, "to": pid})
	sim.emit_event({"type": Ids.EVT_PLAYER_TELEPORT, "player": pid, "pos": player["pos"], "yaw": player.get("yaw", 0.0), "to": pid})
	sim.emit_event({"type": "toast", "player": pid, "text": text, "to": pid})

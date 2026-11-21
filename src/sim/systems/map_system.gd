# STATUS: DONE
# PHASE: 8
# DEPENDS: data/maps.json, beacon_system.gd, world_generator.gd
# SPEC: Thirteen parallel maps (1–13). Resources use each map's seed and optional regional biome profile.
#   Players travel between maps only via portal (CMD_MAP_TRAVEL). Gathering/combat targets
#   must share the player's map_id.
class_name MapSystem
extends SimSystem

const MAP_COUNT := 13

func setup(sim: Simulation) -> void:
	sim.register_command(Ids.CMD_MAP_TRAVEL, _cmd_travel)
	if not sim.world.flags.has("maps_seeded"):
		_seed_map_portals(sim)

func _seed_map_portals(sim: Simulation) -> void:
	sim.world.flags["maps_seeded"] = true
	# Hub ring of map portals near spawn (one portal per destination map)
	for mid in range(1, MAP_COUNT + 1):
		var ang := float(mid) / float(MAP_COUNT) * TAU
		var x := cos(ang) * 22.0
		var z := sin(ang) * 22.0
		var id := sim.world.new_id("s")
		sim.world.structures[id] = {
			"id": id,
			"building_id": "map_portal",
			"type": "map_portal",
			"owner": "",
			"pos": Vector3(x, TerrainSampler.height_at(sim.world.world_seed, x, z), z),
			"yaw": 0.0,
			"hp": 999,
			"born_tick": sim.world.tick,
			"target_map": mid,
			"map_id": 0,  # visible from every map as hub markers — use 0 = global hub
			"harvest": 0,
			"last_produce_tick": sim.world.tick
		}
		sim.emit_event({"type": Ids.EVT_STRUCTURE_PLACED, "structure": sim.world.structures[id].duplicate(true)})
	# Generate resources for all maps near spawn so each has its own stock
	for mid in range(1, MAP_COUNT + 1):
		sim.world.flags["gen_map_id"] = mid
		WorldGenerator.generate_initial(sim)
	sim.world.flags["gen_map_id"] = 1

func _cmd_travel(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var dest := int(cmd.get("map_id", 0))
	if dest < 1 or dest > MAP_COUNT:
		return Simulation.fail("bad_map")
	var player: Dictionary = sim.world.players[pid]
	var cur := int(player.get("map_id", 1))
	if dest == cur:
		return Simulation.fail("already_here")
	# Must be near a map portal (or any beacon) to travel
	var pos: Vector3 = player.get("pos", Vector3.ZERO)
	var near := false
	for sid in sim.world.structures:
		var st: Dictionary = sim.world.structures[sid]
		var bid := str(st.get("building_id", ""))
		if bid != "map_portal" and bid != "beacon":
			continue
		var spos: Vector3 = st.get("pos", Vector3.ZERO)
		if Vector2(pos.x - spos.x, pos.z - spos.z).length() <= Rules.INTERACT_REACH + 3.0:
			near = true
			break
	if not near:
		return Simulation.fail("not_at_portal")
	var def := sim.data.get_def("maps", str(dest))
	var required_level := int(def.get("recommended_level", 1))
	if int(player.get("level", 1)) < required_level:
		return Simulation.fail("map_level_too_low")
	var cost := int(def.get("portal_cost", 3))
	if cost > 0 and not InventoryOps.remove(player["inv"], "coin", cost):
		return Simulation.fail("missing_coins")
	player["map_id"] = dest
	var visited: Dictionary = player.get("visited_maps", {})
	visited[str(dest)] = true
	player["visited_maps"] = visited
	var visits: Dictionary = player.get("map_visits", {})
	var previous_visits := int(visits.get(str(dest), 1 if visited.has(str(dest)) and not visits.has(str(dest)) else 0))
	visits[str(dest)] = previous_visits + 1
	player["map_visits"] = visits
	# Land near that map's portal on the hub ring
	var ang := float(dest) / float(MAP_COUNT) * TAU
	var x := cos(ang) * 27.0
	var z := sin(ang) * 27.0  # just outside the portal ring so the camera isn't behind a hub wall
	player["pos"] = Vector3(x, TerrainSampler.height_at(sim.world.world_seed, x, z), z)
	player["last_move_tick"] = sim.world.tick
	sim.world.flags["gen_map_id"] = dest
	WorldGenerator.ensure_around(sim, player["pos"], 2)
	sim.world.flags["gen_map_id"] = dest
	sim.emit_event({"type": Ids.EVT_PLAYER_STATE, "player": pid, "fields": {"map_id": dest, "visited_maps": visited.duplicate(true), "map_visits": visits.duplicate(true)}, "to": pid})
	sim.emit_event({"type": Ids.EVT_PLAYER_TELEPORT, "player": pid, "pos": player["pos"], "yaw": player.get("yaw", 0.0), "to": pid})
	if cost > 0:
		sim.emit_event({"type": Ids.EVT_INVENTORY, "player": pid, "inv": player["inv"].duplicate(true), "hotbar": player.get("hotbar", []).duplicate(true), "to": pid})
	sim.emit_event({"type": "toast", "player": pid, "text": "Arrived: Map %d — %s" % [dest, str(def.get("display_name", ""))], "to": pid})
	return Simulation.ok()

static func same_map(a: Dictionary, b: Dictionary) -> bool:
	# map_id 0 structures = global hub visible on all maps
	var am := int(a.get("map_id", 1))
	var bm := int(b.get("map_id", 1))
	if am == 0 or bm == 0:
		return true
	return am == bm

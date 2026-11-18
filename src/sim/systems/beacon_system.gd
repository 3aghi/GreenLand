# STATUS: DONE
# PHASE: 7
# DEPENDS: building_system.gd, data/buildings.json ("beacon": true), data/progression.json ("beacons")
# SPEC: Fast travel like Utopia's beacon towers. Four world beacons are seeded once (flags.beacons_seeded);
#   players can also build their own. Walking within discover_radius of a beacon discovers it
#   (player["beacons"] = [structure ids]). Interacting with a beacon opens the travel list
#   (EVT_BEACON_MENU); CMD_BEACON_TRAVEL {structure_id} teleports to a discovered beacon for coins.
class_name BeaconSystem
extends SimSystem

const WORLD_BEACONS := [Vector2(90, 40), Vector2(-110, 70), Vector2(100, -170), Vector2(-90, -150), Vector2(190, 70), Vector2(-200, -20), Vector2(0, 200), Vector2(-120, 190)]

func setup(sim: Simulation) -> void:
	sim.register_command(Ids.CMD_BEACON_TRAVEL, _cmd_travel)

func _seed_world_beacons(sim: Simulation) -> void:
	sim.world.flags["beacons_seeded"] = true
	for xz in WORLD_BEACONS:
		var x: float = xz.x
		var z: float = xz.y
		# Nudge off water so the tower always stands on land.
		var tries := 0
		while TerrainSampler.is_water(sim.world.world_seed, x, z) and tries < 20:
			x += 6.0
			tries += 1
		var id := sim.world.new_id("s")
		sim.world.structures[id] = {"id": id, "building_id": "beacon", "type": "beacon", "owner": "", "pos": Vector3(x, TerrainSampler.height_at(sim.world.world_seed, x, z), z), "yaw": 0.0, "hp": 999, "born_tick": sim.world.tick, "last_produce_tick": sim.world.tick, "harvest": 0}
		sim.emit_event({"type": Ids.EVT_STRUCTURE_PLACED, "structure": sim.world.structures[id].duplicate(true)})
		# Portal shop stall next to the beacon (safe zone + trading)
		var sx := x + 8.0
		var sz := z + 4.0
		if TerrainSampler.is_water(sim.world.world_seed, sx, sz):
			sx = x - 8.0
		var shop_id := sim.world.new_id("s")
		sim.world.structures[shop_id] = {
			"id": shop_id,
			"building_id": "portal_shop",
			"type": "portal_shop",
			"owner": "",
			"pos": Vector3(sx, TerrainSampler.height_at(sim.world.world_seed, sx, sz), sz),
			"yaw": 0.0,
			"hp": 999,
			"born_tick": sim.world.tick,
			"shop_id": "portal_vendor",
			"last_produce_tick": sim.world.tick,
			"harvest": 0
		}
		sim.emit_event({"type": Ids.EVT_STRUCTURE_PLACED, "structure": sim.world.structures[shop_id].duplicate(true)})
		var npcs: Dictionary = sim.world.flags.get("npcs", {})
		npcs["portal_" + shop_id] = {"id": "portal_" + shop_id, "shop_id": "portal_vendor", "pos": sim.world.structures[shop_id]["pos"], "safe_zone": true}
		sim.world.flags["npcs"] = npcs

func tick(sim: Simulation, _dt: float) -> void:
	if not bool(sim.world.flags.get("beacons_seeded", false)): _seed_world_beacons(sim)
	if sim.world.tick % Simulation.TICK_RATE != 0: return
	var radius := float(sim.data.get_def("progression", "beacons").get("discover_radius", 8.0))
	for pid in sim.world.players:
		var player: Dictionary = sim.world.players[pid]
		if not bool(player.get("online", true)): continue
		var pos: Vector3 = player.get("pos", Vector3.ZERO)
		var known: Array = player.get("beacons", [])
		for sid in sim.world.structures:
			var st: Dictionary = sim.world.structures[sid]
			if not _is_beacon(sim, st) or known.has(str(sid)): continue
			var spos: Vector3 = st.get("pos", Vector3.ZERO)
			if Vector2(pos.x - spos.x, pos.z - spos.z).length() > radius: continue
			known.append(str(sid))
			player["beacons"] = known
			player["xp"] = int(player.get("xp", 0)) + 15
			SkillSystem.add_xp(player, "survival", 15)
			sim.emit_event({"type": Ids.EVT_DISCOVERED, "player": str(pid), "discovery": "beacon:" + str(sid), "xp": 15, "to": str(pid)})
			sim.emit_event({"type": Ids.EVT_PLAYER_STATE, "player": str(pid), "fields": {"beacons": known.duplicate()}, "to": str(pid)})


		sync_points(sim, str(pid), player)

		# Track sanctuary status for nametag / UI (white name in safe zone)
		var was_safe := bool(player.get("in_safe_zone", false))
		var now_safe := PvpSystem.is_in_safe_zone(sim, pos)
		if now_safe != was_safe:
			player["in_safe_zone"] = now_safe
			sim.emit_event({"type": Ids.EVT_PLAYER_STATE, "player": str(pid), "fields": {"in_safe_zone": now_safe}, "to": str(pid)})

## player["beacon_points"] = {structure id: Vector3}: where each discovered portal is, so the client map can draw and
## travel to portals that are far outside the streamed/visible area (the client mirror only holds nearby structures).
static func sync_points(sim: Simulation, pid: String, player: Dictionary) -> void:
	var points: Dictionary = player.get("beacon_points", {})
	var changed := false
	for sid in player.get("beacons", []):
		if points.has(str(sid)) or not sim.world.structures.has(str(sid)): continue
		points[str(sid)] = sim.world.structures[str(sid)].get("pos", Vector3.ZERO)
		changed = true
	if changed:
		player["beacon_points"] = points
		sim.emit_event({"type": Ids.EVT_PLAYER_STATE, "player": pid, "fields": {"beacon_points": points.duplicate()}, "to": pid})

static func _is_beacon(sim: Simulation, structure: Dictionary) -> bool:
	return bool(sim.data.get_def("buildings", str(structure.get("building_id", ""))).get("beacon", false))

## Called from BuildingSystem._cmd_interact when the target is a beacon.
static func open_menu(sim: Simulation, pid: String, structure: Dictionary) -> Dictionary:
	var player: Dictionary = sim.world.players[pid]
	var known: Array = player.get("beacons", [])
	var sid := str(structure.get("id", ""))
	if not known.has(sid):
		known.append(sid)
		player["beacons"] = known
		sim.emit_event({"type": Ids.EVT_PLAYER_STATE, "player": pid, "fields": {"beacons": known.duplicate()}, "to": pid})
	var list: Array = []
	for other in known:
		if not sim.world.structures.has(str(other)): continue
		list.append({"id": str(other), "pos": sim.world.structures[str(other)].get("pos", Vector3.ZERO)})
	sim.emit_event({"type": Ids.EVT_BEACON_MENU, "player": pid, "from": sid, "beacons": list, "to": pid})
	return Simulation.ok()

func _cmd_travel(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var dest_id := str(cmd.get("structure_id", ""))
	var player: Dictionary = sim.world.players[pid]
	if not (player.get("beacons", []) as Array).has(dest_id) or not sim.world.structures.has(dest_id): return Simulation.fail("beacon_unknown")
	var cfg := sim.data.get_def("progression", "beacons")
	if sim.world.tick < int(player.get("travel_ready_tick", 0)): return Simulation.fail("cooldown")
	var pos: Vector3 = player.get("pos", Vector3.ZERO)
	# Map travel allowed to any discovered beacon; slight surcharge if not standing at a portal
	var near_any := false
	for sid in sim.world.structures:
		var st: Dictionary = sim.world.structures[sid]
		if not _is_beacon(sim, st): continue
		var spos: Vector3 = st.get("pos", Vector3.ZERO)
		if Vector2(pos.x - spos.x, pos.z - spos.z).length() <= Rules.INTERACT_REACH + 2.0:
			near_any = true
			break
	var dest: Vector3 = sim.world.structures[dest_id].get("pos", Vector3.ZERO)
	var dist := Vector2(pos.x - dest.x, pos.z - dest.z).length()
	if dist < 3.0: return Simulation.fail("already_here")
	var cost := int(cfg.get("base_cost", 2)) + mini(int(dist / 50.0) * int(cfg.get("cost_per_50m", 1)), int(cfg.get("max_distance_cost", 60)))
	if not near_any:
		cost += int(cfg.get("remote_surcharge", 5))
	if not InventoryOps.remove(player["inv"], "coin", cost): return Simulation.fail("missing_coins")
	player["pos"] = Vector3(dest.x + 2.0, TerrainSampler.height_at(sim.world.world_seed, dest.x + 2.0, dest.z), dest.z)
	player["last_move_tick"] = sim.world.tick
	player["travel_ready_tick"] = sim.world.tick + int(float(cfg.get("travel_cooldown_s", 10.0)) * Simulation.TICK_RATE)
	sim.emit_event({"type": Ids.EVT_PLAYER_TELEPORT, "player": pid, "pos": player["pos"], "yaw": player.get("yaw", 0.0), "to": pid})
	sim.emit_event({"type": Ids.EVT_INVENTORY, "player": pid, "inv": player["inv"].duplicate(true), "hotbar": player.get("hotbar", []).duplicate(true), "to": pid})
	return Simulation.ok()

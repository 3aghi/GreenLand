# STATUS: DONE
# PHASE: 0
# DEPENDS: src/sim/sim_system.gd, src/sim/loot_roller.gd, src/sim/inventory_ops.gd, src/sim/rules.gd
# SPEC: Command 'gather' {node_id}. One hit removes 1 hp from a resource node (tree, rock, bush...).
#   At 0 hp the node is depleted, loot from its data/resource_nodes.json loot_table goes to the
#   player and the node respawns after respawn_seconds. Phase 1 adds tool requirements and
#   damage scaling (axe on trees, pickaxe on rocks) plus gathering xp.
class_name GatherSystem
extends SimSystem

func setup(sim: Simulation) -> void:
	sim.register_command(Ids.CMD_GATHER, _cmd_gather)
	sim.register_command(Ids.CMD_CLIMB, _cmd_climb)

func tick(sim: Simulation, _dt: float) -> void:
	var w := sim.world
	if w.tick % Simulation.TICK_RATE != 0:
		return
	for nid in w.nodes:
		var n: Dictionary = w.nodes[nid]
		if not n["alive"] and w.tick >= int(n["respawn_tick"]):
			n["alive"] = true
			n["hp"] = n["max_hp"]
			sim.emit_event({"type": Ids.EVT_NODE_RESPAWNED, "node": nid})

func _cmd_gather(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var w := sim.world
	var nid := str(cmd.get("node_id", ""))
	if not w.nodes.has(nid):
		return Simulation.fail("no_such_node")
	var n: Dictionary = w.nodes[nid]
	if not n["alive"]:
		return Simulation.fail("depleted")
	var p: Dictionary = w.players[pid]
	# Resources belong to a map (1-10); only gather on your current map
	if int(n.get("map_id", 1)) != int(p.get("map_id", 1)):
		return Simulation.fail("wrong_map")
	var ppos: Vector3 = p["pos"]
	var npos: Vector3 = n["pos"]
	if Vector2(ppos.x, ppos.z).distance_to(Vector2(npos.x, npos.z)) > Rules.GATHER_REACH:
		return Simulation.fail("too_far")
	if not SurvivalSystem.spend_stamina(p, Rules.STAMINA_GATHER_COST):
		return Simulation.fail("no_stamina")
	var node_def := sim.data.get_def("resource_nodes", str(n["type"]))
	if bool(node_def.get("night_only", false)) and not TimeSystem.is_night(w.hour): return Simulation.fail("night_only")
	# Rarity rules (data-driven): "weather": [..] = only while it is that weather; "min_gathering": gathering skill level needed.
	var weather_rule: Array = node_def.get("weather", [])
	if not weather_rule.is_empty() and str(w.flags.get("weather", "clear")) not in weather_rule: return Simulation.fail("wrong_weather")
	if int(p.get("skills", {}).get("gathering", 1)) < int(node_def.get("min_gathering", 1)): return Simulation.fail("skill_too_low")
	if bool(node_def.get("underwater", false)):
		if not TerrainSampler.is_water(w.world_seed, ppos.x, ppos.z): return Simulation.fail("need_water")
		if absf(ppos.y - npos.y) > Rules.GATHER_REACH_V: return Simulation.fail("too_far")      # a diver must be level with the seabed node
	var required_tool := str(node_def.get("tool", ""))
	var tool_power := 1
	if not required_tool.is_empty():
		var tool_id := str(p.get("equip", {}).get("tool", ""))
		var tool_def := sim.data.get_def("items", tool_id)
		# New survivors can slowly harvest trees by hand. Proper axes remain much faster.
		var barehand_wood := required_tool == "axe" and tool_id.is_empty()
		if not barehand_wood:
			if tool_def.is_empty() or str(tool_def.get("tool", "")) != required_tool: return Simulation.fail("need_tool")
			if int(tool_def.get("tier", 0)) < int(node_def.get("tool_tier", 0)): return Simulation.fail("tool_tier_too_low")
			tool_power = maxi(1, int(tool_def.get("power", 1)))
	n["hp"] = int(n["hp"]) - tool_power
	if not required_tool.is_empty() and not (required_tool == "axe" and str(p.get("equip", {}).get("tool", "")).is_empty()):
		ProgressionSystem.wear(sim, pid, "tool")
	p["xp"] = int(p.get("xp", 0)) + 1
	SkillSystem.add_xp(p, "gathering", 1)
	if int(n["hp"]) > 0:
		sim.emit_event({"type": Ids.EVT_NODE_DAMAGED, "node": nid, "hp": n["hp"]})
		return Simulation.ok()
	n["alive"] = false
	var respawn_s := float(node_def.get("respawn_seconds", 90.0))
	n["respawn_tick"] = w.tick + int(respawn_s * Simulation.TICK_RATE)
	var drops := LootRoller.roll(sim, str(node_def.get("loot_table", "")))
	var gathered: Dictionary = p.get("gathered", {})
	for item_id in drops:
		InventoryOps.add(p["inv"], str(item_id), int(drops[item_id]))
		gathered[str(item_id)] = int(gathered.get(str(item_id), 0)) + int(drops[item_id])
	p["gathered"] = gathered
	sim.emit_event({"type": Ids.EVT_NODE_DEPLETED, "node": nid, "respawn_tick": n["respawn_tick"]})
	sim.emit_event({"type": Ids.EVT_INVENTORY, "player": pid, "inv": p["inv"].duplicate(), "gained": drops, "to": pid})
	return Simulation.ok()


## Utopia-style: climb a tree to escape night predators (bear/wolf).
func _cmd_climb(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var player: Dictionary = sim.world.players[pid]
	var pos: Vector3 = player.get("pos", Vector3.ZERO)
	var nid := str(cmd.get("node_id", ""))
	var target: Dictionary = {}
	if not nid.is_empty() and sim.world.nodes.has(nid):
		target = sim.world.nodes[nid]
	else:
		var best_d := Rules.GATHER_REACH + 1.0
		for id in sim.world.nodes:
			var n: Dictionary = sim.world.nodes[id]
			if not bool(n.get("alive", true)): continue
			if int(n.get("map_id", 1)) != int(player.get("map_id", 1)): continue
			var t := str(n.get("type", ""))
			if not ("tree" in t or t.ends_with("_tree") or t in ["oak", "pine", "apple_tree"]): continue
			var npos: Vector3 = n.get("pos", Vector3.ZERO)
			var d := Vector2(pos.x - npos.x, pos.z - npos.z).length()
			if d < best_d:
				best_d = d
				target = n
				nid = str(id)
	if target.is_empty():
		return Simulation.fail("no_tree")
	var tpos: Vector3 = target.get("pos", Vector3.ZERO)
	if Vector2(pos.x - tpos.x, pos.z - tpos.z).length() > Rules.GATHER_REACH + 0.5:
		return Simulation.fail("too_far")
	if not SurvivalSystem.spend_stamina(player, 10.0):
		return Simulation.fail("no_stamina")
	player["climbing"] = true
	player["climb_node"] = nid
	player["pos"] = Vector3(tpos.x, tpos.y + Rules.CLIMB_HEIGHT, tpos.z)
	player["last_move_tick"] = sim.world.tick
	sim.emit_event({"type": Ids.EVT_PLAYER_TELEPORT, "player": pid, "pos": player["pos"], "yaw": player.get("yaw", 0.0), "to": pid})
	sim.emit_event({"type": Ids.EVT_PLAYER_STATE, "player": pid, "fields": {"climbing": true, "stamina": player.get("stamina", 0.0)}, "to": pid})
	sim.emit_event({"type": "toast", "player": pid, "text": "Climbed a tree — wait out the danger", "to": pid})
	return Simulation.ok()

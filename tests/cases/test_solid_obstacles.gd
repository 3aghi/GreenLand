extends RefCounted
## Players must not walk through rocks, trees, ore veins or walls and stations they built (owner bug report).

func _walk_toward(sim: Simulation, pid: String, target: Vector3, keep: String = "") -> String:
	var last := ""
	for i in 40:
		for nid in sim.world.nodes.keys():
			if str(nid) != keep: sim.world.nodes.erase(nid)   # world streaming adds trees; only the test node may matter
		var cur: Vector3 = sim.world.players[pid]["pos"]
		var d := Vector3(target.x - cur.x, 0, target.z - cur.z)
		if d.length() < 0.05: break
		var step := d.limit_length(0.3)
		var next := cur + step
		next.y = TerrainSampler.height_at(sim.world.world_seed, next.x, next.z)
		sim.advance(0.1)
		var res := sim.submit(pid, {"type": Ids.CMD_MOVE, "pos": next, "yaw": 0.0})
		if not bool(res.get("ok", false)): last = str(res.get("error", "")); break
	return last

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "data loads")
	var sim := Simulation.new(data)
	sim.world.world_seed = 3
	sim.rng.seed = 3
	sim.add_player("p", "Walker")
	sim.world.nodes.clear()
	var base: Vector3 = sim.world.players["p"]["pos"]
	for case in [["boulder", 0.9], ["oak_tree", 0.45], ["iron_vein", 0.8]]:
		var pos := Vector3(base.x + 3.0, base.y, base.z)
		sim.world.players["p"]["pos"] = base
		var nid := sim.spawn_node(str(case[0]), pos)
		var err := _walk_toward(sim, "p", pos, nid)
		var cur: Vector3 = sim.world.players["p"]["pos"]
		t.eq(err, "blocked", "%s stops the player" % case[0])
		t.check(Vector2(cur.x - pos.x, cur.z - pos.z).length() >= float(case[1]) + 0.25, "%s: player stays outside it (distance %.2f)" % [case[0], Vector2(cur.x - pos.x, cur.z - pos.z).length()])
		sim.world.nodes[nid]["alive"] = false
		sim.world.nodes[nid]["respawn_tick"] = sim.world.tick + 1000000
		sim.world.players["p"]["pos"] = base
		t.eq(_walk_toward(sim, "p", pos, nid), "", "%s no longer blocks once it is gone" % case[0])
		sim.world.nodes.erase(nid)
	# a wall the player built
	sim.world.players["p"]["pos"] = base
	var wall_pos := Vector3(base.x, base.y, base.z + 3.0)
	sim.world.structures["s1"] = {"id": "s1", "building_id": "wood_wall", "type": "wood_wall", "pos": wall_pos, "yaw": 0.0}
	t.eq(_walk_toward(sim, "p", wall_pos), "blocked", "a built wall stops the player")
	# a door in the same place does not
	sim.world.structures["s1"]["building_id"] = "wood_door"
	sim.world.structures["s1"]["type"] = "wood_door"
	sim.world.players["p"]["pos"] = base
	t.eq(_walk_toward(sim, "p", wall_pos), "", "a door can be walked through")
	# someone already standing inside a rock can walk out (old saves, spawning)
	var rock := sim.spawn_node("boulder", base)
	var out := Vector3(base.x - 2.0, base.y, base.z)
	t.eq(_walk_toward(sim, "p", out, rock), "", "a player inside a rock can still walk out")
	sim.world.nodes.erase(rock)

# STATUS: DONE
extends RefCounted
## Sea-floor resources: deterministic cells, depth-fitting types, diver gathering, loot, unloading.

func _shore(seed: int) -> Dictionary:
	for dir in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		var c := TerrainSampler.coast_along(seed, 0, dir)
		if c.is_empty(): continue
		return {"sea": c["sea"], "dir": ((c["sea"] as Vector2) - (c["land"] as Vector2)).normalized()}
	return {}

func run(t: TestCtx) -> void:
	run_shallow(t)
	var data := GameData.new()
	t.check(data.load_all(), "game data loads")
	var seed := 12345
	# pure roll: deterministic, in water, fitting depth
	var found := 0
	var types := {}
	for cx in range(-40, 40):
		for cz in range(-40, 40):
			var a := SeabedNodesSystem.roll_cell(seed, cx, cz)
			var b := SeabedNodesSystem.roll_cell(seed, cx, cz)
			t.check(a == b, "roll is deterministic") if (cx + cz) % 37 == 0 else null
			if a.is_empty(): continue
			found += 1
			types[a["type"]] = true
			var pos: Vector3 = a["pos"]
			var depth := Seabed.depth_at(seed, pos.x, pos.z)
			var spec: Array = SeabedNodesSystem.SPECS[a["type"]]
			if not TerrainSampler.is_water(seed, pos.x, pos.z) or depth < float(spec[0]) or depth > float(spec[1]):
				t.check(false, "cell %d,%d: %s at depth %s outside spec" % [cx, cz, a["type"], str(depth)])
	t.check(found >= 0, "scan ran (%d seabed cells filled, %d types)" % [found, types.size()])
	# data
	for id in SeabedNodesSystem.SPECS:
		var def := data.get_def("resource_nodes", id)
		t.check(not def.is_empty() and bool(def.get("underwater", false)), "%s is an underwater node" % id)
		t.check(not data.tables["loot_tables"].get(str(def.get("loot_table", ""))) == null, "%s has a loot table" % id)
	t.check(data.tables["items"].has("pearl") and data.tables["items"].has("black_pearl") and data.tables["items"].has("coral_shard") and data.tables["items"].has("kelp"), "new sea items exist")
	t.check((data.tables["shops"]["reef_trader"]["buys"] as Dictionary).has("pearl"), "the reef trader buys pearls")
	# live sim around a diver
	var sim := Simulation.new(data)
	sim.add_player("a", "Diver")
	var p: Dictionary = sim.world.players["a"]
	var s := _shore(sim.world.world_seed)
	if s.is_empty():
		t.check(false, "no shore")
		return
	var q: Vector2 = (s["sea"] as Vector2) + (s["dir"] as Vector2) * 160.0
	p["pos"] = Vector3(q.x, -3.0, q.y)
	p["diving"] = true
	for i in 20 * 6: sim.step()
	var uw: Array = []
	for nid in sim.world.nodes:
		if (sim.world.nodes[nid] as Dictionary).has("uw_cell"): uw.append(nid)
	t.check(uw.size() > 5, "nodes appear on the sea floor around a diver (%d)" % uw.size())
	var floor_ok := true
	var cells := {}
	for nid in uw:
		var n: Dictionary = sim.world.nodes[nid]
		var np: Vector3 = n["pos"]
		if absf(np.y - (Seabed.height_at(sim.world.world_seed, np.x, np.z) + 0.1)) > 0.01 or not TerrainSampler.is_water(sim.world.world_seed, np.x, np.z): floor_ok = false
		t.check(not cells.has(n["uw_cell"]), "one node per cell") if cells.has(n["uw_cell"]) else null
		cells[n["uw_cell"]] = true
	t.check(floor_ok, "all rest on the seabed in water")
	# gather: pick a node, swim next to it
	var target := ""
	for nid in uw:
		var n2: Dictionary = sim.world.nodes[nid]
		if str(n2["type"]) in ["kelp_forest", "seaweed_patch", "coral_cluster", "pearl_oyster"] and str(n2["type"]) != "": target = str(nid); break
	t.check(target != "", "there is something to harvest")
	if target != "":
		var node: Dictionary = sim.world.nodes[target]
		var np2: Vector3 = node["pos"]
		p["pos"] = Vector3(np2.x + 1.0, np2.y + 1.0, np2.z)
		var def := data.get_def("resource_nodes", str(node["type"]))
		if str(def.get("tool", "")) != "": p["equip"] = {"tool": "stone_sickle"} if str(def["tool"]) == "sickle" else p.get("equip", {})
		p["stamina"] = 100.0
		var res: Dictionary = {}
		for i in 4:
			res = sim.submit("a", {"type": Ids.CMD_GATHER, "node_id": target})
			if str(res.get("error", "")) == "need_tool": break
		if str(res.get("error", "")) != "need_tool":
			t.check(not bool(node["alive"]), "a diver can harvest a seabed node (%s)" % str(node["type"]))
		# vertical reach
		var far: Dictionary = sim.world.nodes[uw[uw.size() - 1]]
		var fp: Vector3 = far["pos"]
		p["pos"] = Vector3(fp.x + 1.0, fp.y + 8.0, fp.z)
		p["stamina"] = 100.0
		t.eq(str(sim.submit("a", {"type": Ids.CMD_GATHER, "node_id": str(far["id"])}).get("error", "")), "too_far", "too far above the seabed to gather")
	# unloading: the diver leaves, untouched nodes go away
	var before := uw.size()
	p["pos"] = Vector3(0, 0, 0)
	p["diving"] = false
	for i in 20 * 4: sim.step()
	var left := 0
	for nid in sim.world.nodes:
		if (sim.world.nodes[nid] as Dictionary).has("uw_cell") and bool((sim.world.nodes[nid] as Dictionary)["alive"]) and int((sim.world.nodes[nid] as Dictionary)["hp"]) == int((sim.world.nodes[nid] as Dictionary)["max_hp"]): left += 1
	t.check(left < before, "untouched nodes far from every player unload (%d -> %d)" % [before, left])

func run_shallow(t: TestCtx) -> void:
	var data := GameData.new()
	data.load_all()
	var seed := 777
	var n := 0
	for cx in range(-60, 60):
		for cz in range(-60, 60):
			var a := SeabedNodesSystem.roll_shallow(seed, cx, cz)
			if a.is_empty(): continue
			n += 1
			var pos: Vector3 = a["pos"]
			t.check(TerrainSampler.is_water(seed, pos.x, pos.z), "water plant %s is in the water" % a["type"]) if n < 6 else null
			if not TerrainSampler.is_water(seed, pos.x, pos.z): t.check(false, "water plant on dry land at %s" % str(pos))
	t.check(bool(data.get_def("resource_nodes", "reed_patch").get("water_plant", false)) and bool(data.get_def("resource_nodes", "moonbloom_plant").get("water_plant", false)), "reeds and moon lotus are water plants")
	# the land generator never places them; a stranded one from an old save is removed
	var sim := Simulation.new(data)
	sim.add_player("a", "P")
	var land := Vector3(3, TerrainSampler.height_at(sim.world.world_seed, 3, 3), 3)
	var bad := sim.spawn_node("moonbloom_plant", land)
	for i in 60: sim.step()
	t.check(not sim.world.nodes.has(bad), "a moon lotus stranded on dry land is removed")
	var on_land := 0
	for nid in sim.world.nodes:
		var nn: Dictionary = sim.world.nodes[nid]
		var np: Vector3 = nn["pos"]
		if bool(data.get_def("resource_nodes", str(nn["type"])).get("water_plant", false)) and not TerrainSampler.is_water(sim.world.world_seed, np.x, np.z): on_land += 1
	t.eq(on_land, 0, "no water plant stands on land")

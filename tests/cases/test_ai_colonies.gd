# STATUS: EXPERIMENTAL — AI population forms colonies and builds homes.
extends RefCounted

func run(t: TestCtx) -> void:
	var data := GameData.new()
	data.load_all()
	var sim := Simulation.new(data)
	sim.add_player("human_1", "Human")
	sim.step()
	WorldGenerator.generate_initial(sim)
	sim.world.flags["ai_auto"] = true
	sim.world.flags["ai_population_size"] = 12
	for _i in 60:
		sim.step()
	var pop: Dictionary = sim.world.flags.get("ai_population", {})
	t.check(bool(pop.get("enabled", false)), "offline world auto-starts the AI population")
	var n := 0
	for pid in sim.world.players:
		if bool(sim.world.players[pid].get("ai_population", false)): n += 1
	t.eq(n, 12, "twelve population players joined")
	t.eq((pop.get("colonies", []) as Array).size(), 2, "twelve players settle two colonies")
	var cols := {}
	for pid in pop["agents"]:
		var a: Dictionary = pop["agents"][pid]
		cols[int(a.get("colony", -1))] = true
		var home: Array = a.get("home", [])
		t.eq(home.size(), 2, "agent has a house plot")
	t.eq(cols.size(), 2, "agents are split across both colonies")
	# colonies are far from spawn and from each other
	var c0: Dictionary = pop["colonies"][0]; var c1: Dictionary = pop["colonies"][1]
	t.check(Vector2(c0["center"][0], c0["center"][1]).distance_to(Vector2(c1["center"][0], c1["center"][1])) > 40.0, "colonies are apart")
	# fixture: starter materials (a real colonist gathers/buys these; 5 game-minutes would be too short for a unit test)
	for pid in pop["agents"]:
		InventoryOps.add(sim.world.players[pid]["inv"], "wood", 60)
		InventoryOps.add(sim.world.players[pid]["inv"], "stone", 30)
		InventoryOps.add(sim.world.players[pid]["inv"], "fiber", 20)
	for _s in 300:
		for _k in Simulation.TICK_RATE: sim.step()
		sim.drain_events()
	var built := 0
	for sid in sim.world.structures:
		var st: Dictionary = sim.world.structures[sid]
		if str(st.get("owner", "")).begins_with("gl_ai_"): built += 1
	t.check(built >= 1, "colonists built something (%d structures)" % built)

	# solid obstacles: the spatial grid agrees with walking rules (a wall blocks, a felled tree does not)
	var structs := {"w1": {"building_id": "wood_wall", "pos": Vector3(100, 0, 100)}}
	var nodes := {"t1": {"type": "oak_tree", "pos": Vector3(120, 0, 120), "alive": true}}
	t.check(SolidObstacles.blocked(structs, nodes, 100.2, 100.1), "wall blocks")
	t.check(not SolidObstacles.blocked(structs, nodes, 105.0, 100.0), "open ground does not block")
	t.check(SolidObstacles.blocked(structs, nodes, 120.1, 120.0), "tree blocks")
	nodes["t1"]["alive"] = false
	t.check(not SolidObstacles.blocked(structs, nodes, 120.1, 120.0), "a felled tree stops blocking at once")
	structs["w2"] = {"building_id": "stone_wall", "pos": Vector3(140, 0, 140)}
	t.check(SolidObstacles.blocked(structs, nodes, 140.0, 140.2), "a newly built wall blocks at once")
	structs.erase("w2")
	t.check(not SolidObstacles.blocked(structs, nodes, 140.0, 140.2), "a removed wall stops blocking at once")

	# residents roster for the client panel + map
	var roster := AiPopulationSystem.residents_summary(sim)
	t.eq((roster["agents"] as Array).size(), 13, "roster lists the 12 colonists and AI 3AGHI")
	t.eq((roster["colonies"] as Array).size(), 2, "roster lists both colonies")
	var first: Dictionary = roster["agents"][0]
	t.check(first.has("name") and first.has("role") and first.has("wealth") and first.has("x"), "roster entries are complete")
	t.check(ResidentsUI.role_text("farmer") != "", "role text exists")
	var rui := ResidentsUI.new()
	rui._ready()
	rui.free()

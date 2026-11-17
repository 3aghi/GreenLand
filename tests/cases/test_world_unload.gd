extends RefCounted
## Exploration must not grow the world without bound: far untouched chunks unload and regenerate identically.

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "game data loads")
	var sim := Simulation.new(data)
	sim.add_player("w", "Walker")
	var me: Dictionary = sim.world.players["w"]
	for n in 45: sim.step()
	var home_nodes := {}
	for nid in sim.world.nodes: home_nodes[str(sim.world.nodes[nid]["pos"])] = str(sim.world.nodes[nid]["type"])
	t.check(home_nodes.size() > 20, "nodes exist around the start (%d)" % home_nodes.size())
	# Walk a long way in 1 km hops; node count must stay bounded.
	var peak := 0
	var x := 0.0
	for hop in 30:
		x += 1000.0
		me["pos"] = Vector3(x, 5.0, 0.0)
		for n in 220: sim.step()
		peak = maxi(peak, sim.world.nodes.size())
	var flags: Dictionary = sim.world.flags.get("generated_chunks", {})
	t.check(sim.world.nodes.size() < 3000, "nodes stay bounded after a 30 km walk (%d, peak %d)" % [sim.world.nodes.size(), peak])
	t.check(flags.size() < 400, "generated-chunk flags stay bounded (%d)" % flags.size())
	var start_left := false
	for nid in sim.world.nodes:
		if (sim.world.nodes[nid]["pos"] as Vector3).length() < 300.0: start_left = true
	t.check(not start_left, "far start-area nodes were unloaded")
	# Touched nodes survive; untouched ones regenerate identically on return.
	me["pos"] = Vector3(0.0, 5.0, 0.0)
	for n in 220: sim.step()
	var again := {}
	for nid in sim.world.nodes:
		var p: Vector3 = sim.world.nodes[nid]["pos"]
		if p.length() < 90.0: again[str(p)] = str(sim.world.nodes[nid]["type"])
	var same := true
	for k in home_nodes:
		var parts := str(k).replace("(", "").replace(")", "").split(",")
		if Vector3(float(parts[0]), float(parts[1]), float(parts[2])).length() < 90.0 and again.get(k, "") != home_nodes[k]: same = false
	t.check(same, "returning regenerates the identical nodes")
	# A damaged node pins its chunk.
	var victim := ""
	for nid in sim.world.nodes:
		if (sim.world.nodes[nid]["pos"] as Vector3).length() < 90.0: victim = str(nid); break
	if victim != "":
		sim.world.nodes[victim]["hp"] = int(sim.world.nodes[victim]["max_hp"]) - 1
		me["pos"] = Vector3(5000.0, 5.0, 0.0)
		for n in 220: sim.step()
		t.check(sim.world.nodes.has(victim), "damaged node (and its chunk) is kept")

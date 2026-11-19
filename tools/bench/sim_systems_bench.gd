# Per-system simulation cost. Run: godot --headless --path . -s res://tools/bench/sim_systems_bench.gd
# Builds a world, puts a player in the middle of the main island and a diver offshore, runs 400 ticks and prints ms/tick per system.
extends SceneTree

func _init() -> void:
	var data := GameData.new()
	data.load_all()
	var sim := Simulation.new(data)
	sim.add_player("a", "Bench")
	sim.add_player("b", "Diver")
	var seed := sim.world.world_seed
	for pid in ["a", "b"]:
		WorldGenerator.ensure_around(sim, sim.world.players[pid]["pos"], 4)
	var c := {}
	for dir in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		c = TerrainSampler.coast_along(seed, 0, dir)
		if not c.is_empty(): break
	if not c.is_empty():
		var out: Vector2 = (c["sea"] as Vector2) + ((c["sea"] as Vector2) - (c["land"] as Vector2)).normalized() * 120.0
		sim.world.players["b"]["pos"] = Vector3(out.x, -3.0, out.y)
		sim.world.players["b"]["diving"] = true
	for i in 100: sim.step()            # warm-up (lazy spawns)
	var totals := {}
	var systems: Array = sim._systems
	var ticks := 400
	for i in ticks:
		sim.world.tick += 1
		for s in systems:
			var t0 := Time.get_ticks_usec()
			s.tick(sim, Simulation.TICK_DT)
			var nm := str(s.get_script().get_global_name())
			totals[nm] = float(totals.get(nm, 0.0)) + float(Time.get_ticks_usec() - t0)
		sim.drain_events()
	var rows: Array = []
	var sum := 0.0
	for k in totals:
		rows.append([k, float(totals[k]) / float(ticks) / 1000.0])
		sum += float(totals[k]) / float(ticks) / 1000.0
	rows.sort_custom(func(a, b): return a[1] > b[1])
	print("world: %d nodes, %d creatures, %d systems; total %.2f ms/tick (budget 50 ms at 20 Hz)" % [sim.world.nodes.size(), sim.world.creatures.size(), systems.size(), sum])
	for r in rows.slice(0, 14): print("  %-28s %.3f ms" % [r[0], r[1]])
	quit()

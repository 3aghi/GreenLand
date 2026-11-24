# STATUS: EXPERIMENTAL — Claude must run with the full scene test suite.
extends RefCounted

func _world() -> Simulation:
	var data := GameData.new()
	data.load_all()
	var sim := Simulation.new(data)
	sim.add_player("human_1", "Human")
	sim.step()
	WorldGenerator.generate_initial(sim)
	return sim

func _run(sim: Simulation, seconds: int) -> void:
	for _second in seconds:
		for _tick in Simulation.TICK_RATE:
			sim.step()
		sim.drain_events()

func run(t: TestCtx) -> void:
	var sim := _world()
	t.eq(AiPopulationProfiles.count(), 50, "exactly fifty profiles exist")
	t.check(not sim.world.flags.get("ai_population", {}).get("enabled", false), "population is opt-in")
	var before := 0
	for pid in sim.world.players:
		if bool(sim.world.players[pid].get("ai_population", false)):
			before += 1
	t.eq(before, 0, "no population before explicit start")

	var names := {}
	for i in AiPopulationProfiles.count():
		var profile := AiPopulationProfiles.get_profile(i)
		var name := str(profile.get("name", ""))
		t.check(not names.has(name), "profile names are unique")
		names[name] = true
		var traits: Dictionary = profile.get("traits", {})
		t.eq(traits.size(), AiPopulationProfiles.TRAIT_KEYS.size(), "all traits are assigned")
		for key in AiPopulationProfiles.TRAIT_KEYS:
			var value := int(traits.get(str(key), -1))
			var minimum := 1 if str(key) in ["intelligence", "accuracy"] else 0
			t.check(value >= minimum and value <= 100, "trait %s is within its allowed range" % key)

	var started := sim.submit("human_1", {"type": Ids.CMD_CHAT, "text": "/ai population start"})
	t.check(bool(started.get("ok", false)), "population start chat command works")
	_run(sim, 2)
	var agents: Dictionary = sim.world.flags.get("ai_population", {}).get("agents", {})
	t.eq(agents.size(), 50, "fifty saved AI brains are created")
	var count := 0
	for pid in sim.world.players:
		var player: Dictionary = sim.world.players[pid]
		if not bool(player.get("ai_population", false)):
			continue
		count += 1
		t.check(bool(player.get("is_ai", false)), "AI is represented by a player entity")
		t.check(not bool(player.get("pvp", false)), "population AI remains Peace by default")
		t.check(agents.has(str(pid)), "player has a persistent brain state")
	t.eq(count, 50, "fifty AI player entities exist")

	_run(sim, 35)
	var actions := 0
	for pid in agents:
		var stats: Dictionary = agents[pid].get("stats", {})
		actions += int(stats.get("gathers", 0)) + int(stats.get("crafts", 0)) + int(stats.get("buys", 0)) + int(stats.get("sells", 0)) + int(stats.get("fish", 0)) + int(stats.get("boss_hits", 0))
	t.check(actions > 0, "AI population performs real simulation actions")

	var paused := sim.submit("human_1", {"type": Ids.CMD_CHAT, "text": "/ai population pause"})
	t.check(bool(paused.get("ok", false)), "population can be paused")
	t.check(not bool(sim.world.flags["ai_population"].get("enabled", true)), "pause state is persisted")

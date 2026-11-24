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
	var trait_signatures := {}
	var quirk_signatures := {}
	for i in AiPopulationProfiles.count():
		var profile := AiPopulationProfiles.get_profile(i)
		var name := str(profile.get("name", ""))
		t.check(not names.has(name), "profile names are unique")
		names[name] = true
		var traits: Dictionary = profile.get("traits", {})
		t.eq(traits.size(), AiPopulationProfiles.TRAIT_KEYS.size(), "all traits are assigned")
		var signature := str(traits)
		t.check(not trait_signatures.has(signature), "each profile has a distinct trait vector")
		trait_signatures[signature] = true
		var quirks: Array = profile.get("quirks", [])
		t.eq(quirks.size(), 2, "each profile has two personality quirks")
		quirk_signatures[str(quirks)] = true
		for key in AiPopulationProfiles.TRAIT_KEYS:
			var value := int(traits.get(str(key), -1))
			var minimum := 1 if str(key) in ["intelligence", "accuracy"] else 0
			t.check(value >= minimum and value <= 100, "trait %s is within its allowed range" % key)

	t.eq(quirk_signatures.size(), 50, "all fifty agents have distinct quirk combinations")

	var sample_profile := AiPopulationProfiles.get_profile(0)
	var sample_state := AiPopulationBrain.new_state(sample_profile, 0)
	t.eq(sample_state.get("memory", {}).get("lessons", {}).size(), 0, "brain starts with persistent learning memory")
	t.check(sample_state.has("activity_history") and sample_state.has("activity_cooldowns"), "brain stores decision history and failure cooldowns")
	t.check(int(sample_state.get("think_interval", 0)) >= 18 and int(sample_state.get("think_interval", 0)) <= 24, "thinking cadence varies within safe bounds")
	t.check(int(sample_state.get("move_interval", 0)) >= 4 and int(sample_state.get("move_interval", 0)) <= 7, "movement cadence varies within safe bounds")

	var legacy_state := AiPopulationBrain.new_state(sample_profile, 0)
	legacy_state.erase("brain_version")
	legacy_state.erase("think_interval")
	legacy_state.erase("move_interval")
	legacy_state.erase("activity_history")
	legacy_state.erase("activity_failures")
	legacy_state.erase("activity_cooldowns")
	legacy_state["profile"].erase("quirks")
	AiPopulationBrain._migrate_state(legacy_state)
	t.check(legacy_state.has("activity_history") and legacy_state.has("activity_failures"), "older saved brains are migrated safely")
	t.check(int(legacy_state.get("think_interval", 0)) >= 18 and int(legacy_state.get("move_interval", 0)) >= 4, "migration supplies safe decision cadence defaults")
	t.eq(legacy_state["profile"].get("quirks", []).size(), 2, "profile migration adds current personality quirks")
	var random_a := AiPopulationBrain.new_state(AiPopulationProfiles.get_profile(0), 0)
	var random_b := AiPopulationBrain.new_state(AiPopulationProfiles.get_profile(0), 0)
	t.eq(AiPopulationBrain._random01(random_a), AiPopulationBrain._random01(random_b), "agent-local randomness is reproducible")
	var ai_player := sim.add_player("gl_ai_memory_test", "Memory Test")
	sample_state["memory"]["relationships"]["human_1"] = {"trust": 73, "last_interaction_tick": 1234}
	AiPopulationBrain._remember_nearby(sim, "gl_ai_memory_test", sample_state)
	t.eq(int(sample_state["memory"]["relationships"]["human_1"].get("last_interaction_tick", -1)), 1234, "observation updates preserve relationship history")
	var ranked := AiPopulationBrain._rank_activities(sim, "gl_ai_memory_test", sample_state)
	t.eq(ranked.size(), 9, "brain ranks nine possible activities")
	for rank_index in range(1, ranked.size()):
		t.check(float(ranked[rank_index - 1].get("score", 0.0)) >= float(ranked[rank_index].get("score", 0.0)), "activity utility ranking is ordered")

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

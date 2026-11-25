# STATUS: DONE
# SPEC: Colony + economy soak. The human idles at spawn; the 12 colonists + AI 3AGHI live N in-game days headless.
#   Every half day prints: alive/deaths, vitals, houses per colony, market listings/sales/money, pets, stuck stats, ms per tick.
#   godot --headless --path . -s tools/soak/colony_soak.gd -- days=2 seed=7 size=12
extends SceneTree

func _initialize() -> void:
	var days := 2.0
	var seed_v := 7
	var size := 12
	for a in OS.get_cmdline_user_args():
		if a.begins_with("days="): days = float(a.substr(5))
		if a.begins_with("seed="): seed_v = int(a.substr(5))
		if a.begins_with("size="): size = int(a.substr(5))
	var data := GameData.new()
	data.load_all()
	var sim := Simulation.new(data)
	sim.world.world_seed = seed_v
	sim.rng.seed = seed_v
	sim.add_player("human", "Human")
	sim.step()
	WorldGenerator.generate_initial(sim)
	sim.world.flags["ai_auto"] = true
	sim.world.flags["ai_population_size"] = size
	var half := 12000
	var total := int(days * 24000.0)
	var wall := Time.get_ticks_msec()
	var deaths := 0
	var last_mark := Time.get_ticks_usec()
	var prev := {}
	var shown := 0
	for tick in total:
		for q in sim.world.players:
			var pq: Dictionary = sim.world.players[q]
			if bool(pq.get("is_ai", false)): prev[q] = {"food": pq["food"], "water": pq["water"], "hp": pq["hp"], "pos": pq["pos"], "bt": pq.get("body_temp", 0)}
		sim.step()
		for ev in sim.drain_events():
			if str(ev.get("type", "")) == Ids.EVT_PLAYER_DIED and ev.has("death_bag_id") and bool(sim.world.players.get(str(ev.get("player", "")), {}).get("is_ai", false)):
				deaths += 1
				if shown < 14:
					shown += 1
					var who := str(ev["player"])
					var pv: Dictionary = prev.get(who, {})
					var near := []
					for cid in sim.world.creatures:
						var c: Dictionary = sim.world.creatures[cid]
						if pv.has("pos") and Vector2(c["pos"].x - pv["pos"].x, c["pos"].z - pv["pos"].z).length() < 14.0: near.append(str(c["type"]))
					var a: Dictionary = pop_of(sim).get(who, {})
					print("DEATH t=", tick, " ", who, " prev=", pv.get("food", 0), "/", pv.get("water", 0), "/", pv.get("hp", 0), " temp=", pv.get("bt", 0), " cause=", ev.get("cause", "-"), " near=", near, " act=", a.get("current_activity", a.get("stance", "")), " pos=", pv.get("pos", Vector3.ZERO), " water_at=", AiBrain._find_water(sim, pv.get("pos", Vector3.ZERO)), " dest=", a.get("dest"), " seek=", a.get("seek_water"), " hour=", sim.world.hour, " weather=", sim.world.flags.get("weather"))
		sim.world.players["human"]["food"] = 100.0       # the idle human just stands there
		sim.world.players["human"]["water"] = 100.0
		sim.world.players["human"]["hp"] = 100.0
		if (tick + 1) % half == 0:
			var now := Time.get_ticks_usec()
			var ms := float(now - last_mark) / float(half) / 1000.0
			last_mark = now
			_report(sim, (tick + 1) / half, deaths, ms)
	print("SOAK done in ", (Time.get_ticks_msec() - wall) / 1000, " s wall")
	quit()

func _report(sim: Simulation, mark: int, deaths: int, ms: float) -> void:
	var pop: Dictionary = sim.world.flags.get("ai_population", {})
	var agents: Dictionary = pop.get("agents", {})
	var alive := 0
	var food := 0.0
	var wealth := 0
	var houses := {}
	var acts := {}
	var stuck := 0
	var gold_min := 1 << 60
	for pid in sim.world.players:
		var p: Dictionary = sim.world.players[pid]
		if not bool(p.get("is_ai", false)): continue
		alive += 1
		food += float(p["food"])
		wealth += Currency.total(p["inv"])
		gold_min = mini(gold_min, Currency.total(p["inv"]))
		var a: Dictionary = agents.get(pid, {})
		acts[str(a.get("current_activity", "?"))] = int(acts.get(str(a.get("current_activity", "?")), 0)) + 1
		stuck += int(a.get("stats", {}).get("stuck", 0))
	for sid in sim.world.structures:
		var owner := str(sim.world.structures[sid].get("owner", ""))
		if owner.begins_with("gl_ai_"):
			houses[owner] = int(houses.get(owner, 0)) + 1
	var m: Dictionary = MarketSystem.state(sim)
	var pets := 0
	for cid in sim.world.creatures:
		if bool(sim.world.creatures[cid].get("tamed", false)) and str(sim.world.creatures[cid].get("owner", "")).begins_with("gl_ai_"): pets += 1
	print("SOAK day=%.1f ai=%d deaths=%d food=%.0f builders=%d structs=%d market(list=%d sales=%d) wealth_min=%s total=%s pets=%d stuck=%d ms/tick=%.2f acts=%s" % [float(mark) / 2.0, alive, deaths, food / maxf(1, alive), houses.size(), _sum(houses), (m["listings"] as Dictionary).size(), int(m.get("sales", 0)), Currency.text(gold_min), Currency.text(wealth), pets, stuck, ms, acts])

func _sum(d: Dictionary) -> int:
	var n := 0
	for k in d: n += int(d[k])
	return n

func pop_of(sim: Simulation) -> Dictionary:
	var agents: Dictionary = sim.world.flags.get("ai_population", {}).get("agents", {}).duplicate()
	for k in sim.world.flags.get("ai_players", {}): agents[k] = sim.world.flags["ai_players"][k]
	return agents

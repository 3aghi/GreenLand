# STATUS: PARTIAL
# NOTE: headless-verified only; not tested on a phone
# Auto-registered by Simulation._load_module_systems(); existing AI modules remain unchanged.
class_name AiPopulationSystem
extends SimSystem

const POPULATION_SIZE := 50
const AUTO_SIZE := 12          # offline worlds start with a lighter village-sized crowd; /ai population start [n] goes up to 50
const FAR_DIST := 160.0        # beyond this distance from every human an agent thinks at half rate
const POPULATION_PREFIX := "gl_ai_"

func setup(sim: Simulation) -> void:
	# Module filenames are sorted; this module loads after ChatSystem/AiPlayerSystem.
	# Intercept only /ai population and delegate every other chat message to the original parser.
	sim.register_command(Ids.CMD_CHAT, _cmd_chat)

## Compact roster for the client (panel + world map): 12-50 entries, sent every 5 s. Positions are [x, z].
static func residents_summary(sim: Simulation) -> Dictionary:
	var population := _population(sim)
	var out_agents: Array = []
	var pop_agents: Dictionary = population.get("agents", {})
	var table: Dictionary = sim.world.flags.get("ai_players", {})
	for pid in sim.world.players:
		var p: Dictionary = sim.world.players[pid]
		if not bool(p.get("is_ai", false)): continue
		var a: Dictionary = pop_agents.get(pid, table.get(pid, {}))
		out_agents.append({"id": str(pid), "name": str(p.get("name", pid)), "x": snappedf(float(p["pos"].x), 0.1), "z": snappedf(float(p["pos"].z), 0.1),
			"role": str(a.get("role", str(a.get("stance", "")))), "activity": str(a.get("current_activity", a.get("mode", ""))),
			"wealth": Currency.total(p["inv"]), "pets": AiTamer.pets_of(sim, str(pid)), "colony": int(a.get("colony", -1)),
			"resident": str(a.get("stance", "")) == "resident"})
	var cols: Array = []
	for c in population.get("colonies", []):
		cols.append({"id": int(c["id"]), "name": str(c["name"]), "name_fa": str(c["name_fa"]), "x": float(c["center"][0]), "z": float(c["center"][1])})
	return {"agents": out_agents, "colonies": cols}

func tick(sim: Simulation, _dt: float) -> void:
	if sim.world.tick % 100 == 53:
		sim.emit_event({"type": "world_state_changed", "mirror_flags": {"ai_residents": residents_summary(sim)}})
	var population := _population(sim)
	if bool(sim.world.flags.get("ai_auto", false)) and not bool(population.get("auto_done", false)) and sim.world.tick % 40 == 7:
		for h in sim.world.players:
			if not bool(sim.world.players[h].get("is_ai", false)):
				population["auto_done"] = true
				population["enabled"] = true
				population["target_size"] = int(sim.world.flags.get("ai_population_size", AUTO_SIZE))
				break
	if not bool(population.get("enabled", false)):
		return
	if sim.world.nodes.is_empty() or sim.world.flags.get("generated_chunks", {}).is_empty():
		return
	if sim.world.tick % 40 == 11 or not bool(population.get("settled", false)):         # joining/leaving is checked twice a second, not every tick
		_ensure_population(sim, population)
		population["settled"] = (population.get("agents", {}) as Dictionary).size() >= clampi(int(population.get("target_size", POPULATION_SIZE)), 1, POPULATION_SIZE)
	var agents: Dictionary = population.get("agents", {})
	for pid in agents.keys():
		if not sim.world.players.has(str(pid)):
			continue
		var lod := 1
		var hd := AiColony.nearest_human_dist(sim, sim.world.players[str(pid)]["pos"])
		if hd > FAR_DIST * 2.0: lod = 4          # far over the horizon: 1/4 of the work, same walking speed
		elif hd > FAR_DIST: lod = 2
		AiPopulationBrain.tick(sim, str(pid), agents[pid], lod)

static func _population(sim: Simulation) -> Dictionary:
	if not sim.world.flags.has("ai_population"):
		sim.world.flags["ai_population"] = {"version": 1, "enabled": false, "agents": {}}
	return sim.world.flags["ai_population"]

func _cmd_chat(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var message := str(cmd.get("text", "")).strip_edges()
	var parts := message.split(" ", false)
	if parts.size() >= 2 and parts[0] == "/ai" and parts[1] == "population":
		var player: Dictionary = sim.world.players[pid]
		if sim.world.tick < int(player.get("chat_next_tick", 0)):
			return Simulation.fail("chat_rate_limited")
		player["chat_next_tick"] = sim.world.tick + ChatSystem.RATE_LIMIT_TICKS
		var action := str(parts[2]) if parts.size() >= 3 else "status"
		var population := _population(sim)
		var reply := ""
		match action:
			"start", "resume":
				population["enabled"] = true
				population["target_size"] = clampi(int(parts[3]) if parts.size() >= 4 else POPULATION_SIZE, 1, POPULATION_SIZE)
				reply = "GreenLand AI population enabled. %d independent players will settle the world in colonies." % int(population["target_size"])
			"pause", "stop":
				population["enabled"] = false
				reply = "GreenLand AI population paused. Existing AI players remain saved."
			"status":
				var count := (population.get("agents", {}) as Dictionary).size()
				reply = "AI population: %d/%d registered; %s." % [count, POPULATION_SIZE, "running" if bool(population.get("enabled", false)) else "paused"]
			"remove":
				population["enabled"] = false
				var agents: Dictionary = population.get("agents", {})
				for ai_id in agents.keys():
					if sim.world.players.has(str(ai_id)):
						sim.world.players.erase(str(ai_id))
						sim.emit_event({"type": Ids.EVT_PLAYER_LEFT, "player": str(ai_id)})
				population["agents"] = {}
				reply = "GreenLand AI population removed from this world."
			_:
				reply = "Use /ai population start | pause | status | remove."
		sim.emit_event({"type": Ids.EVT_CHAT, "player": pid, "name": "GreenLand AI", "text": reply, "to": pid})
		return Simulation.ok()
	return ChatSystem.new()._cmd_chat(sim, pid, cmd)

static func _ensure_population(sim: Simulation, population: Dictionary) -> void:
	var agents: Dictionary = population.get("agents", {})
	AiColony.ensure(sim, population)
	var size := clampi(int(population.get("target_size", POPULATION_SIZE)), 1, POPULATION_SIZE)
	for index in size:
		var profile := AiPopulationProfiles.get_profile(index)
		var ai_id := POPULATION_PREFIX + "%02d" % (index + 1)
		if not agents.has(ai_id):
			agents[ai_id] = AiPopulationBrain.new_state(profile, index)
		if not sim.world.players.has(ai_id):
			agents[ai_id]["home"] = [AiColony.plot_of(population, index).x, AiColony.plot_of(population, index).z]
			agents[ai_id]["colony"] = AiColony.colony_of(index)
			var player := sim.add_player(ai_id, str(profile.get("name", "GreenLand AI")), str(profile.get("gender", "male")))
			player["is_ai"] = true
			AiMarket.endow(player)
			player["ai_population"] = true
			player["ai_role"] = str(profile.get("role", "gatherer"))
			player["pvp"] = false
			var spawn_pos := _spawn_position(sim, index, population)
			player["pos"] = spawn_pos
			player["map_id"] = 1
			sim.emit_event({"type": Ids.EVT_PLAYER_TELEPORT, "player": ai_id, "pos": spawn_pos, "yaw": 0.0})
			sim.emit_event({"type": Ids.EVT_PLAYER_STATE, "player": ai_id, "fields": {"is_ai": true, "ai_population": true, "ai_role": player["ai_role"], "pvp": false}})
		else:
			var existing: Dictionary = sim.world.players[ai_id]
			existing["is_ai"] = true
			existing["ai_population"] = true
			existing["ai_role"] = str(profile.get("role", "gatherer"))
			existing["pvp"] = false
	population["agents"] = agents
	sim.world.flags["ai_population"] = population

static func _spawn_position(sim: Simulation, index: int, population: Dictionary) -> Vector3:
	var center := AiColony.plot_of(population, index)
	if center == Vector3.INF:
		center = sim.spawn_point()
	else:
		WorldGenerator.ensure_around(sim, center, 2)
		center.y = TerrainSampler.height_at(sim.world.world_seed, center.x, center.z)
	var angle := float(index) * 2.399963229728653
	var radius := 12.0 + float(index % 8) * 4.0
	for attempt in 18:
		var a := angle + float(attempt) * 0.45
		var r := radius + float(attempt % 3) * 2.0
		var x := center.x + cos(a) * r
		var z := center.z + sin(a) * r
		if TerrainSampler.is_water(sim.world.world_seed, x, z) or TerrainSampler.slope_at(sim.world.world_seed, x, z) > 0.9:
			continue
		return Vector3(x, TerrainSampler.height_at(sim.world.world_seed, x, z), z)
	return center

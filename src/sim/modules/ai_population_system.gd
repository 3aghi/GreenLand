# STATUS: EXPERIMENTAL — optional 50-player population, disabled until /ai population start.
# Auto-registered by Simulation._load_module_systems(); existing AI modules remain unchanged.
class_name AiPopulationSystem
extends SimSystem

const POPULATION_SIZE := 50
const POPULATION_PREFIX := "gl_ai_"

func setup(sim: Simulation) -> void:
	# Module filenames are sorted; this module loads after ChatSystem/AiPlayerSystem.
	# Intercept only /ai population and delegate every other chat message to the original parser.
	sim.register_command(Ids.CMD_CHAT, _cmd_chat)

func tick(sim: Simulation, _dt: float) -> void:
	var population := _population(sim)
	if not bool(population.get("enabled", false)):
		return
	if sim.world.nodes.is_empty() or sim.world.flags.get("generated_chunks", {}).is_empty():
		return
	_ensure_population(sim, population)
	var agents: Dictionary = population.get("agents", {})
	for pid in agents.keys():
		if sim.world.players.has(str(pid)):
			AiPopulationBrain.tick(sim, str(pid), agents[pid])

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
				reply = "GreenLand AI population enabled. 50 independent players will enter the world."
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
	for index in AiPopulationProfiles.count():
		var profile := AiPopulationProfiles.get_profile(index)
		var ai_id := POPULATION_PREFIX + "%02d" % (index + 1)
		if not agents.has(ai_id):
			agents[ai_id] = AiPopulationBrain.new_state(profile, index)
		if not sim.world.players.has(ai_id):
			var player := sim.add_player(ai_id, str(profile.get("name", "GreenLand AI")), str(profile.get("gender", "male")))
			player["is_ai"] = true
			player["ai_population"] = true
			player["ai_role"] = str(profile.get("role", "gatherer"))
			player["pvp"] = false
			var spawn_pos := _spawn_position(sim, index)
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
	population["target_size"] = POPULATION_SIZE
	sim.world.flags["ai_population"] = population

static func _spawn_position(sim: Simulation, index: int) -> Vector3:
	var center := sim.spawn_point()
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

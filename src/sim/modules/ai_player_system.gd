# STATUS: DONE
# PHASE: 9
# DEPENDS: sim/ai/ai_brain.gd, sim/systems/chat_system.gd
# SPEC: Creates and runs AI players (friend / enemy / neutral). Commands: "ai_spawn" {stance, name?, gender?}, "ai_dismiss" {ai_id?},
#   "ai_stance" {ai_id, stance}. Chat shortcuts typed by a player: "/ai friend", "/ai enemy", "/ai neutral", "/ai dismiss", "/ai list".
#   Each human owns at most MAX_PER_OWNER AI players. State is saved in sim.world.flags["ai_players"]. See AiBrain.
class_name AiPlayerSystem
extends SimSystem

const MAX_PER_OWNER := 3
const NAMES_F := ["Aria", "Mina", "Sora", "Lena", "Yuki"]
const NAMES_M := ["Kian", "Dara", "Rook", "Taro", "Ash"]

func setup(sim: Simulation) -> void:
	sim.register_command("ai_spawn", _cmd_spawn)
	sim.register_command("ai_dismiss", _cmd_dismiss)
	sim.register_command("ai_stance", _cmd_stance)

func tick(sim: Simulation, _dt: float) -> void:
	# "AI 3AGHI" joins every new world together with the first human player (the game sets flags["ai_auto"] when it starts a world)
	if bool(sim.world.flags.get("ai_auto", false)) and not bool(sim.world.flags.get("ai_auto_done", false)) and sim.world.tick % 40 == 0:
		var hs := AiResident.humans(sim)
		if not hs.is_empty():
			sim.world.flags["ai_auto_done"] = true
			spawn(sim, hs[0], "resident")
	if not sim.world.flags.has("ai_players"): return
	var table := AiBrain.table(sim)
	for pid in table.keys():
		if not sim.world.players.has(pid):
			table.erase(pid)
			continue
		AiBrain.tick(sim, str(pid), table[pid])

static func spawn(sim: Simulation, owner: String, stance: String, ai_name: String = "", gender: String = "") -> String:
	var table := AiBrain.table(sim)
	var n := 0
	for k in table: if str(table[k].get("owner", "")) == owner and owner != "": n += 1
	if owner != "" and n >= MAX_PER_OWNER: return ""
	var idx := table.size() + 1
	var pid := "ai_%d_%d" % [sim.world.tick, idx]
	var outfit := "starter"
	if stance == "resident":
		var heroes: Array = AiResident.HEROES.keys()
		var hero := str(heroes[sim.rng.randi_range(0, heroes.size() - 1)])           # picks one of the four main characters, like a person in the lobby
		gender = str(AiResident.HEROES[hero])
		outfit = "hero_" + hero
		if ai_name == "": ai_name = AiResident.NAME
	if gender == "": gender = "female" if sim.rng.randf() < 0.5 else "male"
	if ai_name == "": ai_name = str((NAMES_F if gender == "female" else NAMES_M)[sim.rng.randi_range(0, 4)])
	sim.add_player(pid, ai_name, gender, outfit)
	var p: Dictionary = sim.world.players[pid]
	p["is_ai"] = true
	AiMarket.endow(p)                                    # 100 gold to start, like a person with savings
	var home: Dictionary = sim.world.players.get(owner, {})
	if not home.is_empty():
		var an := sim.rng.randf() * TAU
		var off := Vector3(cos(an), 0.0, sin(an)) * (3.0 if stance == "friend" else 28.0)
		var at: Vector3 = home["pos"] + off
		at.y = TerrainSampler.height_at(sim.world.world_seed, at.x, at.z)
		if TerrainSampler.is_water(sim.world.world_seed, at.x, at.z): at = home["pos"]
		p["pos"] = at
		p["map_id"] = int(home.get("map_id", 1))
		# Clients created this AI's avatar at the join position (the world origin): tell them where it really is,
		# otherwise a still-standing AI looked frozen at the spawn portal.
		sim.emit_event({"type": Ids.EVT_PLAYER_TELEPORT, "player": pid, "pos": at, "yaw": 0.0})
	table[pid] = AiBrain.new_state(stance, owner, idx)
	if stance == "resident": table[pid].merge(AiResident.new_state_extras())
	return pid

func _owned(sim: Simulation, pid: String, ai_id: String) -> bool:
	var table := AiBrain.table(sim)
	return table.has(ai_id) and (str(table[ai_id].get("owner", "")) == pid or str(table[ai_id].get("owner", "")) == "")

func _cmd_spawn(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var stance := str(cmd.get("stance", "friend"))
	if not AiBrain.STANCES.has(stance): return Simulation.fail("bad_stance")
	var id := spawn(sim, pid, stance, str(cmd.get("name", "")), str(cmd.get("gender", "")))
	if id == "": return Simulation.fail("ai_limit")
	return Simulation.ok({"ai_id": id})

func _cmd_dismiss(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var table := AiBrain.table(sim)
	var removed := 0
	for ai_id in table.keys():
		if str(cmd.get("ai_id", ai_id)) != str(ai_id) or not _owned(sim, pid, str(ai_id)): continue
		table.erase(ai_id)
		sim.world.players.erase(ai_id)
		sim.emit_event({"type": Ids.EVT_PLAYER_LEFT, "player": ai_id})
		removed += 1
	if removed > 0: sim.world.flags["ai_auto"] = false
	return Simulation.ok({"removed": removed}) if removed > 0 else Simulation.fail("no_such_ai")

func _cmd_stance(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var ai_id := str(cmd.get("ai_id", ""))
	var stance := str(cmd.get("stance", ""))
	if not AiBrain.STANCES.has(stance) or not _owned(sim, pid, ai_id): return Simulation.fail("bad_ai")
	AiBrain.table(sim)[ai_id]["stance"] = stance
	return Simulation.ok()

## "/ai friend" ... typed in chat. Returns the reply line for the typist (empty = not an /ai command).
static func chat_command(sim: Simulation, pid: String, text: String) -> String:
	var parts := text.strip_edges().split(" ", false)
	if not parts.is_empty() and parts[0] in ["/trade", "/buy", "/sell"]: return AiTrade.chat_command(sim, pid, parts)
	if parts.is_empty() or parts[0] != "/ai": return ""
	var sub := parts[1] if parts.size() > 1 else "help"
	match sub:
		"friend", "enemy", "neutral", "resident":
			var id := spawn(sim, pid, sub)
			return ("AI %s (%s) joined." % [sim.world.players[id]["name"], sub]) if id != "" else "AI limit reached (max %d)." % MAX_PER_OWNER
		"dismiss":
			var table := AiBrain.table(sim)
			for ai_id in table.keys():
				if str(table[ai_id].get("owner", "")) == pid:
					table.erase(ai_id); sim.world.players.erase(ai_id)
					sim.emit_event({"type": Ids.EVT_PLAYER_LEFT, "player": ai_id})
			sim.world.flags["ai_auto"] = false
			return "AI players dismissed."
		"list":
			var lines: Array = []
			var table2 := AiBrain.table(sim)
			for ai_id in table2:
				if str(table2[ai_id].get("owner", "")) == pid: lines.append("%s=%s" % [sim.world.players[ai_id]["name"], table2[ai_id]["stance"]])
			return ", ".join(lines) if not lines.is_empty() else "No AI players."
	return "/ai friend | enemy | neutral | dismiss | list"

# STATUS: DONE
# PHASE: 9
# DEPENDS: sim/ai/ai_brain.gd, sim/modules/ai_player_system.gd
# SPEC: AI players live by the same rules as humans: a neutral one makes progress, a friend stays with its owner, an enemy never hits a
#   Peace player but does hit a Chaos one, limits and chat shortcuts work.
extends RefCounted

func _world() -> Simulation:
	var data := GameData.new()
	data.load_all()
	var sim := Simulation.new(data)
	sim.add_player("me", "Me")
	sim.step()
	WorldGenerator.generate_initial(sim)
	return sim

func _run(sim: Simulation, seconds: int) -> void:
	for s in seconds:
		for i in 20: sim.step()
		sim.drain_events()

func run(t: TestCtx) -> void:
	# neutral: lives its own life
	var sim := _world()
	var n := AiPlayerSystem.spawn(sim, "me", "neutral")
	t.check(n != "" and sim.world.players.has(n), "neutral AI spawns as a real player")
	t.check(bool(sim.world.players[n].get("is_ai", false)), "AI player is flagged")
	_run(sim, 240)
	var st: Dictionary = AiBrain.table(sim)[n]["stats"]
	t.check(int(st["gathers"]) > 5, "neutral AI gathers resources (%d)" % int(st["gathers"]))
	t.check((sim.world.players[n]["pos"] as Vector3).distance_to(sim.spawn_point()) > 3.0, "neutral AI moved")

	# a fresh AI announces its real position (clients first see it at the join point)
	var sim0 := _world()
	sim0.drain_events()
	var fa := AiPlayerSystem.spawn(sim0, "me", "friend")
	var told := false
	for ev in sim0.drain_events():
		if str(ev.get("type", "")) == Ids.EVT_PLAYER_TELEPORT and str(ev.get("player", "")) == fa:
			told = (ev["pos"] as Vector3).distance_to(sim0.world.players[fa]["pos"]) < 0.01
	t.check(told, "AI spawn emits a teleport event with its final position")

	# friend: stays near the owner who walks away
	var sim2 := _world()
	var f := AiPlayerSystem.spawn(sim2, "me", "friend")
	for k in 6:
		sim2.world.players["me"]["pos"] += Vector3(10, 0, 0)
		_run(sim2, 12)
	var gap := Vector2(sim2.world.players[f]["pos"].x - sim2.world.players["me"]["pos"].x, sim2.world.players[f]["pos"].z - sim2.world.players["me"]["pos"].z).length()
	t.check(gap < 25.0, "friend keeps up with its owner (gap %.1f)" % gap)

	# enemy vs a Peace player: the Peace rule is respected (no damage), but it stalks
	var sim3 := _world()
	var e := AiPlayerSystem.spawn(sim3, "me", "enemy")
	sim3.world.players["me"]["pos"] = Vector3(200, 0, 200)
	sim3.world.players[e]["pos"] = Vector3(215, 0, 200)
	sim3.world.players["me"]["pvp"] = false
	var hp0 := float(sim3.world.players["me"]["hp"])
	_run(sim3, 90)
	t.check(float(sim3.world.players["me"]["hp"]) >= hp0 - 0.01, "enemy cannot hurt a Peace player")
	t.check(int(AiBrain.table(sim3)[e]["stats"].get("stalking", 0)) > 0, "enemy stalks the Peace player")

	# enemy vs a Chaos player: it fights
	var sim4 := _world()
	var e2 := AiPlayerSystem.spawn(sim4, "me", "enemy")
	sim4.world.players["me"]["pos"] = Vector3(200, 0, 200)
	sim4.world.players[e2]["pos"] = Vector3(210, 0, 200)
	sim4.world.players["me"]["pvp"] = true
	sim4.world.players["me"]["hp"] = 400.0
	sim4.world.players["me"]["max_hp"] = 400.0
	_run(sim4, 60)
	t.check(int(AiBrain.table(sim4)[e2]["stats"]["hits_on_players"]) > 0 or float(sim4.world.players["me"]["hp"]) < 400.0, "enemy attacks a Chaos player")

	# limits, dismissal and chat commands
	var sim5 := _world()
	for i in AiPlayerSystem.MAX_PER_OWNER: AiPlayerSystem.spawn(sim5, "me", "friend")
	t.eq(AiPlayerSystem.spawn(sim5, "me", "friend"), "", "AI limit per owner")
	var r := sim5.submit("me", {"type": Ids.CMD_CHAT, "text": "/ai list"})
	t.check(bool(r.get("ok", false)), "/ai list handled")
	sim5.submit("me", {"type": Ids.CMD_CHAT, "text": "/ai dismiss"})
	t.eq(AiBrain.table(sim5).size(), 0, "dismiss removes all AI players")
	t.check(not sim5.submit("me", {"type": "ai_spawn", "stance": "wizard"}).get("ok", false), "bad stance rejected")

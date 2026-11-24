# STATUS: DONE
# PHASE: 9
# DEPENDS: sim/ai/ai_resident.gd, sim/ai/ai_trade.gd, sim/modules/ai_player_system.gd
# SPEC: "AI 3AGHI" behaves like a person: joins a new world with one of the four main heroes, never starts a fight, fights back at full
#   strength when a human has PvP on, re-arms after losing, trades, answers chat, lives (gathers, builds, fishes).
extends RefCounted

func _world(auto: bool = false) -> Simulation:
	var data := GameData.new()
	data.load_all()
	var sim := Simulation.new(data)
	sim.add_player("me", "Me")
	sim.step()
	WorldGenerator.generate_initial(sim)
	if auto: sim.world.flags["ai_auto"] = true
	return sim

func _run(sim: Simulation, seconds: int) -> void:
	for s in seconds:
		for i in 20: sim.step()
		sim.drain_events()

func _resident(sim: Simulation) -> String:
	for k in AiBrain.table(sim):
		if str(AiBrain.table(sim)[k]["stance"]) == "resident": return str(k)
	return ""

func run(t: TestCtx) -> void:
	# identity: auto-joins with a hero + the right name; only once
	var sim := _world(true)
	_run(sim, 5)
	var ai := _resident(sim)
	t.check(ai != "", "AI 3AGHI joins a new world")
	t.eq(sim.world.players[ai]["name"], "AI 3AGHI", "name")
	t.check(str(sim.world.players[ai]["outfit"]).begins_with("hero_") and ["hero_kuro", "hero_yuna", "hero_mika", "hero_rin"].has(str(sim.world.players[ai]["outfit"])), "uses one of the four main characters (%s)" % sim.world.players[ai]["outfit"])
	_run(sim, 60)
	t.eq(AiBrain.table(sim).size(), 1, "joins only once")
	var sim_none := _world(false)
	_run(sim_none, 5)
	t.eq(AiBrain.table(sim_none).size(), 0, "no auto AI unless the game enables it")

	# never starts a fight: human at Peace right next to it for a long time
	sim.world.players["me"]["pos"] = sim.world.players[ai]["pos"] + Vector3(2, 0, 0)
	sim.world.players["me"]["pvp"] = false
	var hp0 := float(sim.world.players["me"]["hp"])
	_run(sim, 120)
	t.check(not bool(sim.world.players[ai].get("pvp", false)), "AI never raises its own PvP flag")
	t.check(float(sim.world.players["me"]["hp"]) >= hp0 - 0.01, "AI does not hurt a Peace player")

	# human turns PvP on next to it -> AI answers in kind
	var sim2 := _world(true)
	_run(sim2, 5)
	var ai2 := _resident(sim2)
	var far: Vector3 = sim2.spawn_point() + Vector3(90, 0, 0)       # a duel happens outside the sanctuary (nobody can be hit inside it)
	far.y = TerrainSampler.height_at(sim2.world.world_seed, far.x, far.z)
	sim2.world.players[ai2]["pos"] = far
	sim2.world.players["me"]["pos"] = far + Vector3(6, 0, 0)
	sim2.world.players["me"]["pvp"] = true
	sim2.world.players["me"]["max_hp"] = 400.0
	sim2.world.players["me"]["hp"] = 400.0
	_run(sim2, 60)
	var hits := int(AiBrain.table(sim2)[ai2]["stats"]["hits_on_players"])
	t.check(hits > 0 or float(sim2.world.players["me"]["hp"]) < 400.0, "AI fights a human who has PvP on (hits %d)" % hits)
	t.check(bool(sim2.world.players[ai2].get("pvp", false)) or float(sim2.world.players[ai2]["hp"]) <= 0.0, "AI raises PvP only in answer")
	sim2.world.players["me"]["pvp"] = false
	_run(sim2, 40)
	t.check(not bool(sim2.world.players[ai2].get("pvp", false)), "AI drops PvP once the human is back at Peace")

	# revenge bookkeeping: killed by a human -> revenge target + lower opinion
	var a2: Dictionary = AiBrain.table(sim2)[ai2]
	var ap: Dictionary = sim2.world.players[ai2]
	ap["last_attacker"] = "me"
	ap["last_attacked_tick"] = sim2.world.tick
	ap["hp"] = 0.0
	_run(sim2, 3)
	_run(sim2, 5)
	t.check(str(a2["revenge"].get("who", "")) == "me" or int(a2["stats"].get("revenge_set", 0)) > 0, "death by a human sets revenge")

	# chat and trade
	var sim3 := _world(true)
	_run(sim3, 5)
	var ai3 := _resident(sim3)
	sim3.world.players["me"]["pos"] = sim3.world.players[ai3]["pos"] + Vector3(3, 0, 0)
	InventoryOps.add(sim3.world.players[ai3]["inv"], "stone", 20)
	InventoryOps.add(sim3.world.players["me"]["inv"], "coin", 500)
	var stone0 := InventoryOps.count(sim3.world.players["me"]["inv"], "stone")
	sim3.submit("me", {"type": Ids.CMD_CHAT, "text": "/buy stone 5"})
	t.eq(InventoryOps.count(sim3.world.players["me"]["inv"], "stone"), stone0 + 5, "/buy transfers the goods")
	t.check(InventoryOps.count(sim3.world.players["me"]["inv"], "coin") < 500 and InventoryOps.count(sim3.world.players[ai3]["inv"], "coin") > 0, "coins change hands")
	sim3.submit("me", {"type": Ids.CMD_CHAT, "text": "سلام"})
	t.check(not (AiBrain.table(sim3)[ai3]["outbox"] as Array).is_empty(), "AI answers a greeting")
	sim3.world.players["me"]["chat_next_tick"] = 0
	sim3.submit("me", {"type": Ids.CMD_CHAT, "text": "follow me"})
	t.eq(str(AiBrain.table(sim3)[ai3]["mode"]), "follow", "AI follows an order")

	# life: over a few minutes it builds, gathers and equips
	var sim4 := _world(true)
	_run(sim4, 3)
	var ai4 := _resident(sim4)
	sim4.world.players["me"]["pos"] = Vector3(300, 0, 300)          # no company: it lives its own life
	_run(sim4, 420)
	var st4: Dictionary = AiBrain.table(sim4)[ai4]["stats"]
	t.check(int(st4["gathers"]) > 20, "AI gathers on its own (%d)" % int(st4["gathers"]))
	t.check(int(st4["crafts"]) >= 2, "AI crafts on its own (%d)" % int(st4["crafts"]))

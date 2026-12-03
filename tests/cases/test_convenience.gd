extends RefCounted
## Home stone (channelled, reusable, cooldown, no escape from PvP), recall scroll rules, carry charms.

func _sim() -> Simulation:
	var data := GameData.new()
	data.load_all()
	var sim := Simulation.new(data)
	sim.add_player("a", "A")
	sim.step()
	sim.world.flags["npcs"] = {}
	sim.world.structures.clear()
	var a: Dictionary = sim.world.players["a"]
	a["pos"] = Vector3(400, 0, 400)
	a["hp"] = 100.0
	return sim

func _use(sim: Simulation, item: String) -> Dictionary:
	return sim.submit("a", {"type": Ids.CMD_USE_ITEM, "item_id": item})

func _run_ticks(sim: Simulation, n: int) -> void:
	for i in n: sim.step()

func run(t: TestCtx) -> void:
	var sim := _sim()
	var a: Dictionary = sim.world.players["a"]
	a["inv"] = {"home_stone": 1}
	var r := _use(sim, "home_stone")
	t.check(bool(r.get("ok", false)) and a.has("recall_cast"), "the home stone starts channelling (%s)" % str(r))
	t.check((a["pos"] as Vector3).x > 300.0, "no teleport yet")
	_run_ticks(sim, 130)           # 5 s at the sim rate
	t.check((a["pos"] as Vector3).distance_to(Vector3(400, 0, 400)) > 100.0, "after the channel he is back home")
	t.eq(int(a["inv"].get("home_stone", 0)), 1, "the stone is reusable")
	a["pos"] = Vector3(400, 0, 400)
	t.eq(str(_use(sim, "home_stone").get("error", "")), "cooldown", "a long cooldown follows")
	# moving cancels
	var sim2 := _sim()
	var b: Dictionary = sim2.world.players["a"]
	b["inv"] = {"home_stone": 1}
	_use(sim2, "home_stone")
	b["pos"] = Vector3(410, 0, 400)
	_run_ticks(sim2, 130)
	t.check((b["pos"] as Vector3).x >= 409.0, "walking away cancels the recall")
	t.check(not b.has("recall_cast"), "and clears the channel")
	# no escape from a fight or war mode
	var sim3 := _sim()
	var c: Dictionary = sim3.world.players["a"]
	c["inv"] = {"home_stone": 1, "recall_scroll": 1}
	c["last_attacked_tick"] = sim3.world.tick
	t.eq(str(_use(sim3, "recall_scroll").get("error", "")), "in_combat", "scroll refuses right after a fight")
	c["last_attacked_tick"] = -999999
	c["pvp"] = true
	t.eq(str(_use(sim3, "home_stone").get("error", "")), "war_mode", "no recall in war mode")
	c["pvp"] = false
	t.check(bool(_use(sim3, "recall_scroll").get("ok", false)), "the scroll still works in peace (instant)")
	# carry charms
	var data := GameData.new()
	data.load_all()
	var base := Encumbrance.capacity(data, {"inv": {}, "level": 1})
	t.eq(Encumbrance.capacity(data, {"inv": {"porter_charm": 1}, "level": 1}), base + 60.0, "porter charm adds carry capacity")
	t.eq(Encumbrance.capacity(data, {"inv": {"porter_charm": 1, "titan_charm": 1}, "level": 1}), base + 160.0, "only the best charm counts")

# STATUS: PARTIAL
# NOTE: headless-verified only.
# SPEC: An AI player tames a farm animal through real game commands (food, capture tool, capture) and ends up as its owner.
extends RefCounted

func run(t: TestCtx) -> void:
	var data := GameData.new()
	data.load_all()
	var sim := Simulation.new(data)
	sim.add_player("h", "Human")
	sim.step()
	WorldGenerator.generate_initial(sim)
	var ai: String = AiPlayerSystem.spawn(sim, "h", "neutral")
	var p: Dictionary = sim.world.players[ai]
	# a woolpuff (berry-fed farm animal) 12 m away; the AI holds the food and capture tool already (gathering them is the planner's job, tested elsewhere)
	var at: Vector3 = p["pos"] + Vector3(12, 0, 0)
	var cid := "wp_test"
	sim.world.creatures[cid] = {"id": cid, "type": "woolpuff", "pos": at, "hp": 20.0, "max_hp": 20.0, "alive": true, "map_id": int(p.get("map_id", 1)), "tamed": false}
	InventoryOps.add(p["inv"], "berry", 10)
	InventoryOps.remove(p["inv"], "petui_collar", InventoryOps.count(p["inv"], "petui_collar"))
	InventoryOps.add(p["inv"], "petui_collar", 1)
	var st: Dictionary = AiBrain.table(sim)[ai]
	st["frozen"] = true                          # only AiTamer acts in this test
	for i in 60:
		if bool(sim.world.creatures[cid].get("tamed", false)): break
		sim.world.creatures[cid]["pos"] = at       # keep it still for the test
		if not AiTamer.step(sim, ai, st): t.check(false, "AiTamer stalled at step %d" % i); break
		for k in 12: sim.step()
		sim.world.players[ai]["hp"] = 100.0
	var c: Dictionary = sim.world.creatures[cid]
	t.check(bool(c.get("tamed", false)), "the AI tamed the woolpuff")
	t.eq(str(c.get("owner", "")), ai, "the AI is the owner")
	t.eq(AiTamer.pets_of(sim, ai), 1, "one pet counted")
	t.eq(int(st["stats"].get("tamed", 0)), 1, "stat recorded")
	t.eq(InventoryOps.count(p["inv"], "petui_collar"), 0, "the collar was consumed")

	# a species that must be stunned first (cow): the AI equips the club, clubs it weak, feeds, captures
	var cow := "cow_test"
	sim.world.creatures[cow] = {"id": cow, "type": "cow", "pos": at + Vector3(0, 0, 6), "hp": 40.0, "max_hp": 40.0, "alive": true, "map_id": int(p.get("map_id", 1)), "tamed": false}
	InventoryOps.add(p["inv"], "wheat", 10)
	InventoryOps.add(p["inv"], "petui_collar", 1)
	InventoryOps.add(p["inv"], "stone_club", 1)
	st["tame"] = {"cid": cow, "since": sim.world.tick}
	var cpos: Vector3 = sim.world.creatures[cow]["pos"]
	for i in 200:
		if bool(sim.world.creatures[cow].get("tamed", false)): break
		sim.world.creatures[cow]["pos"] = cpos
		if not AiTamer.step(sim, ai, st): t.check(false, "AiTamer stalled on the cow at %d" % i); break
		for k in 14: sim.step()
		sim.world.players[ai]["hp"] = 100.0
	t.check(bool(sim.world.creatures[cow].get("tamed", false)), "the AI stunned, fed and tamed the cow")
	t.check(bool(sim.world.creatures[cow].get("alive", true)), "and did not kill it")

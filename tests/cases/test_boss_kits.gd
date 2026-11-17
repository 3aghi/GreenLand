extends RefCounted
## Boss kits: per-type summons and speed per phase, capped, and not repeated.

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "game data loads")
	for btype in BossKitsSystem.KITS:
		t.check(not data.get_def("creatures", str(btype)).is_empty(), "kit %s names a real creature" % btype)
		var kit: Dictionary = BossKitsSystem.KITS[btype]
		for ph in kit.get("summon", {}):
			t.check(not data.get_def("creatures", str(kit["summon"][ph]["type"])).is_empty(), "%s summons a real creature" % btype)
	var sim := Simulation.new(data)
	sim.add_player("p", "Fighter")
	var arena := Vector3(2500.0, 5.0, 0.0)
	sim.world.players["p"]["pos"] = arena + Vector3(40.0, 0.0, 0.0)
	var id := "kit_boss"
	sim.world.creatures[id] = {"id": id, "type": "black_alpha_wolf", "pos": arena, "hp": 180.0, "max_hp": 180.0, "alive": true, "boss": true, "owner": "", "tamed": false, "map_id": 1}
	for n in 8: sim.step()
	t.eq(BossKitsSystem.minion_count(sim, id), 0, "no minions in phase 1")
	t.check(float(sim.world.creatures[id].get("speed_mult", 1.0)) == 1.0 or not sim.world.creatures[id].has("speed_mult"), "phase 1 normal speed")
	sim.world.creatures[id]["hp"] = 100.0   # 55 % -> phase 2
	for n in 12: sim.step()
	t.eq(BossKitsSystem.minion_count(sim, id), 2, "phase 2 summons two minions")
	t.check(float(sim.world.creatures[id]["speed_mult"]) > 1.1, "phase 2 is faster")
	for n in 40: sim.step()
	t.eq(BossKitsSystem.minion_count(sim, id), 2, "kit fires once per phase")
	sim.world.creatures[id]["hp"] = 30.0    # phase 3
	for n in 12: sim.step()
	t.eq(BossKitsSystem.minion_count(sim, id), 4, "phase 3 adds two more (cap 4)")
	t.check(float(sim.world.creatures[id]["speed_mult"]) >= 1.3, "enraged speed")
	t.check(BossKitsSystem.summon(sim, id, sim.world.creatures[id], {"type": "shadow_wolf", "count": 3}) == 0, "summon respects the cap")

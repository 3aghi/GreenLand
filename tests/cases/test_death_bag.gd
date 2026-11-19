extends RefCounted
## Persistent death-bag creation, ownership, snapshot recovery and idempotent pickup.

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "game data loads for death-bag tests")
	var sim := Simulation.new(data)
	sim.add_player("owner", "Owner")
	sim.add_player("other", "Other")
	var player: Dictionary = sim.world.players["owner"]
	player["pos"] = sim.spawn_point()
	player["inv"] = {"coin": 100, "wood": 10, "bandage": 2}
	var survival := SurvivalSystem.new()
	survival._die(sim, player)
	t.eq(int(player["inv"].get("coin", 0)), 90, "existing ten-percent coin loss remains")
	t.eq(int(player["inv"].get("wood", 0)), 0, "configured death inventory moves into bag")
	var bags: Dictionary = sim.world.flags.get("death_bags", {})
	t.eq(bags.size(), 1, "death creates one persistent bag")
	var bag_id := str(bags.keys()[0])
	t.eq(int(bags[bag_id]["inv"]["wood"]), 10, "bag stores dropped wood stack")
	t.eq(int(bags[bag_id]["inv"]["bandage"]), 2, "bag stores dropped consumables")
	t.eq(bags[bag_id]["pos"], sim.spawn_point(), "bag is placed at exact death position")
	var restored := WorldState.from_dict(sim.snapshot())
	t.check(restored.flags.get("death_bags", {}).has(bag_id), "bag and marker survive world snapshot round-trip")
	var not_owner := sim.submit("other", {"type": Ids.CMD_RECOVER_DEATH_BAG, "bag_id": bag_id})
	t.eq(str(not_owner.get("error", "")), "not_owner", "another player cannot loot a personal death bag")
	var recovered := sim.submit("owner", {"type": Ids.CMD_RECOVER_DEATH_BAG, "bag_id": bag_id})
	t.check(bool(recovered.get("ok", false)), "owner can recover bag at its location")
	t.eq(int(player["inv"]["wood"]), 10, "pickup returns dropped stack exactly once")
	t.check(not sim.world.flags.get("death_bags", {}).has(bag_id), "pickup removes world bag and map marker")
	var duplicate := sim.submit("owner", {"type": Ids.CMD_RECOVER_DEATH_BAG, "bag_id": bag_id})
	t.eq(str(duplicate.get("error", "")), "already_recovered", "repeated pickup cannot duplicate inventory")
	t.eq(int(player["inv"]["wood"]), 10, "duplicate pickup leaves inventory unchanged")

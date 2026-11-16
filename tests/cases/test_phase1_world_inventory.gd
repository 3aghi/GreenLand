extends RefCounted
## Deterministic terrain and authoritative inventory command coverage.

func run(t: TestCtx) -> void:
	var center := TerrainSampler.height_at(12345, 0.0, 0.0)
	t.check(center > Rules.WATER_LEVEL, "starter island centre is above water")
	t.check(TerrainSampler.is_water(12345, 21000.0, -1000.0), "far ocean sample is underwater")
	t.eq(TerrainSampler.height_at(77, 12.5, -8.0), TerrainSampler.height_at(77, 12.5, -8.0), "terrain sample is deterministic")
	var data := GameData.new()
	t.check(data.load_all(), "game data loads for inventory test")
	var sim := Simulation.new(data)
	sim.add_player("tester", "Tester")
	var player: Dictionary = sim.world.players["tester"]
	player["inv"]["berry"] = 2
	var used := sim.submit("tester", {"type": Ids.CMD_USE_ITEM, "item_id": "berry"})
	t.check(bool(used.get("ok", false)), "usable item command succeeds")
	t.eq(int(player["inv"].get("berry", 0)), 1, "using item consumes one")
	t.eq(float(player["food"]), 100.0, "food restored and clamped")
	var moved := sim.submit("tester", {"type": Ids.CMD_MOVE_ITEM, "item_id": "berry", "slot": 0})
	t.check(bool(moved.get("ok", false)), "hotbar assignment succeeds")
	t.eq(str(player["hotbar"][0]), "berry", "hotbar slot stores item id")
	var dropped := sim.submit("tester", {"type": Ids.CMD_DROP_ITEM, "item_id": "berry", "amount": 1})
	t.check(bool(dropped.get("ok", false)), "drop command succeeds")
	t.eq(int(player["inv"].get("berry", 0)), 0, "drop removes requested amount")
	var invalid := sim.submit("tester", {"type": Ids.CMD_USE_ITEM, "item_id": "not_real"})
	t.eq(str(invalid.get("error", "")), "unknown_item", "unknown item is rejected")

	player["pos"] = shore_pos(sim.world.world_seed)
	player["yaw"] = 0.0
	player["water"] = 50.0
	var drank := sim.submit("tester", {"type": Ids.CMD_DRINK_WATER})
	t.check(bool(drank.get("ok", false)), "player can drink when water is directly ahead")
	t.eq(float(player["water"]), 75.0, "natural water restores thirst")

static func shore_pos(seed_value: int) -> Vector3:
	var z := 0.0
	while z > -900.0 and not TerrainSampler.is_water(seed_value, 40.0, z): z -= 1.0
	return Vector3(40.0, 0.0, z + 2.0)

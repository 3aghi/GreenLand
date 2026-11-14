extends RefCounted
## Cooking station, recipe input/output and well-fed buff consumption.

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "content loads for cooking test")
	var sim := Simulation.new(data)
	sim.add_player("cook", "Cook")
	var player: Dictionary = sim.world.players["cook"]
	player["inv"] = {"wood": 3, "stone": 2, "raw_meat": 1}
	var no_station := sim.submit("cook", {"type": Ids.CMD_COOK, "recipe_id": "cooked_meat"})
	t.eq(str(no_station.get("error", "")), "station_required", "cooking requires a station")
	var placed := sim.submit("cook", {"type": Ids.CMD_PLACE_STRUCTURE, "building_id": "campfire", "pos": player["pos"], "yaw": 0.0})
	t.check(bool(placed.get("ok", false)), "campfire can be placed")
	var cooked := sim.submit("cook", {"type": Ids.CMD_COOK, "recipe_id": "cooked_meat"})
	t.check(bool(cooked.get("ok", false)), "cooking command succeeds")
	var result_count := int(player["inv"].get("cooked_meat", 0)) + int(player["inv"].get("burnt_food", 0))
	t.eq(result_count, 1, "cooking yields food or burnt result")
	player["inv"]["cooked_meat"] = 1
	var used := sim.submit("cook", {"type": Ids.CMD_USE_ITEM, "item_id": "cooked_meat"})
	t.check(bool(used.get("ok", false)), "cooked food can be eaten")
	t.check(StatusEffectSystem.has(player, "well_fed"), "cooked meal applies well-fed effect")

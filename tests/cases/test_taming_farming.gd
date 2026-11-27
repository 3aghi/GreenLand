extends RefCounted
## Taming ownership, pet command and animal-pen production.

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "content loads for pet test")
	var sim := Simulation.new(data)
	sim.add_player("keeper", "Keeper")
	var player: Dictionary = sim.world.players["keeper"]
	player["inv"] = {"berry": 1, "plank": 8, "rope": 3, "petui_collar": 1}
	var pos: Vector3 = player["pos"]
	sim.world.creatures["woolpet"] = {"id": "woolpet", "type": "woolpuff", "pos": pos + Vector3(1.0, 0.0, 0.0), "hp": 14, "max_hp": 14, "alive": true, "tamed": false, "owner": ""}
	var fed := sim.submit("keeper", {"type": Ids.CMD_TAME_FEED, "creature_id": "woolpet", "item_id": "berry"})
	t.check(bool(fed.get("ok", false)), "valid food advances taming")
	t.check(bool(sim.world.creatures["woolpet"].get("tame_ready", false)), "favourite food makes the creature capture-ready")
	t.check(not bool(sim.world.creatures["woolpet"].get("tamed", false)), "food alone does not grant ownership")
	var captured := sim.submit("keeper", {"type": "petui_capture", "creature_id": "woolpet"})
	t.check(bool(captured.get("ok", false)), "farm animal is captured with a collar")
	t.check(bool(sim.world.creatures["woolpet"]["tamed"]), "capture tool grants ownership")
	var command := sim.submit("keeper", {"type": Ids.CMD_PET_COMMAND, "creature_id": "woolpet", "command": "stay"})
	t.check(bool(command.get("ok", false)), "owner can command pet to stay")
	var pen := sim.submit("keeper", {"type": Ids.CMD_PLACE_STRUCTURE, "building_id": "animal_pen", "pos": pos, "yaw": 0.0})
	t.check(bool(pen.get("ok", false)), "animal pen placement succeeds")
	sim.world.creatures["woolpet"]["pet_command"] = "stay"
	for i in 1200: sim.step()
	t.check(int(player["inv"].get("wool", 0)) >= 1, "animal pen produces wool from farm pet")
	# a mixed pen: chicken + cow add egg and milk and the harmony bonus
	for k in ["hen", "moo"]:
		sim.world.creatures[k] = {"id": k, "type": "chicken" if k == "hen" else "cow", "pos": pos + Vector3(-1.0, 0.0, 1.0), "hp": 10, "max_hp": 10, "alive": true, "tamed": true, "owner": "keeper", "role": "farm"}
	var pen_id := ""
	for sid in sim.world.structures:
		if str(sim.world.structures[sid].get("building_id", "")) == "animal_pen": pen_id = str(sid)
	sim.world.structures[pen_id]["last_farm_tick"] = -100000
	var wool_before := int(player["inv"].get("wool", 0))
	for i in 70: sim.step()
	t.check(int(player["inv"].get("egg", 0)) >= 1 and int(player["inv"].get("milk", 0)) >= 1, "mixed pen yields eggs and milk")
	t.check(int(sim.world.structures[pen_id].get("harmony", 0)) >= 3, "pen reports its species harmony")
	t.check(int(player["inv"].get("wool", 0)) >= wool_before + 2, "harmony bonus raises the wool yield")
	# a starving animal stops producing until it is fed
	sim.world.creatures["hen"]["pet_hunger"] = 5.0
	sim.world.creatures["moo"]["pet_hunger"] = 100.0
	var eggs_before := int(player["inv"].get("egg", 0))
	sim.world.structures[pen_id]["last_farm_tick"] = -100000
	for i in 70: sim.step()
	t.eq(int(player["inv"].get("egg", 0)), eggs_before, "a hungry hen lays nothing")

	# a water pump near a crop field irrigates it: shorter grow time, and not for far-away fields
	var farm := Simulation.new(data)
	farm.add_player("f", "Farmer")
	var fp: Dictionary = farm.world.players["f"]
	fp["inv"] = {"soil": 12, "plank": 12, "iron_ingot": 2, "rope": 2, "wheat_seed": 8}
	fp["level"] = 10
	fp["blueprints"] = ["water_pump"]
	var base: Vector3 = fp["pos"]
	fp["pos"] = base
	var placed := farm.submit("f", {"type": Ids.CMD_PLACE_STRUCTURE, "building_id": "crop_field", "pos": base + Vector3(4, 0, 0), "yaw": 0.0})
	t.check(bool(placed.get("ok", false)), "field placed: %s" % str(placed))
	var fields: Array = []
	for sid in farm.world.structures:
		if str(farm.world.structures[sid].get("building_id", "")) == "crop_field": fields.append(farm.world.structures[sid])
	var far_field := {"pos": (fields[0]["pos"] as Vector3) + Vector3(30, 0, 0)}
	var plain: int = FarmingSystem._grow_ticks(farm, data.get_def("crops", "wheat_seed"), fields[0])
	fp["pos"] = fields[0]["pos"]
	var pump := farm.submit("f", {"type": Ids.CMD_PLACE_STRUCTURE, "building_id": "water_pump", "pos": fields[0]["pos"] + Vector3(3, 0, 0), "yaw": 0.0})
	t.check(bool(pump.get("ok", false)), "water pump placed: %s" % str(pump))
	var wet: int = FarmingSystem._grow_ticks(farm, data.get_def("crops", "wheat_seed"), fields[0])
	var far: int = FarmingSystem._grow_ticks(farm, data.get_def("crops", "wheat_seed"), far_field)
	t.check(wet < plain, "irrigated field grows faster")
	t.eq(far, plain, "a field out of pump range is unchanged")

	# advanced kitchen: the range unlocks multi-step dishes (milk -> butter/cheese -> pasta -> feast)
	var chef := Simulation.new(data)
	chef.add_player("c", "Chef")
	var cp: Dictionary = chef.world.players["c"]
	cp["level"] = 30
	cp["blueprints"] = ["kitchen_range"]
	cp["skills"] = {"cooking": 30}
	cp["inv"] = {"stone": 16, "iron_ingot": 4, "plank": 6, "milk": 10, "fresh_water": 2, "flour": 4, "egg": 1, "honey": 1, "raw_meat": 2, "berry": 1, "truffle": 1, "gl_copper_ingot": 1}
	var no_range := chef.submit("c", {"type": Ids.CMD_COOK, "recipe_id": "pasta"})
	t.eq(str(no_range.get("error", "")), "station_required", "pasta needs the range")
	var range_placed := chef.submit("c", {"type": Ids.CMD_PLACE_STRUCTURE, "building_id": "kitchen_range", "pos": cp["pos"] + Vector3(2, 0, 0), "yaw": 0.0})
	t.check(bool(range_placed.get("ok", false)), "kitchen range placed: %s" % str(range_placed))
	chef.rng.seed = 1
	for rid in ["butter", "butter", "cheese", "pasta", "sausage", "honey_pastry", "cheese_pasta", "chefs_feast"]:
		var cooked := chef.submit("c", {"type": Ids.CMD_COOK, "recipe_id": rid})
		t.check(bool(cooked.get("ok", false)), "cook %s: %s" % [rid, str(cooked)])

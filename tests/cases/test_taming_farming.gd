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

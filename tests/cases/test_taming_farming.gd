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

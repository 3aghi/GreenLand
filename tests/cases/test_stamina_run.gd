# Running on foot drains stamina; at zero the player is tired and limited to walking pace until recovered.
extends RefCounted

func run(t: TestCtx) -> void:
	var data := GameData.new()
	data.load_all()
	var sim := Simulation.new(data)
	var pid := "runner"
	sim.add_player(pid, "R")
	sim.step()
	sim.world.flags["npcs"] = {}
	sim.world.structures.clear()
	var p: Dictionary = sim.world.players[pid]
	p["pos"] = Vector3(300, TerrainSampler.height_at(sim.world.world_seed, 300, 300), 300)
	p["last_move_tick"] = sim.world.tick
	p["stamina"] = 20.0
	var pos: Vector3 = p["pos"]
	var tired_seen := false
	for i in 60:
		# 5.8 m/s sprint = 0.29 m per 0.05 s tick
		pos.x += 0.29
		pos.y = TerrainSampler.height_at(sim.world.world_seed, pos.x, pos.z)
		sim.world.tick += 1
		sim.submit(pid, {"type": Ids.CMD_MOVE, "pos": pos, "yaw": 0.0})
		if bool(p.get("tired", false)): tired_seen = true
	t.check(tired_seen, "sprinting with low stamina makes the player tired")
	t.check(float(p["stamina"]) <= 1.0, "stamina is spent while running")
	# walking pace never drains
	p["stamina"] = 50.0
	p["tired"] = false
	var before := float(p["stamina"])
	for i in 20:
		pos.x += 0.12
		pos.y = TerrainSampler.height_at(sim.world.world_seed, pos.x, pos.z)
		sim.world.tick += 1
		sim.submit(pid, {"type": Ids.CMD_MOVE, "pos": pos, "yaw": 0.0})
	t.check(float(p["stamina"]) >= before, "walking does not cost stamina")
	# recovery clears the tired flag
	p["tired"] = true
	p["stamina"] = 31.0
	SurvivalSystem.regen_stamina(p, 0.1, sim.world.tick + 100)
	t.check(not bool(p["tired"]), "tired ends once stamina recovers")

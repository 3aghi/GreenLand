extends RefCounted
## Server-side collision: baked circles exist, match the client footprints, and MovementSystem refuses walls.

func run(t) -> void:
	_movement(t)
	t.check(LandmarkColliders.count() > 50, "baked colliders loaded (%d)" % LandmarkColliders.count())
	var wd := WorldDef.shared()
	var v := LandmarkView.new()
	v.setup(1234, wd)
	var amber: Dictionary = wd.find(wd.landmarks(), "lm_amber_market")
	var ap := amber["pos"] as Array
	var cx := float(ap[0])
	var cz := float(ap[1])
	v.refresh(Vector3(cx, 0.0, cz))
	t.check(LandmarkColliders.blocked(cx, cz), "the market centre is solid on the server")
	t.check(not LandmarkColliders.blocked(cx + 200.0, cz + 200.0), "open ground is free")
	# Baked data agrees with what the client builds (guards against a stale bake after plan changes).
	var stale := 0
	for dx in range(-30, 31, 3):
		for dz in range(-30, 31, 3):
			var x := cx + float(dx)
			var z := cz + float(dz)
			if v.is_blocked(x, z, LandmarkColliders.SERVER_RADIUS) != LandmarkColliders.blocked(x, z): stale += 1
	t.check(stale == 0, "baked colliders match LandmarkView (%d mismatches) - rerun tools/bake/bake_colliders.gd" % stale)
	v.free()

func _movement(t) -> void:
	var data := GameData.new()
	data.load_all()
	var sim := Simulation.new(data)
	sim.add_player("a", "Walker")
	var amber: Dictionary = WorldDef.shared().find(WorldDef.shared().landmarks(), "lm_amber_market")
	var ap := amber["pos"] as Array
	var seed := sim.world.world_seed
	# Stand just outside the market stone, then try to step into the centre.
	var out := Vector3(float(ap[0]) + 9.0, 0.0, float(ap[1]))
	out.y = TerrainSampler.height_at(seed, out.x, out.z)
	sim.world.players["a"]["pos"] = out
	sim.world.players["a"]["last_move_tick"] = sim.world.tick
	for i in 60: sim.step()
	var inside := Vector3(float(ap[0]), 0.0, float(ap[1]))
	inside.y = TerrainSampler.height_at(seed, inside.x, inside.z)
	var r := sim.submit("a", {"type": Ids.CMD_MOVE, "pos": inside, "yaw": 0.0})
	t.check(not bool(r["ok"]), "the host refuses a move into a building")
	t.check(sim.world.players["a"]["pos"] == out, "the player stays where they were")


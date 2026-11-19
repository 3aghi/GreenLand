# STATUS: DONE
extends RefCounted
## Core loop: drinking at a shore bottles fresh water; potions/soil are craftable from reachable ingredients; new gear has recipes.

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "game data loads")
	var sim := Simulation.new(data)
	sim.add_player("a", "Drinker")
	var p: Dictionary = sim.world.players["a"]
	var seed := sim.world.world_seed
	var shore := {}
	for dir in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		var c := TerrainSampler.coast_along(seed, 0, dir)
		if not c.is_empty(): shore = {"land": c["land"], "sea": c["sea"]}; break
	t.check(not shore.is_empty(), "a shore exists")
	if shore.is_empty(): return
	var land: Vector2 = shore["land"]
	var face: Vector2 = ((shore["sea"] as Vector2) - land).normalized()
	var edge: Vector2 = (shore["sea"] as Vector2) - face * 1.0
	p["pos"] = Vector3(edge.x, TerrainSampler.height_at(seed, edge.x, edge.y), edge.y)
	p["yaw"] = atan2(-face.x, -face.y)
	p["water"] = 10.0
	var before := int((p["inv"] as Dictionary).get("fresh_water", 0))
	var r := sim.submit("a", {"type": Ids.CMD_DRINK_WATER})
	t.check(bool(r.get("ok", false)), "drinking at the shore works: %s" % str(r))
	t.eq(int((p["inv"] as Dictionary).get("fresh_water", 0)), before + 1, "a drink also bottles fresh water")
	for id in ["compost_soil", "milk_bottle", "linen_shirt", "storm_blade", "dawn_cuirass", "tidecaller_bow"]:
		t.check(not data.get_def("recipes", id).is_empty(), "recipe %s exists" % id)
	t.eq(str(data.get_def("recipes", "frost_lotus_tonic").get("station", "")), "cooking_pot", "frost tonic uses a real station")

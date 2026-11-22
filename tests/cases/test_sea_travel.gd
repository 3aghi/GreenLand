extends RefCounted
## Island access: docks and beacons on every island, boarding, sailing, landing, beacon fast travel.

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "game data loads")
	var sim := Simulation.new(data)
	sim.add_player("s", "Sailor")
	sim.step()
	var docks: Array = []
	var beacons: Array = []
	for sid in sim.world.structures:
		var st: Dictionary = sim.world.structures[sid]
		if str(st.get("building_id", "")) == "boat_dock" and bool(st.get("world_dock", false)): docks.append(st)
		elif str(st.get("building_id", "")) == "beacon" and str(st.get("landmark", "")) != "": beacons.append(st)
	t.check(docks.size() >= 10, "docks seeded on islands (%d)" % docks.size())
	t.check(beacons.size() >= 4, "island beacons seeded (%d)" % beacons.size())
	var islands := {}
	var seed_value: int = sim.world.world_seed
	for d in docks:
		var p: Vector3 = d["pos"]
		t.check(not TerrainSampler.is_water(seed_value, p.x, p.z), "dock %s stands on land" % str(d["id"]))
		var sea: Vector3 = d["sea_pos"]
		t.check(TerrainSampler.is_water(seed_value, sea.x, sea.z), "dock %s has open water beside it" % str(d["id"]))
		islands[str(d["island"])] = true
	t.eq(islands.size(), 13, "every island has a dock")
	# Seeding is idempotent.
	var before := sim.world.structures.size()
	sim.step()
	t.eq(sim.world.structures.size(), before, "no duplicate seeding")

	# Board at the first dock, sail, land.
	var dock: Dictionary = docks[0]
	var me: Dictionary = sim.world.players["s"]
	me["pos"] = dock["pos"]
	var r := sim.submit("s", {"type": Ids.CMD_INTERACT, "structure_id": str(dock["id"])})
	t.check(bool(r.get("ok", false)), "interact with dock succeeds: %s" % str(r))
	t.eq(str(me.get("vehicle", "")), "boat", "player is sailing")
	var sea: Vector3 = dock["sea_pos"]
	t.check(me["pos"].distance_to(sea) < 1.0, "boarded at the water beside the dock")
	# Move over water at boat speed, farther than walking speed would allow.
	var dir: Vector3 = sea - (dock["pos"] as Vector3)
	dir.y = 0.0
	dir = dir.normalized()
	for n in 40: sim.step()
	var target: Vector3 = sea + dir * 14.0
	target.y = Rules.BOAT_WATER_Y
	t.check(TerrainSampler.is_water(seed_value, target.x, target.z), "test target is water")
	var mv := sim.submit("s", {"type": Ids.CMD_MOVE, "pos": target, "yaw": 0.0})
	t.check(bool(mv.get("ok", false)), "boat can move across water: %s" % str(mv))
	# Walking players still cannot enter water.
	me["vehicle"] = ""
	for n in 40: sim.step()
	var wr := sim.submit("s", {"type": Ids.CMD_MOVE, "pos": target + dir * 2.0, "yaw": 0.0})
	t.check(not bool(wr.get("ok", true)), "on foot: water is refused")
	# Landing: boat steps onto dry land.
	me["pos"] = sea
	me["vehicle"] = "boat"
	me["last_move_tick"] = sim.world.tick - 400
	var landp: Vector3 = dock["pos"]
	var lr := sim.submit("s", {"type": Ids.CMD_MOVE, "pos": Vector3(landp.x, TerrainSampler.height_at(seed_value, landp.x, landp.z), landp.z), "yaw": 0.0})
	t.check(bool(lr.get("ok", false)), "sailing into the shore lands the player: %s" % str(lr))
	t.eq(str(me.get("vehicle", "")), "", "no longer sailing after landing")

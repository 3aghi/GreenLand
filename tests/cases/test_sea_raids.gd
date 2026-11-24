extends RefCounted
## Pirate raids: open-sea spawn, hull damage, sinking, mending, and cannon retaliation.

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "content loads")
	for id in ["pirate_skiff", "pirate_cutter"]:
		t.check(CreatureModels.has_model(id), "%s has a ship model" % id)
		t.check(bool(data.get_def("creatures", id).get("ship", false)), "%s is a ship" % id)
	var sim := Simulation.new(data)
	sim.add_player("cap", "Captain")
	var pl: Dictionary = sim.world.players["cap"]
	# find open water far from every coast
	var sea := Vector3.INF
	for r in [60000.0, 80000.0, 100000.0, 40000.0]:
		for k in 16:
			var a := TAU * float(k) / 16.0
			var p := Vector3(cos(a) * r, 0, sin(a) * r)
			if SeaRaidSystem.is_open_sea(sim, p): sea = p; break
		if sea != Vector3.INF: break
	t.check(sea != Vector3.INF, "an open-sea point exists")
	if sea == Vector3.INF: return
	pl["pos"] = sea
	var sid := sim.world.new_id("s")
	sim.world.structures[sid] = {"id": sid, "building_id": "vessel_sloop", "type": "vessel_sloop", "owner": "cap", "pos": Vector3(sea.x, Rules.BOAT_WATER_Y, sea.z), "yaw": 0.0, "hp": 440, "map_id": 1, "inv": {}, "driver": "cap"}
	pl["vessel_id"] = sid
	pl["inv"] = {"stone": 10}
	var raider := SeaRaidSystem.spawn_raider(sim, "cap", sim.world.structures[sid])
	t.check(raider != "", "raider spawns on water near the vessel")
	var rc: Dictionary = sim.world.creatures[raider]
	t.check(TerrainSampler.is_water(sim.world.world_seed, rc["pos"].x, rc["pos"].z), "raider floats on water")
	# the raider closes in and shells the hull
	var hp0 := int(sim.world.structures[sid]["hp"])
	for i in 600: sim.step()
	t.check(int(sim.world.structures[sid]["hp"]) < hp0, "hull took cannon fire (%d -> %d)" % [hp0, int(sim.world.structures[sid]["hp"])])
	# the captain's cannons answer
	var best := 99999.0
	rc["hp"] = 30.0
	var fired := sim.submit("cap", {"type": Ids.CMD_VESSEL_FIRE})
	# the raider may be outside the firing arc; face it
	var dx: float = rc["pos"].x - sim.world.structures[sid]["pos"].x
	var dz: float = rc["pos"].z - sim.world.structures[sid]["pos"].z
	sim.world.structures[sid]["yaw"] = atan2(dx, dz)
	sim.world.structures[sid]["cannon_next_tick"] = 0
	fired = sim.submit("cap", {"type": Ids.CMD_VESSEL_FIRE})
	t.check(bool(fired.get("ok", false)), "cannons can target a pirate ship: %s" % str(fired))
	t.check(not bool(rc.get("alive", true)), "cannon volley sinks the wounded raider")
	# direct hull kill sinks the vessel and salvages
	VesselSystem.damage_hull(sim, sid, 9999.0, "test")
	t.check(not sim.world.structures.has(sid), "a destroyed hull sinks")
	t.check(int(pl["inv"].get("plank", 0)) >= 2, "owner salvages planks")
	t.check(str(pl.get("vessel_id", "")) == "", "captain is thrown clear")
	# peace: mending
	var s2 := sim.world.new_id("s")
	sim.world.structures[s2] = {"id": s2, "building_id": "vessel_skiff", "type": "vessel_skiff", "owner": "cap", "pos": Vector3(sea.x, Rules.BOAT_WATER_Y, sea.z), "yaw": 0.0, "hp": 100, "map_id": 1, "inv": {}, "driver": ""}
	VesselSystem.mend_hulls(sim, {})
	t.check(int(sim.world.structures[s2]["hp"]) > 100, "hull mends in peace")
	VesselSystem.mend_hulls(sim, {s2: true})
	var after := int(sim.world.structures[s2]["hp"])
	VesselSystem.mend_hulls(sim, {s2: true})
	t.eq(int(sim.world.structures[s2]["hp"]), after, "no mending while a raider is near")

	# the periodic system raids a captain who has been sailing open water for a while
	var sim2 := Simulation.new(data)
	sim2.add_player("cap", "Captain")
	var p2: Dictionary = sim2.world.players["cap"]
	p2["pos"] = sea
	var v2 := sim2.world.new_id("s")
	sim2.world.structures[v2] = {"id": v2, "building_id": "vessel_galleon", "type": "vessel_galleon", "owner": "cap", "pos": Vector3(sea.x, Rules.BOAT_WATER_Y, sea.z), "yaw": 0.0, "hp": 680, "map_id": 1, "inv": {}, "driver": "cap"}
	p2["vessel_id"] = v2
	var raids := 0
	for i in 100 * 30:
		sim2.step()
		if i % 100 == 0:
			for cid in sim2.world.creatures:
				if str(sim2.world.creatures[cid].get("raid_owner", "")) == "cap": raids += 1
			if raids > 0: break
	t.check(raids > 0, "open-sea sailing eventually draws a raid")
	# near land nothing happens
	var sim3 := Simulation.new(data)
	sim3.add_player("cap", "Captain")
	var p3: Dictionary = sim3.world.players["cap"]
	t.check(not SeaRaidSystem.is_open_sea(sim3, p3["pos"]), "the starting coast is not open sea")

	# repairing: planks + rope restore hull; refused when intact, not aboard or short of materials
	var sim4 := Simulation.new(data)
	sim4.add_player("cap", "Captain")
	var p4: Dictionary = sim4.world.players["cap"]
	var v4 := sim4.world.new_id("s")
	sim4.world.structures[v4] = {"id": v4, "building_id": "vessel_sloop", "type": "vessel_sloop", "owner": "cap", "pos": Vector3(sea.x, Rules.BOAT_WATER_Y, sea.z), "yaw": 0.0, "hp": 200, "map_id": 1, "inv": {}, "driver": "cap"}
	t.eq(str(sim4.submit("cap", {"type": Ids.CMD_VESSEL_REPAIR}).get("error", "")), "not_aboard", "repair needs you aboard")
	p4["vessel_id"] = v4
	p4["inv"] = {}
	t.eq(str(sim4.submit("cap", {"type": Ids.CMD_VESSEL_REPAIR}).get("error", "")), "missing_item", "repair needs planks and rope")
	p4["inv"] = {"plank": 9, "rope": 3}
	var fixed := sim4.submit("cap", {"type": Ids.CMD_VESSEL_REPAIR})
	t.check(bool(fixed.get("ok", false)), "repair works: %s" % str(fixed))
	t.eq(int(sim4.world.structures[v4]["hp"]), 200 + int(ceil(440 * 0.3)), "hull gains 30% of max")
	t.eq(int(p4["inv"].get("plank", 0)), 9 - int(VesselSystem.repair_cost(440)["plank"]), "planks spent")
	sim4.world.structures[v4]["hp"] = 440
	t.eq(str(sim4.submit("cap", {"type": Ids.CMD_VESSEL_REPAIR}).get("error", "")), "hull_intact", "no repair at full hull")
	var hs := HullUI.read(p4, sim4.world.structures, data)
	t.check(bool(hs["shown"]) and not bool(hs["damaged"]) and absf(float(hs["frac"]) - 1.0) < 0.001, "hull bar reads a full hull")
	t.check(not bool(HullUI.read({}, sim4.world.structures, data)["shown"]), "hull bar hidden when not aboard")

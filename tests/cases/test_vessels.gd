extends RefCounted
## Vessels: kits, deploy rules per medium, driving, fuel, deck building and cargo, pickup.

var _sim: Simulation

func _water_spot(seed_value: int) -> Vector3:
	# Open sea well west of Aurelia: scan for a 12 m disc of water.
	for x in range(-24000, -16000, 400):
		for z in range(-3000, 3000, 400):
			var ok := true
			for off in [Vector2(0, 0), Vector2(12, 0), Vector2(-12, 0), Vector2(0, 12), Vector2(0, -12)]:
				if not TerrainSampler.is_water(seed_value, x + off.x, z + off.y): ok = false
			if ok: return Vector3(x, Rules.BOAT_WATER_Y, z)
	return Vector3.INF

func run(t: TestCtx) -> void:
	run_weapons(t)
	var data := GameData.new()
	t.check(data.load_all(), "vessels: data loads")
	for v in ["skiff", "sloop", "galleon", "steam_car", "airship"]:
		var b := data.get_def("buildings", "vessel_" + v)
		t.check(not b.is_empty() and b.has("vessel"), "vessel_%s building defined" % v)
		var kit := str(b["vessel"]["kit"])
		t.check(data.has_def("items", kit) and data.has_def("recipes", kit), "%s kit item + recipe exist" % v)
		t.eq(str(data.get_def("items", kit).get("place_vessel", "")), "vessel_" + v, "%s kit points at its vessel" % v)
	var sim := Simulation.new(data)
	sim.add_player("cap", "Captain")
	var seed_value: int = sim.world.world_seed
	var p: Dictionary = sim.world.players["cap"]
	var spot := _water_spot(seed_value)
	t.check(spot != Vector3.INF, "vessels: found open water to test on")
	if spot == Vector3.INF: return
	# --- a ship cannot be set down on land
	p["inv"] = {"kit_skiff": 1, "kit_sloop": 1, "kit_airship": 1, "kit_steam_car": 1, "fuel_canister": 3, "plank": 40, "bed": 0}
	var land := Vector3(0, TerrainSampler.height_at(seed_value, 0, 0), 0)
	p["pos"] = land
	var r := sim.submit("cap", {"type": Ids.CMD_VESSEL_DEPLOY, "item": "kit_skiff"})
	t.eq(str(r.get("error", "")), "needs_water", "a skiff cannot be deployed on land")
	var cr := sim.submit("cap", {"type": Ids.CMD_VESSEL_DEPLOY, "item": "kit_steam_car"})
	t.check(bool(cr.get("ok", false)), "the steam car deploys on land")
	var car_id := str(cr.get("structure_id", ""))
	# using the kit from the inventory does the same as the deploy command
	p["inv"]["kit_steam_car"] = 1
	p["pos"] = Vector3(-60, TerrainSampler.height_at(seed_value, -60, 0), 0)
	t.check(bool(sim.submit("cap", {"type": Ids.CMD_USE_ITEM, "item_id": "kit_steam_car"}).get("ok", false)), "using a kit deploys the vessel")
	# --- boat on water
	p["pos"] = spot
	p["last_move_tick"] = sim.world.tick
	var br := sim.submit("cap", {"type": Ids.CMD_VESSEL_DEPLOY, "item": "kit_sloop"})
	t.check(bool(br.get("ok", false)), "the sloop deploys on water")
	var sid := str(br.get("structure_id", ""))
	var boat: Dictionary = sim.world.structures[sid]
	t.check(int(p["inv"].get("kit_sloop", 0)) == 0, "the kit is consumed")
	# --- board and sail
	var bi := sim.submit("cap", {"type": Ids.CMD_INTERACT, "structure_id": sid})
	t.check(bool(bi.get("ok", false)), "the owner boards the sloop")
	t.eq(str(p["vessel_id"]), sid, "player records the vessel")
	# a second player rides along as a passenger
	sim.add_player("pal", "Pal")
	var pal: Dictionary = sim.world.players["pal"]
	pal["pos"] = (boat["pos"] as Vector3) + Vector3(1, 0, 0)
	var pb := sim.submit("pal", {"type": Ids.CMD_INTERACT, "structure_id": sid})
	t.check(bool(pb.get("ok", false)), "a second player boards as a passenger")
	t.eq(str(pal.get("vehicle", "")), "passenger", "passenger state is recorded")
	t.eq(str(boat.get("driver", "")), "cap", "the passenger does not take the helm")
	t.check(bool(sim.submit("pal", {"type": Ids.CMD_INTERACT, "structure_id": sid}).get("ok", false)), "the passenger can step off again")
	t.eq(str(pal.get("vehicle", "x")), "", "stepped off clears passenger state")
	# the sloop's cannons hit a hostile ahead and spend stones
	var yaw0 := float(boat.get("yaw", 0.0))
	var cpos: Vector3 = (boat["pos"] as Vector3) + Vector3(sin(yaw0), 0, cos(yaw0)) * 15.0
	var cnid := sim.world.new_id("c")
	sim.world.creatures[cnid] = {"id": cnid, "type": "brown_bear", "pos": cpos, "hp": 500.0, "max_hp": 500.0, "alive": true, "map_id": int(p.get("map_id", 1)), "tamed": false}
	p["inv"]["stone"] = 0
	t.eq(str(sim.submit("cap", {"type": Ids.CMD_VESSEL_FIRE}).get("error", "")), "no_ammo", "cannons need stones")
	p["inv"]["stone"] = 5
	var fr := sim.submit("cap", {"type": Ids.CMD_VESSEL_FIRE})
	t.check(bool(fr.get("ok", false)), "cannons fire at a hostile ahead (%s)" % str(fr.get("error", "")))
	t.check(float(sim.world.creatures[cnid]["hp"]) < 500.0, "the cannonball hurts the target")
	t.eq(int(p["inv"].get("stone", 0)), 3, "one stone per cannon")
	t.eq(str(sim.submit("cap", {"type": Ids.CMD_VESSEL_FIRE}).get("error", "")), "cooldown", "cannons reload")
	sim.world.creatures.erase(cnid)
	var start: Vector3 = boat["pos"]
	for i in 30: sim.step()
	var dest := start + Vector3(4, 0, 0)
	var mv := sim.submit("cap", {"type": Ids.CMD_MOVE, "pos": dest, "yaw": 1.0})
	t.check(bool(mv.get("ok", false)), "sailing over open water is accepted (%s)" % str(mv.get("error", "")))
	t.check(((boat["pos"] as Vector3).x - start.x) > 3.0, "the vessel followed the helm")
	for i in 30: sim.step()
	var shore := sim.submit("cap", {"type": Ids.CMD_MOVE, "pos": Vector3(0, 1, 0) + start * 0.0 + Vector3(start.x + 20000.0, 0, start.z), "yaw": 1.0})
	t.check(not bool(shore.get("ok", false)), "the ship cannot sail onto land / too fast")
	# --- cargo in the hold
	p["inv"]["wood"] = 10
	var put := sim.submit("cap", {"type": Ids.CMD_STORAGE_PUT, "structure_id": sid, "item": "wood", "count": 5})
	t.check(bool(put.get("ok", false)), "the hold takes cargo (%s)" % str(put.get("error", "")))
	t.eq(int((boat["inv"] as Dictionary).get("wood", 0)), 5, "cargo is stored on the vessel")
	# --- build a bed on deck, it rides along
	for i in 30: sim.step()
	p["inv"]["bed"] = 0
	p["inv"].merge({"cloth": 10, "feather": 10, "plank": 40}, true)
	var deck_pos: Vector3 = boat["pos"] + Vector3(1.0, 0, 0)
	p["pos"] = Vector3(deck_pos.x, VesselDeck.deck_y(boat), deck_pos.z)
	var pl := sim.submit("cap", {"type": Ids.CMD_PLACE_STRUCTURE, "building_id": "bed", "pos": deck_pos, "yaw": 0.0})
	t.check(bool(pl.get("ok", false)), "a bed can be built on the deck over water (%s)" % str(pl.get("error", "")))
	var on_deck := VesselSystem.attached(sim, sid)
	t.eq(on_deck.size(), 1, "the bed is attached to the vessel")
	if on_deck.size() == 1:
		var before: Vector3 = sim.world.structures[on_deck[0]]["pos"]
		for i in 30: sim.step()
		sim.submit("cap", {"type": Ids.CMD_MOVE, "pos": (p["pos"] as Vector3) + Vector3(3, 0, 0), "yaw": 0.0})
		t.check(((sim.world.structures[on_deck[0]]["pos"] as Vector3).x - before.x) > 1.0, "deck pieces travel with the ship")
	t.eq(str(sim.submit("cap", {"type": Ids.CMD_VESSEL_PICKUP, "structure_id": sid}).get("error", "")), "in_use", "a vessel in use cannot be picked up")
	# --- airship: needs fuel
	p["inv"]["kit_airship"] = 1
	var pad := Vector3(60, TerrainSampler.height_at(seed_value, 60, 0), 0)
	p["pos"] = pad
	p["vessel_id"] = ""; p["on_vessel"] = ""; p["vehicle"] = ""
	var ar := sim.submit("cap", {"type": Ids.CMD_VESSEL_DEPLOY, "item": "kit_airship"})
	t.check(bool(ar.get("ok", false)), "the airship deploys on flat ground (%s)" % str(ar.get("error", "")))
	var air: Dictionary = sim.world.structures[str(ar.get("structure_id", ""))]
	sim.submit("cap", {"type": Ids.CMD_INTERACT, "structure_id": air["id"]})
	for i in 30: sim.step()
	var nofuel := sim.submit("cap", {"type": Ids.CMD_MOVE, "pos": (air["pos"] as Vector3) + Vector3(5, 0, 0), "yaw": 0.0, "fly_y": 20.0})
	t.eq(str(nofuel.get("error", "")), "no_fuel", "the airship will not fly without fuel")
	InventoryOps.add(air["inv"], "fuel_canister", 2)
	for i in 30: sim.step()
	var fly := sim.submit("cap", {"type": Ids.CMD_MOVE, "pos": (air["pos"] as Vector3) + Vector3(5, 0, 0), "yaw": 0.0, "fly_y": 20.0})
	t.check(bool(fly.get("ok", false)), "with a fuel canister in the hold the airship flies (%s)" % str(fly.get("error", "")))
	t.check(float((air["pos"] as Vector3).y) > TerrainSampler.height_at(seed_value, air["pos"].x, air["pos"].z) + 3.0, "the airship is above the ground")
	t.check(int((air["inv"] as Dictionary).get("fuel_canister", 0)) == 1, "a canister was burnt into the tank")
	# --- others cannot take your vessel
	sim.add_player("thief", "Thief")
	sim.world.players["thief"]["pos"] = sim.world.structures[car_id]["pos"]
	var steal := sim.submit("thief", {"type": Ids.CMD_INTERACT, "structure_id": car_id})
	t.eq(str(steal.get("error", "")), "not_owner", "another player cannot board your car")
	# --- vessels cannot be placed from the build menu
	t.eq(str(sim.submit("cap", {"type": Ids.CMD_PLACE_STRUCTURE, "building_id": "vessel_skiff", "pos": pad}).get("error", "")), "use_kit", "vessels are deployed from kits only")

func run_weapons(t: TestCtx) -> void:
	var data := GameData.new()
	data.load_all()
	var sim := Simulation.new(data)
	sim.add_player("hunter", "Hunter")
	var p: Dictionary = sim.world.players["hunter"]
	p["inv"] = {"big_sword": 1, "bowgun": 1, "explosive_arrow": 5}
	var pos: Vector3 = p["pos"]
	var ids: Array = []
	for i in 3:
		var cid := sim.world.new_id("c")
		sim.world.creatures[cid] = {"id": cid, "type": "brown_bear", "pos": pos + Vector3(1.0 + i * 0.5, 0, 0), "hp": 500.0, "max_hp": 500.0, "alive": true, "map_id": int(p.get("map_id", 1)), "tamed": false}
		ids.append(cid)
	sim.submit("hunter", {"type": Ids.CMD_EQUIP, "item_id": "big_sword", "slot": "weapon"})
	for i in 40: sim.step()
	var r := sim.submit("hunter", {"type": Ids.CMD_ATTACK, "target_id": ids[0]})
	t.check(bool(r.get("ok", false)), "big sword hits (%s)" % str(r.get("error", "")))
	var hit_main := 500.0 - float(sim.world.creatures[ids[0]]["hp"])
	var hit_side := 500.0 - float(sim.world.creatures[ids[1]]["hp"])
	t.check(hit_main > 20.0, "primary target takes the swing (%.0f)" % hit_main)
	t.check(hit_side > 0.0 and hit_side < hit_main, "the sweep also hurts a neighbour for less (%.0f vs %.0f)" % [hit_side, hit_main])
	sim.submit("hunter", {"type": Ids.CMD_EQUIP, "item_id": "bowgun", "slot": "weapon"})
	for i in 60: sim.step()
	var before := float(sim.world.creatures[ids[2]]["hp"])
	var shot := sim.submit("hunter", {"type": Ids.CMD_ATTACK, "target_id": ids[2]})
	t.check(bool(shot.get("ok", false)), "bowgun fires an explosive arrow (%s)" % str(shot.get("error", "")))
	t.eq(int(p["inv"].get("explosive_arrow", 0)), 4, "one explosive arrow is used")
	t.check(float(sim.world.creatures[ids[2]]["hp"]) < before, "the arrow damages its target")

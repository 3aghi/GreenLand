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

extends RefCounted
## LandmarkView: deterministic cluster plans, every referenced model exists, streaming in/out by distance.

func run(t) -> void:
	var wd := WorldDef.shared()
	var built := 0
	for lm in wd.landmarks():
		var kind := str(lm["kind"])
		var plan := LandmarkView.plan(lm)
		if not LandmarkView.supported(kind):
			t.check(plan.is_empty(), "%s (%s): unsupported kinds build nothing" % [lm["id"], kind])
			continue
		built += 1
		t.check(plan.size() >= 5, "%s: cluster has pieces (%d)" % [lm["id"], plan.size()])
		t.check(plan == LandmarkView.plan(lm), "%s: plan is deterministic" % lm["id"])
		for piece in plan:
			t.check(ResourceLoader.exists(LandmarkView.DIR + str(piece["file"]) + ".glb"), "%s: model %s exists" % [lm["id"], piece["file"]])
			t.check(piece.has("w") or piece.has("h"), "%s: piece has a target size" % lm["id"])
	t.check(built >= 10, "settlements, ruins, mines, arenas and sites are covered (%d)" % built)
	var v := LandmarkView.new()
	v.setup(1234, wd)
	var amber: Dictionary = wd.find(wd.landmarks(), "lm_amber_market")
	var ap := amber["pos"] as Array
	v.refresh(Vector3(float(ap[0]) + 50.0, 0.0, float(ap[1])))
	t.check("lm_amber_market" in v.live_ids(), "a settlement 50 m away is built")
	v.refresh(Vector3(float(ap[0]) + 380.0, 0.0, float(ap[1])))
	t.check("lm_amber_market" in v.live_ids(), "it stays between the load and unload distance")
	v.refresh(Vector3(float(ap[0]) + 600.0, 0.0, float(ap[1])))
	t.check(not ("lm_amber_market" in v.live_ids()), "it is freed when far away")
	v.free()
	_check_themes_and_colliders(t, wd)
	_check_shops(t, wd)

func _check_themes_and_colliders(t, wd: WorldDef) -> void:
	var seen := {}
	for lm in wd.landmarks():
		if str(lm["kind"]) == "settlement": seen[LandmarkView.theme_of(lm)] = true
	t.check(seen.size() >= 3, "settlements come in several regional themes (%s)" % [seen.keys()])
	var frost: Dictionary = wd.find(wd.landmarks(), "lm_frost_marsh_camp")
	var meadow: Dictionary = wd.find(wd.landmarks(), "lm_amber_market")
	t.check(LandmarkView.plan(frost) != LandmarkView.plan(meadow), "frost and meadow settlements are laid out differently")
	var v := LandmarkView.new()
	v.setup(1234, wd)
	var p := meadow["pos"] as Array
	v.refresh(Vector3(float(p[0]), 0.0, float(p[1])))
	t.check(v.is_blocked(float(p[0]), float(p[1])), "the market hall in the middle of a settlement blocks walking")
	t.check(not v.is_blocked(float(p[0]) + 600.0, float(p[1])), "open ground far away is free")
	var mp := SettlementSystem.merchant_pos(meadow)
	t.check(not v.is_blocked(mp.x, mp.y), "the merchant stall spot is not inside a building")
	var wall := LandmarkView.footprint({"file": "stone_wall", "x": 0.0, "z": 0.0, "yaw": 0.0}, Vector3(6, 2, 1), 0.0, 0.0)
	t.check(wall.size() >= 3 and (wall[0] as Vector3).z < 1.2, "a wall becomes a chain of small circles")
	t.check(LandmarkView.footprint({"file": "logs", "x": 0.0, "z": 0.0, "yaw": 0.0}, Vector3(4, 1, 1), 0.0, 0.0).is_empty(), "logs stay walkable")
	v.free()

func _check_shops(t, wd: WorldDef) -> void:
	var data := GameData.new()
	data.load_all()
	var sim := Simulation.new(data)
	var npcs: Dictionary = sim.world.flags.get("npcs", {})
	var want := 0
	for lm in wd.landmarks():
		if SettlementSystem.MERCHANT_OFFSET.has(str(lm["kind"])):
			want += 1
			t.check(npcs.has("shop_" + str(lm["id"])), "%s has a merchant" % lm["id"])
			var shop_id := str((npcs.get("shop_" + str(lm["id"]), {}) as Dictionary).get("shop_id", ""))
			t.check(not data.get_def("shops", shop_id).is_empty(), "%s: shop %s exists in data" % [lm["id"], shop_id])
	t.check(want >= 8, "settlements and mines are covered (%d)" % want)
	t.eq(SettlementSystem.shop_for({"kind": "mine"}, "meadow"), "miner_vendor", "mines get the miner's supplier")
	t.eq(SettlementSystem.shop_for({"kind": "settlement"}, "frost_highlands"), "frost_trader", "frost settlements trade furs and potions")

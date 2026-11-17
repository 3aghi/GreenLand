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

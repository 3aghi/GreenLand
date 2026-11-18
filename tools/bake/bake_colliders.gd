extends SceneTree
## Bakes the walk-blocking circles of every landmark into data/landmark_colliders.json so the
## server (which has no scenes) can enforce them. Run:
##   godot --headless --path . -s tools/bake/bake_colliders.gd
func _init() -> void:
	var wd := WorldDef.shared()
	var v := LandmarkView.new()
	root.add_child(v)
	v.setup(wd.world_seed if "world_seed" in wd else 1234, wd)
	var out := {}
	for lm in wd.landmarks():
		if not LandmarkView.supported(str(lm["kind"])): continue
		var n := v._build(lm)
		var circles := []
		for c in v._solid.get(str(lm["id"]), []):
			var vc := c as Vector3
			circles.append([snappedf(vc.x, 0.01), snappedf(vc.y, 0.01), snappedf(vc.z, 0.01)])
		out[str(lm["id"])] = circles
		n.queue_free()
	var f := FileAccess.open("res://data/landmark_colliders.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	print("baked %d landmarks" % out.size())
	quit()

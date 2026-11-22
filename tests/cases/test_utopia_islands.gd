extends RefCounted
## Utopia-inspired islands (sky / volcano / ghost-ship reef) live inside the canonical world and are fully wired.

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "data loads")
	var w := WorldDef.load_default()
	t.check(w.validate(data).is_empty(), "world with 15 islands validates: %s" % str(w.validate(data)))
	for id in ["lumera_sky", "tarnus_caldera", "colora_reach", "dragon_tree_isle", "valhalla_heights"]:
		var isl := w.find(w.islands(), id)
		t.check(not isl.is_empty(), "%s exists" % id)
		var c: Array = isl["center"]
		t.eq(w.island_at(float(c[0]), float(c[1])), id, "%s centre is on its own island" % id)
		t.check(not TerrainSampler.is_water(12345, float(c[0]), float(c[1])), "%s centre is dry land" % id)
		t.check(not data.get_def("quests", "story_" + id).is_empty(), "%s has a story quest" % id)
	for cid in ["lava_hound", "giant_scorpion"]:
		var d := data.get_def("creatures", cid)
		t.check(bool(d.get("tameable", false)), "%s can be tamed" % cid)
		t.check(CreatureModels.has_model(cid), "%s has a model" % cid)
	t.check((data.get_def("biomes", "ember_depths")["creatures"] as Dictionary).has("lava_hound"), "lava hounds roam the caldera biome")

extends RefCounted
## House tiers: stone and royal variants of floor/wall/door/roof/stairs exist as buildings, items and recipes,
## are priced above wood, gated by level, and render with a model.

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "house tiers: data loads")
	for piece in ["floor", "wall", "door", "roof", "stairs"]:
		var prev_level := int(data.get_def("recipes", piece + "_wood").get("min_level", 1))
		for tier in ["stone", "royal"]:
			var id := "%s_%s" % [piece, tier]
			t.check(data.has_def("buildings", id) and data.has_def("items", id) and data.has_def("recipes", id), "%s: building, item and recipe exist" % id)
			t.eq(str(data.get_def("items", id).get("place_building", "")), id, "%s item places itself" % id)
			var lvl := int(data.get_def("recipes", id).get("min_level", 1))
			t.check(lvl > prev_level, "%s needs a higher level than the previous tier" % id)
			prev_level = lvl
			var model := PlaceholderFactory._make_structure(id)
			t.check(model != null and model.get_child_count() > 0, "%s renders a model" % id)
			if model != null: model.free()
	t.check(SolidObstacles.STRUCTURE_RADIUS.has("wall_royal") and SolidObstacles.STRUCTURE_RADIUS.has("wall_stone"), "tiered walls block walking")

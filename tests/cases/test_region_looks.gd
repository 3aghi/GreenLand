extends RefCounted
## Region visual themes: every region has a look with a colour, new biomes carry valid tables, look is seed independent.

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "game data loads")
	var w := WorldDef.load_default()
	for r in w.regions():
		var look := str(r.get("look", ""))
		t.check(look != "" and TerrainMeshBuilder.LOOK_COLORS.has(look), "region %s has a coloured look (%s)" % [r["id"], look])
		t.check(not data.get_def("biomes", str(r["biome"])).is_empty(), "region %s biome %s exists" % [r["id"], r["biome"]])
		var c := Vector2(float(r["center"][0]), float(r["center"][1]))
		if TerrainSampler.coast_distance_at(1, c.x, c.y) > 80.0 and not (str(r["id"]) in ["aur_lakeland", "aur_starter_meadow"]):
			t.check(TerrainSampler.look_at(1, c.x, c.y) == TerrainSampler.look_at(777, c.x, c.y), "look at %s is seed independent" % r["id"])
	for b in ["desert", "oasis", "wetland", "snow_forest", "tundra", "volcanic", "crystal_wild"]:
		var def := data.get_def("biomes", b)
		for n in def.get("nodes", {}): t.check(not data.get_def("resource_nodes", str(n)).is_empty(), "%s node %s exists" % [b, n])
		for cr in def.get("creatures", {}): t.check(not data.get_def("creatures", str(cr)).is_empty(), "%s creature %s exists" % [b, cr])

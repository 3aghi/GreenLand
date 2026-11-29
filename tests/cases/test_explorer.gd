# STATUS: DONE
# DEPENDS: sim/modules/codex_system.gd, sim/world_generator.gd, data/modules/gl_explorer.json
# SPEC: Explorer's journal: regions and landforms are codex categories, discovered by standing in them; landform cells are
#   remembered for the world map; region-exclusive resources only spawn in their region; the wanderer's elixir needs three regions.
extends RefCounted

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "data loads")
	var cat := CodexSystem.catalog(data)
	t.check((cat["regions"] as Array).size() >= 40, "regions are in the codex (%d)" % (cat["regions"] as Array).size())
	t.eq((cat["landforms"] as Array).size(), CodexSystem.LANDFORM_KINDS.size(), "landform kinds are in the codex")
	var sim := Simulation.new(data)
	sim.add_player("e", "Explorer")
	sim.step()
	var me: Dictionary = sim.world.players["e"]
	var sys: CodexSystem = null
	for s in sim._systems: if s is CodexSystem: sys = s
	if sys == null:
		t.check(false, "codex system registered")
		return
	me["pos"] = Vector3(0, 4, 0)
	sys.scan(sim, "e", me)
	t.check((me["codex"]["seen"] as Dictionary).has("regions:aur_starter_meadow"), "standing in a region discovers it")
	# a peak: walk to a peak centre away from landmarks
	var ws := sim.world.world_seed
	var done := {}
	for iz in range(-12, 13):
		for ix in range(-12, 13):
			var f := TerrainSampler.landform_cell(ws, ix, iz)
			if f.is_empty(): continue
			var c: Vector2 = f["center"]
			if TerrainSampler.landform_tint(ws, c.x, c.y).y < 0.9: continue
			if TerrainSampler.island_index_at(ws, c.x, c.y) < 0 or TerrainSampler.is_water(ws, c.x, c.y): continue
			var kinds := {TerrainSampler.LF_PEAK: "peak", TerrainSampler.LF_MESA: "mesa", TerrainSampler.LF_VALLEY: "valley", TerrainSampler.LF_CRATER: "crater", TerrainSampler.LF_TERRACE: "terrace"}
			var k: String = kinds[int(f["kind"])]
			if done.has(k): continue
			done[k] = true
			me["pos"] = Vector3(c.x, TerrainSampler.height_at(ws, c.x, c.y), c.y)
			sys.scan(sim, "e", me)
			t.check((me["codex"]["seen"] as Dictionary).has("landforms:" + k), "standing in a %s discovers it" % k)
			t.check((me.get("explored", {}) as Dictionary).has("cell:%d:%d" % [ix, iz]), "%s cell is remembered for the map" % k)
	t.check(done.size() >= 4, "several landform kinds were visited (%d)" % done.size())
	# region-exclusive resource: Dune Sea spawns sand roses somewhere in a few chunks, the starter meadow never does
	var found := 0
	for cz in range(-3, 4):
		for cx in range(-3, 4):
			WorldGenerator.generate_chunk(sim, Vector2i(cx, cz), 32.0)
	for id in sim.world.nodes:
		if str(sim.world.nodes[id].get("type", "")) == "sand_rose_patch": found += 1
	t.eq(found, 0, "no sand roses in the starter meadow")
	var sample := 0
	var dune := Vector2(-1.0, -1.0)
	for r in WorldDef.shared().regions():
		if str(r["id"]) == "pyr_dune_sea": dune = Vector2(float(r["center"][0]), float(r["center"][1]))
	if dune.x > -1.0:
		var sim2 := Simulation.new(data)
		sim2.add_player("e", "E")
		for cz in range(-5, 6):
			for cx in range(-5, 6):
				var wx := dune.x + float(cx) * 32.0
				var wz := dune.y + float(cz) * 32.0
				WorldGenerator.generate_chunk(sim2, Vector2i(floori(wx / 32.0), floori(wz / 32.0)), 32.0)
		for id in sim2.world.nodes:
			if str(sim2.world.nodes[id].get("type", "")) == "sand_rose_patch": sample += 1
		t.check(sample > 0, "sand roses grow in the Dune Sea (%d)" % sample)
	# the elixir needs resources from three different regions
	var rec: Dictionary = data.get_def("recipes", "wanderers_elixir")
	t.check(not rec.is_empty() and (rec["inputs"] as Dictionary).size() == 4, "wanderer's elixir recipe exists")
	run_wayside(t)
	run_quest_total(t)
	# ranks and explorer quests
	t.eq(CodexSystem.explorer_rank(0), 0, "no discoveries: rank 0")
	t.eq(CodexSystem.explorer_rank(15), 2, "15 discoveries: rank 2")
	t.eq(CodexSystem.explorer_rank(200), 5, "many discoveries: top rank")
	for qid in ["explore_first_heights", "explore_waters_and_caves", "explore_summit_seeker", "explore_aurelia_wide", "explore_frozen_north", "explore_burning_south", "explore_cave_conqueror", "explore_wanderers_brew"]:
		t.check(not data.get_def("quests", qid).is_empty(), "quest %s exists" % qid)

func run_wayside(t: TestCtx) -> void:
	var data := GameData.new()
	data.load_all()
	var sim := Simulation.new(data)
	sim.add_player("e", "E")
	var types := {}
	for cz in range(60, 100):
		for cx in range(60, 100): WorldGenerator.generate_chunk(sim, Vector2i(cx, cz), 32.0)
	for id in sim.world.nodes:
		var ty := str(sim.world.nodes[id].get("type", ""))
		if ty in WorldGenerator.WAYSIDE: types[ty] = (types.get(ty, 0) as int) + 1
	t.check(types.size() == 3, "all three wayside discoveries appear (%s)" % str(types))
	for nid in ["ruined_cache", "abandoned_pack", "rune_stone"]:
		t.check(NodeModels.make(nid) != null, "%s has a model" % nid)

func run_quest_total(t: TestCtx) -> void:
	var data := GameData.new()
	data.load_all()
	var d: Dictionary = data.get_def("quests", "explore_first_heights")
	t.eq(QuestUI.required_total(d), 3, "three-objective quest shows a 3-step bar")
	t.eq(QuestUI.required_total(data.get_def("quests", "first_wood")), 5, "single objective keeps its count")

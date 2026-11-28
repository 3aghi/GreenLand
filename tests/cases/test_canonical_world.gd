extends RefCounted
## One canonical world: valid, walk-time target, realm equivalence, ecology separation, validator catches bad data.

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "game data loads")
	var w := WorldDef.load_default()
	t.eq(w.world_id(), "greenland_world", "world id")
	var errs := w.validate(data)
	t.check(errs.is_empty(), "canonical world validates: %s" % str(errs.slice(0, 5)))

	# Scale target: 8-9 h on foot along the primary-island spines at the design walk speed.
	var hours := w.walk_hours()
	t.check(hours >= 8.0 and hours <= 9.0, "on-foot crossing %.2f h within 8-9 h" % hours)
	t.check(w.spine_length_m() > 80000.0, "spine length > 80 km")
	t.check(w.max_extent_m() > 20000.0, "world extent flags float-precision work (origin shifting)")

	# Realm equivalence: ten realms share one topology hash; per-realm state is separate.
	t.eq(w.realm_ids().size(), 10, "ten realm ids")
	var hashes := {}
	for rid in w.realm_ids():
		var realm_world := WorldDef.load_default()   # a realm loads the same file; nothing realm-specific enters geography
		hashes[realm_world.topology_hash()] = true
	t.eq(hashes.size(), 1, "all realms share one topology hash")
	var other := WorldDef.load_default()
	other.data["landmarks"][0]["pos"] = [1.0, 1.0]
	t.check(other.topology_hash() != w.topology_hash(), "moving a landmark changes the topology hash")

	# Lookups.
	t.eq(w.island_at(0.0, 0.0), "aurelia", "origin is on Aurelia")
	t.eq(w.region_at(0.0, 0.0), "aur_starter_meadow", "origin is the starter meadow")
	t.eq(w.island_at(21000.0, -1000.0), "", "open sea between islands")
	t.eq(w.island_at(42000.0, -8000.0), "borealis", "Borealis centre")
	t.check(w.island_at(-26000.0, 6000.0) == "pearl_atoll", "Pearl Atoll is a separate small island")

	# Dragon chain: feed plants near but separated from the nest, ore/guard/prey present.
	var nest := w.find(w.habitats(), "hab_ember_drake_nest")
	var feed := w.find(w.habitats(), "hab_drake_feed_a")
	t.check(not nest.is_empty() and not feed.is_empty(), "drake nest and feed patch exist")
	var d := Vector2(nest["pos"][0], nest["pos"][1]).distance_to(Vector2(feed["pos"][0], feed["pos"][1]))
	t.check(d - float(feed["radius"]) - float(nest["radius"]) >= float(nest["safe_gap_m"]), "feed patch keeps safe gap from nest (%.0f m)" % d)
	t.eq(str(feed["node"]), "dragon_grass_patch", "feed patch is dragon grass")

	# Validator must fail on broken data.
	var bad := WorldDef.load_default()
	bad.data["habitats"][1]["pos"] = bad.data["habitats"][0]["pos"]   # feed on top of the nest
	t.check(not bad.validate(data).is_empty(), "feed placed on nest is rejected")
	var sea := WorldDef.load_default()
	sea.data["landmarks"][1]["pos"] = [21000.0, -1000.0]   # in the sea
	t.check(not sea.validate(data).is_empty(), "landmark in open sea is rejected")
	var fast := WorldDef.load_default()
	fast.data["design"]["walk_speed_mps"] = 7.0
	t.check(not fast.validate(data).is_empty(), "walk time outside 8-9 h is rejected")

	# Terrain follows the canonical world (no more 280 m island).
	var seed_value := 12345
	t.check(TerrainSampler.height_at(seed_value, 0.0, 0.0) > 3.0, "starter centre stays dry land")
	t.eq(TerrainSampler.island_at(seed_value, 3000.0, 500.0), "aurelia", "land continues far past the old 280 m coast")
	t.check(not TerrainSampler.is_water(seed_value, 1500.0, 0.0), "no coast at 1.5 km")
	t.eq(TerrainSampler.island_at(seed_value, 21000.0, -1000.0), "", "open sea outside islands")
	t.check(TerrainSampler.is_water(seed_value, 21000.0, -1000.0), "open sea is water")
	t.eq(TerrainSampler.island_at(seed_value, 42000.0, -8000.0), "borealis", "terrain knows Borealis")
	t.check(not TerrainSampler.is_water(seed_value, 42000.0, -8000.0), "Borealis centre is land")
	t.eq(TerrainSampler.region_at(seed_value, 0.0, 0.0), "aur_starter_meadow", "terrain region at origin")
	# A walk from the origin to the Aurelia west coast ends in water after crossing many regions.
	var x := 0.0
	var regions := {}
	while x > -19500.0:
		if TerrainSampler.island_index_at(seed_value, x, 0.0) < 0: break          # the sea; inland ponds and rivers are not the coast
		regions[TerrainSampler.region_at(seed_value, x, 0.0)] = true
		x -= 100.0
	t.check(x < -12000.0 and x > -19500.0, "Aurelia west coast is 12-19 km from the origin (x=%.0f)" % x)
	t.check(regions.size() >= 4, "walk crosses several regions (%d)" % regions.size())
	# Starter-basin features unchanged.
	t.check(TerrainSampler.height_at(seed_value, 130.0, -130.0) > 15.0, "starter mountain still there")
	t.eq(TerrainSampler.biome_at(seed_value, 170.0, 150.0), "ember_isle", "starter volcano biome unchanged")
	t.check(TerrainSampler.is_water(seed_value, 40.0, -85.0), "starter lake unchanged")

	# Geography must not depend on the per-save world seed: identical silhouettes, every authored site on dry land.
	var seeds := [1, 7, 12345, 99999, 424242, 2026]
	for sd in seeds:
		for l in w.landmarks():
			var lx := float(l["pos"][0]); var lz := float(l["pos"][1])
			if str(l["kind"]) == "lake": continue
			t.check(not TerrainSampler.is_water(sd, lx, lz), "seed %d: landmark %s is on dry land" % [sd, l["id"]])
		for h in w.habitats():
			t.check(not TerrainSampler.is_water(sd, float(h["pos"][0]), float(h["pos"][1])), "seed %d: habitat %s is on dry land" % [sd, h["id"]])
		for pl in w.build_plots():
			t.check(not TerrainSampler.is_water(sd, float(pl["pos"][0]), float(pl["pos"][1])), "seed %d: plot %s is on dry land" % [sd, pl["id"]])
	for probe in [Vector2(-15000, 2500), Vector2(14000, 0), Vector2(30000, -3000), Vector2(21000, 14000)]:
		t.eq(TerrainSampler.island_at(1, probe.x, probe.y), TerrainSampler.island_at(424242, probe.x, probe.y), "island silhouette is seed independent at %s" % str(probe))
	for r in w.regions():
		if str(r["id"]) == "aur_lakeland": continue   # the great lake is the centre of its region
		t.check(not TerrainSampler.is_water(1, float(r["center"][0]), float(r["center"][1])), "region %s centre is dry land" % r["id"])

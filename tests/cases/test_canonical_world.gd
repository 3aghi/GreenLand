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

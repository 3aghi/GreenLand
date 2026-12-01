extends RefCounted
## World consistency: flora must fit the ground (no daisies on ice, no green pines in the snow), nothing floats or stands in water.

func _census(sim: Simulation, centre: Vector2, half: float) -> Dictionary:
	var ws := sim.world.world_seed
	var cc := Vector2i(int(floor(centre.x / 32.0)), int(floor(centre.y / 32.0)))
	for dz in range(-3, 4):
		for dx in range(-3, 4): WorldGenerator.generate_chunk(sim, cc + Vector2i(dx, dz), 32.0)
	var out := {"types": {}, "floating": 0, "wet": 0}
	for id in sim.world.nodes:
		var n: Dictionary = sim.world.nodes[id]
		var p: Vector3 = n["pos"]
		if absf(p.x - centre.x) > half or absf(p.z - centre.y) > half: continue
		var ty := str(n["type"])
		out["types"][ty] = int(out["types"].get(ty, 0)) + 1
		if absf(p.y - TerrainSampler.height_at(ws, p.x, p.z)) > 0.05: out["floating"] += 1
		if TerrainSampler.is_water(ws, p.x, p.z) and not bool(sim.data.get_def("resource_nodes", ty).get("water_plant", false)): out["wet"] += 1
	return out

func run(t: TestCtx) -> void:
	run_clips(t)
	run_regions(t)
	run_creature_level(t)
	var data := GameData.new()
	data.load_all()
	var sim := Simulation.new(data)
	sim.add_player("e", "E")
	var snow := _census(sim, Vector2(36500, -6996), 120.0)      # bor_pale_forest
	t.check(int(snow["types"].get("snow_pine_tree", 0)) > 20, "snow forest grows snow pines")
	t.eq(int(snow["types"].get("pine_tree", 0)), 0, "no green pines in the snow forest")
	t.eq(int(snow["types"].get("daisy_patch", 0)) + int(snow["types"].get("apple_tree", 0)), 0, "no daisies or apple trees in the snow")
	var ash := _census(sim, Vector2(28500, 28500), 120.0)        # pyr_ne_ashlands
	t.eq(int(ash["types"].get("pine_tree", 0)) + int(ash["types"].get("daisy_patch", 0)), 0, "ashlands have no pines or daisies")
	var farm := _census(sim, Vector2(3500, 669), 120.0)          # aur_amber_fields
	t.eq(int(farm["types"].get("pine_tree", 0)), 0, "farmland has no pines")
	for c in [snow, ash, farm]:
		t.eq(int(c["floating"]), 0, "no floating or buried nodes")
		t.eq(int(c["wet"]), 0, "no dry-land nodes standing in water")
	for id in ["snow_pine_tree", "charred_tree", "snow_boulder"]:
		t.check(NodeModels.make(id) != null, "%s has a model" % id)

func run_regions(t: TestCtx) -> void:
	var ws := TerrainSampler.CANON_SEED
	var rid := TerrainSampler.region_at(ws, 3500.0, 669.0)
	t.eq(rid, "aur_amber_fields", "region lookup")
	var lv := TerrainSampler.region_level_range(rid)
	t.check(lv.x == 4 and lv.y == 10, "amber fields are levels 4-10 (%s)" % str(lv))
	t.eq(HudUI.region_danger(4, 6, 14), "fair", "fair")
	t.eq(HudUI.region_danger(1, 40, 48), "danger", "far above the player is dangerous")
	t.eq(HudUI.region_danger(30, 3, 9), "easy", "far below the player is easy")
	t.eq(TerrainSampler.region_level_range("nope"), Vector2i(1, 60), "unknown region has the full range")

func _player_with(names: Array) -> AnimationPlayer:
	var ap := AnimationPlayer.new()
	var lib := AnimationLibrary.new()
	for n in names: lib.add_animation(str(n), Animation.new())
	ap.add_animation_library("", lib)
	return ap

func run_clips(t: TestCtx) -> void:
	# winged/golem rigs only ship Flying_Idle + Fast_Flying: moving must not look like standing still
	var fly := _player_with(["Death", "Fast_Flying", "Flying_Idle", "Headbutt", "HitReact", "Punch"])
	t.eq(ModelOverride.pick_clip(fly, "idle"), "Flying_Idle", "flyer idles with its hover loop")
	t.eq(ModelOverride.pick_clip(fly, "walk"), "Fast_Flying", "flyer moves with its fast flap")
	t.eq(ModelOverride.pick_clip(fly, "run"), "Fast_Flying", "flyer runs with its fast flap")
	var hen := _player_with(["Attack", "Death", "Idle", "Idle_Peck", "Run"])
	t.eq(ModelOverride.pick_clip(hen, "walk"), "Run", "a hen without a walk clip uses its run clip")
	t.eq(ModelOverride.pick_clip(hen, "idle"), "Idle", "exact idle wins over Idle_Peck")
	var wolf := _player_with(["Walk", "Gallop", "Idle", "Idle_2", "Attack"])
	t.eq(ModelOverride.pick_clip(wolf, "walk"), "Walk", "walkers keep Walk")
	t.eq(ModelOverride.pick_clip(wolf, "run"), "Gallop", "walkers gallop")
	fly.free(); hen.free(); wolf.free()

func run_creature_level(t: TestCtx) -> void:
	var data := GameData.new()
	data.load_all()
	t.eq(Rules.creature_level(data.get_def("creatures", "rabbit")), 1, "rabbit is level 1")
	var wolf := Rules.creature_level(data.get_def("creatures", "wolf"))
	var chimera := Rules.creature_level(data.get_def("creatures", "chimera"))
	t.check(wolf > 1 and chimera > wolf and chimera <= 60, "levels grow with danger (wolf %d, chimera %d)" % [wolf, chimera])
	t.check(CreatureView.level_color(30, 5) != CreatureView.level_color(2, 20), "colour tells easy from deadly")

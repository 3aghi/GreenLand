# STATUS: DONE
# DEPENDS: sim/terrain_sampler.gd
# SPEC: Designed landforms: deterministic, varied (several kinds appear), never drown land, stay clear of landmarks/start, cheap.
extends RefCounted

func run(t: TestCtx) -> void:
	run_cave_names(t)
	var seed := TerrainSampler.CANON_SEED
	# deterministic
	t.check(is_equal_approx(TerrainSampler.landform_at(seed, 5000.0, 3000.0), TerrainSampler.landform_at(seed, 5000.0, 3000.0)), "landform is deterministic")
	# variety: scan cells for kinds
	var kinds := {}
	for iz in range(-30, 30):
		for ix in range(-30, 30):
			var f := TerrainSampler.landform_cell(seed, ix, iz)
			if not f.is_empty(): kinds[int(f["kind"])] = true
	t.check(kinds.size() == 5, "all five landform kinds occur (%d)" % kinds.size())
	# starter basin untouched: the far-mask keeps the delta out of the first 300 m
	var a0 := TerrainSampler.height_at(seed, 0.0, 0.0)
	t.check(absf(a0 - 3.9) < 1.0, "spawn height unchanged (%.2f)" % a0)
	# relief: on Aurelia far from the start there are real peaks and no new water inside landmarks
	var hi := -100.0
	var lo := 100.0
	var samples := 0
	for iz in range(-20, 20):
		for ix in range(-20, 20):
			var x := 2000.0 + float(ix) * 40.0
			var z := 2000.0 + float(iz) * 40.0
			if TerrainSampler.is_water(seed, x, z): continue
			var h := TerrainSampler.height_at(seed, x, z)
			hi = maxf(hi, h)
			lo = minf(lo, h)
			samples += 1
	t.check(samples > 200 and hi - lo > 12.0, "inland terrain has real relief (%.1f..%.1f over %d samples)" % [lo, hi, samples])
	# landmarks stay reachable on land
	var w := WorldDef.load_default()
	var bad := 0
	for l in w.landmarks():
		if str(l.get("kind", "")) == "lake": continue
		var pos: Array = l["pos"]
		if absf(TerrainSampler.landform_at(seed, float(pos[0]), float(pos[1]))) > 2.0: bad += 1
	t.check(bad == 0, "no landform buries a landmark (%d)" % bad)
	# speed: 20k samples
	var t0 := Time.get_ticks_usec()
	var acc := 0.0
	for i in 20000: acc += TerrainSampler.landform_at(seed, float(i) * 7.3, float(i) * 3.1)
	var ms := float(Time.get_ticks_usec() - t0) / 1000.0
	t.check(ms < 800.0, "landform_at is cheap (%.0f ms per 20k)" % ms)
	# every landform carries a resource site, spawned once with its chunk
	var data := GameData.new()
	data.load_all()
	var sim := Simulation.new(data)
	sim.add_player("me", "Me")
	sim.step()
	var found := {}
	for iz in range(-6, 7):
		for ix in range(-6, 7):
			var f := TerrainSampler.landform_cell(sim.world.world_seed, ix + 4, iz + 4)
			if f.is_empty(): continue
			var c: Vector2 = f["center"]
			if TerrainSampler.island_index_at(sim.world.world_seed, c.x, c.y) < 0 or TerrainSampler.is_water(sim.world.world_seed, c.x, c.y): continue
			var chunk := Vector2i(floori(c.x / 32.0), floori(c.y / 32.0))
			var before := sim.world.nodes.size()
			WorldGenerator.generate_chunk(sim, chunk, 32.0)
			if not found.has(int(f["kind"])) and sim.world.nodes.size() > before: found[int(f["kind"])] = true
			var again := sim.world.nodes.size()
			WorldGenerator.generate_chunk(sim, chunk, 32.0)
			t.check(sim.world.nodes.size() == again, "chunk generation is idempotent")
	t.check(found.size() >= 3, "landform sites spawn resources for several kinds (%d)" % found.size())
	run_caves(t)
	run_rivers(t)
	run_variety(t)

# Cave mouths: generated from landform cells, registered once, enterable, clearable, on dry land.
func run_caves(t: TestCtx) -> void:
	var data := GameData.new()
	data.load_all()
	var sim := Simulation.new(data)
	var ws := sim.world.world_seed
	var did := ""
	var cell := Vector2i.ZERO
	for iz in range(-8, 9):
		for ix in range(-8, 9):
			var f := TerrainSampler.landform_cell(ws, ix, iz)
			if f.is_empty() or not int(f["kind"]) in [TerrainSampler.LF_PEAK, TerrainSampler.LF_MESA, TerrainSampler.LF_CRATER]: continue
			if TerrainSampler.island_index_at(ws, (f["center"] as Vector2).x, (f["center"] as Vector2).y) < 0: continue
			did = DungeonSystem.register_cave(sim, ix, iz)
			if did != "":
				cell = Vector2i(ix, iz)
				break
		if did != "": break
	t.check(did != "", "a cave registers on a landform cell")
	if did == "": return
	var n := sim.world.structures.size()
	t.eq(DungeonSystem.register_cave(sim, cell.x, cell.y), did, "registering twice returns the same cave")
	t.eq(sim.world.structures.size(), n, "no duplicate structures")
	var rooms := DungeonSystem.rooms_of(did)
	t.eq(rooms.size(), 2, "cave has two chambers")
	sim.add_player("r", "Raider")
	var me: Dictionary = sim.world.players["r"]
	me["hp"] = 9999.0
	var ent: Vector3 = sim.world.flags["dungeons"][did]["entrance"]
	me["pos"] = ent
	t.check(bool(sim.submit("r", {"type": Ids.CMD_DUNGEON_ENTER}).get("ok", false)), "enter the cave")
	for i in rooms.size():
		for k in 12:
			var c: Dictionary = sim.world.creatures.get(DungeonSystem.creature_id(did, i, k), {})
			if not c.is_empty(): c["alive"] = false; c["hp"] = 0.0
		t.check(bool(sim.submit("r", {"type": Ids.CMD_DUNGEON_ADVANCE}).get("ok", false)), "advance past chamber %d" % i)
	t.check(sim.world.creatures.has("boss_" + did), "boss hall has its boss")

# Rivers: valleys hold a winding stream that is real water, never near the start or a landmark.
func run_rivers(t: TestCtx) -> void:
	var seed := TerrainSampler.CANON_SEED
	var wet := 0
	var valleys := 0
	for iz in range(-25, 25):
		for ix in range(-25, 25):
			var f := TerrainSampler.landform_cell(seed, ix, iz)
			if f.is_empty() or int(f["kind"]) != TerrainSampler.LF_VALLEY: continue
			var c: Vector2 = f["center"]
			if TerrainSampler.island_index_at(seed, c.x, c.y) < 0 or c.length() < 600.0: continue
			valleys += 1
			var found := false
			for k in 60:
				var p := c + Vector2(-100.0 + float(k) * 3.4, 0.0)
				for q in [-20.0, 0.0, 20.0]:
					if TerrainSampler.river_at(seed, p.x, p.y + q) > 0.8 and TerrainSampler.is_water(seed, p.x, p.y + q): found = true
			if found: wet += 1
	t.check(valleys > 5 and wet >= valleys / 2, "most valleys hold a river (%d of %d)" % [wet, valleys])
	var dry := true
	for i in 300:
		var a := float(i) * 0.31
		if TerrainSampler.height_at(seed, cos(a) * 200.0, sin(a) * 200.0) < 0.5: dry = false
	t.check(dry, "starter basin has no river")
	var w := WorldDef.load_default()
	var bad := 0
	for l in w.landmarks():
		if str(l.get("kind", "")) == "lake": continue
		if TerrainSampler.river_at(seed, float(l["pos"][0]), float(l["pos"][1])) > 0.0: bad += 1
	t.check(bad == 0, "no river runs over a landmark (%d)" % bad)

func run_variety(t: TestCtx) -> void:
	var seed := TerrainSampler.CANON_SEED
	# a 3 km walk across the heartland shows hills, ponds and rises: count distinct height bands and water patches
	var bands := {}
	var wet := 0
	var n := 0
	for i in 600:
		var x := 1500.0 + float(i) * 5.0
		var h := TerrainSampler.height_at(seed, x, 1800.0)
		n += 1
		bands[int(floor(h / 4.0))] = true
		if h <= 0.0: wet += 1
	t.check(bands.size() >= 4, "a 3 km walk crosses at least four height bands (%d)" % bands.size())
	var tints := {}
	for iz in range(-10, 10):
		for ix in range(-10, 10):
			var f := TerrainSampler.landform_cell(seed, ix, iz)
			if f.is_empty(): continue
			var c: Vector2 = f["center"]
			var lt := TerrainSampler.landform_tint(seed, c.x, c.y)
			if lt.y > 0.0: tints[int(lt.x)] = true
	t.check(tints.size() >= 4, "landform soil tints cover several kinds (%d)" % tints.size())
	var dry := true
	for i in 200:
		var a := float(i) * 0.5
		if TerrainSampler.height_at(seed, cos(a) * 150.0, sin(a) * 150.0) <= 0.0: dry = false
	t.check(dry, "starter surroundings stay dry")

func run_cave_names(t: TestCtx) -> void:
	DungeonSystem._cave_seed = TerrainSampler.CANON_SEED
	var seen := {}
	for ix in range(-6, 6):
		var parts := DungeonSystem.cave_name_parts("cave_%d_%d" % [ix, 3])
		t.check(parts.size() == 2 and int(parts[0]) < 8 and int(parts[1]) < 8, "cave name parts valid")
		seen[str(parts)] = true
	t.check(seen.size() >= 5, "cave names vary (%d distinct of 12)" % seen.size())
	t.check(DungeonSystem.cave_name_parts("hollow_crypt").is_empty(), "fixed dungeons keep their own names")
	t.eq(WorldView.visual_type_of({"type": "dungeon_entrance", "dungeon_id": "cave_1_2"}), "cave_mouth", "cave entrance gets the rock mouth")
	t.eq(WorldView.visual_type_of({"type": "dungeon_entrance", "dungeon_id": "hollow_crypt"}), "dungeon_entrance", "ruin entrance keeps its arch")
	t.check(DungeonBannerUI.cave_title("cave_1_2") != "", "banner has a title for caves")
	var mouth := AssetCatalog.make_visual("structure", "cave_mouth")
	t.check(mouth != null and mouth.get_child_count() >= 5, "cave mouth model builds")
	if mouth != null: mouth.free()

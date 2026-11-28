# STATUS: DONE
# DEPENDS: sim/terrain_sampler.gd
# SPEC: Designed landforms: deterministic, varied (several kinds appear), never drown land, stay clear of landmarks/start, cheap.
extends RefCounted

func run(t: TestCtx) -> void:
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

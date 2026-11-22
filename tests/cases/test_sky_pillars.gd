extends RefCounted
## Lumera Sky Isle: landing atoll at sea level, tall flat-topped pillars, sea between, glowstone landmark on top.

func run(t: TestCtx) -> void:
	var seed_value := 12345
	var w := WorldDef.load_default()
	var isl := w.find(w.islands(), "lumera_sky")
	var c := Vector2(float(isl["center"][0]), float(isl["center"][1]))
	t.check(not TerrainSampler.is_water(seed_value, c.x, c.y), "the landing atoll at the centre is dry")
	t.check(TerrainSampler.height_at(seed_value, c.x, c.y) < 6.0, "the atoll is at sea level")
	var top: Vector4 = TerrainSampler.SKY_PILLARS[0]
	var h_top := TerrainSampler.height_at(seed_value, c.x + top.x, c.y + top.y)
	t.check(h_top > 60.0, "first pillar top is high up (%.0f m)" % h_top)
	t.check(TerrainSampler.is_water(seed_value, c.x + 500.0, c.y + 300.0), "open sea between atoll and pillar")
	var gl := w.find(w.landmarks(), "lm_lumera_glowstones")
	t.check(TerrainSampler.height_at(seed_value, float(gl["pos"][0]), float(gl["pos"][1])) > 60.0, "glowstone landmark stands on a pillar top")

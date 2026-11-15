extends RefCounted
## Quality profiles must scale expensive presentation work monotonically and keep simulation untouched.

func run(t: TestCtx) -> void:
	var low := GraphicsQuality.profile_for("low")
	var medium := GraphicsQuality.profile_for("medium")
	var high := GraphicsQuality.profile_for("high")

	t.check(int(low["view_radius"]) < int(medium["view_radius"]), "low profile streams fewer terrain chunks than medium")
	t.check(int(medium["view_radius"]) < int(high["view_radius"]), "high profile streams more terrain chunks than medium")
	t.check(not bool(low["sun_shadows"]) and bool(medium["sun_shadows"]) and bool(high["sun_shadows"]), "sun shadows are disabled only on low")
	t.check(float(low["shadow_distance"]) < float(medium["shadow_distance"]) and float(medium["shadow_distance"]) < float(high["shadow_distance"]), "shadow distance scales with quality")
	t.check(int(low["grass_per_chunk"]) < int(medium["grass_per_chunk"]) and int(medium["grass_per_chunk"]) < int(high["grass_per_chunk"]), "grass density scales with quality")
	t.check(int(low["flowers_per_chunk"]) < int(medium["flowers_per_chunk"]) and int(medium["flowers_per_chunk"]) < int(high["flowers_per_chunk"]), "flower density scales with quality")
	t.check(int(low["rain_amount"]) < int(medium["rain_amount"]) and int(medium["rain_amount"]) < int(high["rain_amount"]), "weather particle count scales with quality")
	t.check(int(low["vfx_particle_amount"]) < int(medium["vfx_particle_amount"]) and int(medium["vfx_particle_amount"]) < int(high["vfx_particle_amount"]), "pooled effect particle count scales with quality")
	t.check(GraphicsQuality.normalise(" ULTRA ") == "medium", "unknown quality names safely fall back to medium")
	t.check(int(GraphicsQuality.profile_for("high")["grass_per_chunk"]) == ChunkStreamer.GRASS_PER_CHUNK, "high profile preserves the existing full foliage density")
	t.check(int(GraphicsQuality.profile_for("high")["flowers_per_chunk"]) == ChunkStreamer.FLOWERS_PER_CHUNK, "high profile preserves the existing full flower density")

extends RefCounted
## Biome decor scatter: deterministic, only library models, scales with the graphics profile, and meshes build.

func run(t) -> void:
	var seed := 1234
	var total := 0
	var kinds := {}
	for cx in range(-6, 7, 2):
		for cz in range(-6, 7, 2):
			var a := ChunkStreamer.build_decor(seed, Vector2i(cx, cz), 28)
			t.check(a == ChunkStreamer.build_decor(seed, Vector2i(cx, cz), 28), "decor is deterministic (%d,%d)" % [cx, cz])
			for id in a:
				kinds[id] = true
				total += (a[id] as PackedFloat32Array).size() / 12
	t.check(total > 20, "some decor is placed (%d)" % total)
	t.check(ChunkStreamer.build_decor(seed, Vector2i(0, 0), 0).is_empty(), "zero budget places nothing")
	for id in kinds:
		t.check(FloraKit.merged_mesh(str(id), 0.5) != null, "decor model %s builds" % id)
	t.check(int(GraphicsQuality.profile_for("high")["decor_per_chunk"]) > int(GraphicsQuality.profile_for("low")["decor_per_chunk"]), "high draws more decor than low")

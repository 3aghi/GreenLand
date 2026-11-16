extends SceneTree
## Terrain sampler cost on the canonical world: godot --headless --path . -s tools/bench/terrain_bench.gd
func _init() -> void:
	TerrainSampler.warm_up()
	var spots := {"starter": Vector2(0, 0), "grey hills": Vector2(6500, -700), "borealis peaks": Vector2(51000, -8000), "open sea": Vector2(21000, -1000)}
	for k in spots:
		var c: Vector2 = spots[k]
		var t0 := Time.get_ticks_usec()
		var hmin := 1e9
		var hmax := -1e9
		for i in 20000:
			var h := TerrainSampler.height_at(7, c.x + float(i % 141) * 4.0, c.y + float(i / 141) * 4.0)
			hmin = minf(hmin, h); hmax = maxf(hmax, h)
		var us := float(Time.get_ticks_usec() - t0) / 20000.0
		print("%-15s %.2f us/height  h=[%.1f, %.1f]" % [k, us, hmin, hmax])
	quit()

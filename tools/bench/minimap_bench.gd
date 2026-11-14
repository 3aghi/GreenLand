# Perf probe: cost of one minimap texture regeneration (old per-pixel terrain sampling, 112x112 disc).
extends SceneTree

func _init() -> void:
	var seed_value := 12345
	var size := 112
	for run in 3:
		var t0 := Time.get_ticks_usec()
		var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
		var n := 0
		for y in size:
			for x in size:
				var dx := (float(x) + 0.5 - 56.0) / 56.0
				var dy := (float(y) + 0.5 - 56.0) / 56.0
				if dx * dx + dy * dy > 1.0: continue
				var wx := 10.0 + dx * 70.0
				var wz := -30.0 + dy * 70.0
				var b := TerrainSampler.biome_at(seed_value, wx, wz)
				var h := TerrainSampler.height_at(seed_value, wx, wz)
				img.set_pixel(x, y, Color(h * 0.05, 0.5, 0.2) if b != "" else Color.BLACK)
				n += 1
		print("minimap-equivalent regen: %.1f ms for %d pixels" % [(Time.get_ticks_usec() - t0) / 1000.0, n])
	quit()

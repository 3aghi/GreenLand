# Perf probe for terrain streaming. Run: godot --headless --path . -s res://tools/bench/chunk_bench.gd
# Prints wall-clock ms for the worker-side mesh build and the old main-thread grass scatter.
extends SceneTree

func _init() -> void:
	var seed_value := 12345
	var chunks: Array[Vector2i] = [Vector2i(0, 0), Vector2i(-3, 2), Vector2i(2, -2), Vector2i(4, 4)]
	for c in chunks:
		var t0 := Time.get_ticks_usec()
		var mesh := TerrainMeshBuilder.build_chunk(seed_value, c)
		var t1 := Time.get_ticks_usec()
		print("build_chunk %s: %.1f ms (surfaces=%d)" % [c, (t1 - t0) / 1000.0, mesh.get_surface_count()])
	var streamer := ChunkStreamer.new()
	streamer.world_seed = seed_value
	root.add_child(streamer)
	for c in chunks:
		var holder := Node3D.new()
		streamer.add_child(holder)
		var t0 := Time.get_ticks_usec()
		streamer._scatter_grass(holder, c)
		var t1 := Time.get_ticks_usec()
		print("scatter_grass %s: %.1f ms (children=%d)" % [c, (t1 - t0) / 1000.0, holder.get_child_count()])
	quit()

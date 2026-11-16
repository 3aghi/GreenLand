extends RefCounted
## Grass/flower scatter is computed off the main thread as ready-made MultiMesh buffers: it must be
## deterministic, correctly sized, and applying it must produce valid MultiMeshes.

func run(t: TestCtx) -> void:
	var seed_value := 12345
	var chunk := Vector2i(-3, 2)
	var a := ChunkStreamer.build_scatter(seed_value, chunk)
	var b := ChunkStreamer.build_scatter(seed_value, chunk)
	t.eq(a["grass_count"], b["grass_count"], "scatter is deterministic (grass count)")
	t.eq(a["flower_count"], b["flower_count"], "scatter is deterministic (flower count)")
	t.check(a["grass"] == b["grass"], "scatter is deterministic (grass buffer)")
	t.check(a["flowers"] == b["flowers"], "scatter is deterministic (flower buffer)")
	t.eq((a["grass"] as PackedFloat32Array).size(), int(a["grass_count"]) * 12, "grass buffer = 12 floats per instance")
	t.eq((a["flowers"] as PackedFloat32Array).size(), int(a["flower_count"]) * 16, "flower buffer = 12 transform + 4 colour floats")
	t.check(int(a["grass_count"]) > 0, "a meadow chunk grows grass")
	t.check(int(a["grass_count"]) <= ChunkStreamer.GRASS_PER_CHUNK, "grass count stays within the per-chunk cap")

	# Every instance origin lies inside the chunk footprint (layout: origin.x at 3, origin.z at 11).
	var buf: PackedFloat32Array = a["grass"]
	var size := TerrainMeshBuilder.CHUNK_SIZE
	var inside := true
	for i in int(a["grass_count"]):
		var ox := buf[i * 12 + 3]
		var oz := buf[i * 12 + 11]
		if ox < float(chunk.x) * size or ox > float(chunk.x + 1) * size or oz < float(chunk.y) * size or oz > float(chunk.y + 1) * size:
			inside = false
	t.check(inside, "grass instances stay inside their chunk")

	# Open sea: nothing grows.
	var sea := ChunkStreamer.build_scatter(seed_value, Vector2i(650, -30))
	t.eq(int(sea["grass_count"]) + int(sea["flower_count"]), 0, "no scatter in open water")

	# Applying the buffers creates MultiMeshes with matching instance counts.
	var streamer := ChunkStreamer.new()
	var holder := Node3D.new()
	streamer._apply_scatter(holder, a)
	var mm_nodes := 0
	for child in holder.get_children():
		var mmi := child as MultiMeshInstance3D
		if mmi == null: continue
		mm_nodes += 1
		t.check(mmi.multimesh.instance_count > 0, "multimesh has instances")
	t.check(mm_nodes >= 1, "apply_scatter attaches at least the grass multimesh")
	holder.free()
	streamer.free()

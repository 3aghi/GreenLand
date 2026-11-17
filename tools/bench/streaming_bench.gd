extends Node
## Streaming + memory probe on a far-world route.
## Run: godot --headless --path . res://tools/bench/streaming_bench.tscn -- 6
## Measures engine static memory, chunk queue/worker/active counts and frame wait time.
## This is a repeatable desktop/headless workload probe, NOT Android RSS or GPU profiling.

const QUALITY_LEVELS := ["low", "medium", "high"]
const FAR_ORIGIN := Vector3(56000.0, 20.0, -8000.0)

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var seconds := 6.0
	if not args.is_empty():
		seconds = clampf(float(args[0]), 2.0, 60.0)

	var target := Node3D.new()
	target.name = "StreamingBenchTarget"
	add_child(target)
	target.global_position = FAR_ORIGIN

	var streamer := ChunkStreamer.new()
	streamer.name = "StreamingBench"
	add_child(streamer)

	print("STREAMBENCH start origin=%s seconds_per_profile=%.1f chunk_size=%.1f" % [
		str(FAR_ORIGIN), seconds, TerrainMeshBuilder.CHUNK_SIZE])
	for index in QUALITY_LEVELS.size():
		var quality: String = QUALITY_LEVELS[index]
		if index == 0:
			streamer.configure(424242, target, 2, quality)
		else:
			streamer.set_quality(quality)
		await get_tree().process_frame
		await get_tree().process_frame
		await _measure_profile(streamer, target, quality, seconds)

	streamer.queue_free()
	target.queue_free()
	await get_tree().process_frame
	print("STREAMBENCH done")
	get_tree().quit()

func _measure_profile(streamer: ChunkStreamer, target: Node3D, quality: String, seconds: float) -> void:
	var samples: Array[float] = []
	var baseline_memory := OS.get_static_memory_usage()
	var min_memory := baseline_memory
	var max_memory := baseline_memory
	var peak_memory := OS.get_static_memory_peak_usage()
	var max_active := 0
	var max_pending := 0
	var max_jobs := 0
	var max_nodes := 0
	var elapsed := 0.0
	var frame := 0
	var chunk_size := TerrainMeshBuilder.CHUNK_SIZE
	var offsets := [Vector2i.ZERO, Vector2i(1, 0), Vector2i(2, 0), Vector2i(2, 1), Vector2i(1, 1), Vector2i.ZERO]

	while elapsed < seconds:
		var offset: Vector2i = offsets[int(frame / 90) % offsets.size()]
		target.global_position = FAR_ORIGIN + Vector3(float(offset.x * chunk_size), 0.0, float(offset.y * chunk_size))
		var before := Time.get_ticks_usec()
		await get_tree().process_frame
		var after := Time.get_ticks_usec()
		var frame_ms := float(after - before) / 1000.0
		samples.append(frame_ms)
		elapsed += frame_ms / 1000.0
		frame += 1

		var memory := OS.get_static_memory_usage()
		min_memory = mini(min_memory, memory)
		max_memory = maxi(max_memory, memory)
		peak_memory = maxi(peak_memory, OS.get_static_memory_peak_usage())
		max_active = maxi(max_active, streamer._active.size())
		max_pending = maxi(max_pending, streamer._pending.size())
		max_jobs = maxi(max_jobs, streamer._jobs.size())
		max_nodes = maxi(max_nodes, _descendant_count(streamer))

	samples.sort()
	var count := samples.size()
	var total := 0.0
	for value in samples:
		total += value
	var average := total / float(maxi(1, count))
	var p95 := _percentile(samples, 0.95)
	var p99 := _percentile(samples, 0.99)
	var maximum := samples[count - 1] if count > 0 else 0.0
	print("STREAMBENCH profile=%s frames=%d avg_wait_ms=%.3f p95_wait_ms=%.3f p99_wait_ms=%.3f max_wait_ms=%.3f memory_start_mb=%.2f memory_min_mb=%.2f memory_max_mb=%.2f memory_peak_mb=%.2f active_chunks_max=%d pending_chunks_max=%d worker_jobs_max=%d streamer_nodes_max=%d" % [
		quality, count, average, p95, p99, maximum,
		float(baseline_memory) / 1048576.0, float(min_memory) / 1048576.0,
		float(max_memory) / 1048576.0, float(peak_memory) / 1048576.0,
		max_active, max_pending, max_jobs, max_nodes])

func _percentile(sorted_values: Array[float], fraction: float) -> float:
	if sorted_values.is_empty():
		return 0.0
	var index := clampi(int(ceil(float(sorted_values.size()) * fraction)) - 1, 0, sorted_values.size() - 1)
	return sorted_values[index]

func _descendant_count(node: Node) -> int:
	var total := 1
	for child in node.get_children():
		total += _descendant_count(child)
	return total

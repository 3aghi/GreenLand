# STATUS: DONE
# PHASE: 1
# DEPENDS: client/terrain_mesh_builder.gd
# SPEC: Streams terrain chunks around a target with worker-thread mesh generation and bounded uploads.
class_name ChunkStreamer
extends Node3D

class MeshJob:
	extends RefCounted
	var mesh: ArrayMesh
	var chunk: Vector2i
	var scatter: Dictionary = {}   # grass / flower MultiMesh buffers, computed off the main thread
	var quality_level := "medium"

const MAX_PARALLEL_JOBS := 3
const UPLOAD_BUDGET_USEC := 3000   # main-thread time we allow per frame for finished chunks (at least one is always taken)

var world_seed := 0
var target: Node3D
var view_radius := 2
var quality_level := "medium"
var upload_budget := 3             # hard cap of chunks applied per frame
var _active: Dictionary = {}
var _pending: Array[Vector2i] = []
var _jobs: Dictionary = {}
var _last_center := Vector2i(999999, 999999)

func configure(seed_value: int, follow_target: Node3D, radius: int = 2, quality: String = "medium") -> void:
	world_seed = seed_value
	target = follow_target
	quality_level = GraphicsQuality.normalise(quality)
	view_radius = clampi(radius, 1, 6)
	TerrainMeshBuilder.warm_up()   # create the shared material on the main thread before workers need it
	_refresh_queue()

## Rebuilds only presentation chunks when the selected visual profile changes.
func set_quality(level: String) -> void:
	var next_quality := GraphicsQuality.normalise(level)
	if next_quality == quality_level:
		return
	quality_level = next_quality
	view_radius = int(GraphicsQuality.profile_for(quality_level)["view_radius"])
	for chunk in _active.keys():
		var node := _active[chunk] as Node3D
		if is_instance_valid(node):
			node.queue_free()
	_active.clear()
	_refresh_queue()

func _process(_delta: float) -> void:
	if target == null or not is_instance_valid(target): return
	var center := _world_chunk(target.global_position)
	if center != _last_center: _refresh_queue()
	_poll_jobs()
	_start_jobs()

## 0..1: how much of the ground right around the player (3x3 chunks) is built. Used by the loading screen so the world does
## not rise from nothing after the screen closes.
func ready_fraction() -> float:
	if target == null or not is_instance_valid(target): return 1.0
	var center := _world_chunk(target.global_position)
	var have := 0
	for z in range(center.y - 1, center.y + 2):
		for x in range(center.x - 1, center.x + 2):
			if _active.has(Vector2i(x, z)): have += 1
	return float(have) / 9.0

func _refresh_queue() -> void:
	if target == null: return
	var center := _world_chunk(target.global_position)
	_last_center = center
	_pending.clear()
	for z in range(center.y - view_radius, center.y + view_radius + 1):
		for x in range(center.x - view_radius, center.x + view_radius + 1):
			var chunk := Vector2i(x, z)
			if not _active.has(chunk) and not _has_job(chunk): _pending.append(chunk)
	# Nearest chunks first, so the ground under the player appears before the far ring.
	_pending.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return (a - center).length_squared() < (b - center).length_squared())
	_unload_far(center)

func _start_jobs() -> void:
	var running := _jobs.size()
	while running < MAX_PARALLEL_JOBS and not _pending.is_empty():
		var chunk: Vector2i = _pending.pop_front()
		var job := MeshJob.new()
		job.chunk = chunk
		job.quality_level = quality_level
		var task := WorkerThreadPool.add_task(Callable(self, "_build_job").bind(job), false, "GreenLand terrain chunk")
		_jobs[task] = job
		running += 1

func _build_job(job: MeshJob) -> void:
	job.mesh = TerrainMeshBuilder.build_chunk(world_seed, job.chunk)
	job.scatter = build_scatter(world_seed, job.chunk, job.quality_level)

func _poll_jobs() -> void:
	var uploaded := 0
	var started := Time.get_ticks_usec()
	for task in _jobs.keys():
		if uploaded >= upload_budget: break
		if uploaded > 0 and Time.get_ticks_usec() - started > UPLOAD_BUDGET_USEC: break
		if not WorkerThreadPool.is_task_completed(int(task)): continue
		WorkerThreadPool.wait_for_task_completion(int(task))
		var job := _jobs[task] as MeshJob
		_jobs.erase(task)
		if job.quality_level == quality_level and job.mesh != null and _within_view(job.chunk):
			var instance := MeshInstance3D.new()
			instance.name = "Chunk_%d_%d" % [job.chunk.x, job.chunk.y]
			instance.mesh = job.mesh
			add_child(instance)
			_active[job.chunk] = instance
			_apply_scatter(instance, job.scatter)
		elif job.quality_level != quality_level and _within_view(job.chunk) and not _pending.has(job.chunk):
			# A quality switch may happen while a worker is building. Discard its stale
			# scatter buffer and enqueue the same chunk with the new profile.
			_pending.append(job.chunk)
		uploaded += 1

func _unload_far(center: Vector2i) -> void:
	for chunk in _active.keys():
		var key := chunk as Vector2i
		if maxi(absi(key.x - center.x), absi(key.y - center.y)) > view_radius + 1:
			var node := _active[key] as Node3D
			if is_instance_valid(node): node.queue_free()
			_active.erase(key)

func _within_view(chunk: Vector2i) -> bool:
	return maxi(absi(chunk.x - _last_center.x), absi(chunk.y - _last_center.y)) <= view_radius

func _has_job(chunk: Vector2i) -> bool:
	for task in _jobs:
		if (_jobs[task] as MeshJob).chunk == chunk: return true
	return false

func _world_chunk(pos: Vector3) -> Vector2i:
	return Vector2i(floori(pos.x / TerrainMeshBuilder.CHUNK_SIZE), floori(pos.z / TerrainMeshBuilder.CHUNK_SIZE))

func _exit_tree() -> void:
	for task in _jobs.keys(): WorkerThreadPool.wait_for_task_completion(int(task))
	_jobs.clear()

# ---------------------------------------------------------------------------
# Grass tufts and flowers (MultiMesh, deterministic per chunk, handoff 009)
# ---------------------------------------------------------------------------
const GRASS_PER_CHUNK := 360
const FLOWERS_PER_CHUNK := 14
static var _grass_mesh: ArrayMesh = null
static var _flower_mesh: ArrayMesh = null

static func _grass_blade_mesh() -> ArrayMesh:
	if _grass_mesh != null: return _grass_mesh
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var base_col := Color("#2F7A2C")
	var tip_col := Color("#6FBF45")
	for i in 3:
		var a := float(i) * PI / 3.0
		var dir := Vector3(cos(a), 0, sin(a)) * 0.07
		verts.append_array(PackedVector3Array([-dir, dir, Vector3(0, 0.32, 0) + dir * 0.2]))
		cols.append_array(PackedColorArray([base_col, base_col, tip_col]))
		verts.append_array(PackedVector3Array([dir, -dir, Vector3(0, 0.32, 0) + dir * 0.2]))
		cols.append_array(PackedColorArray([base_col, base_col, tip_col]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = cols
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 1.0
	m.surface_set_material(0, mat)
	_grass_mesh = m
	return m

static func _flower_blob_mesh() -> ArrayMesh:
	if _flower_mesh != null: return _flower_mesh
	var sphere := SphereMesh.new()
	sphere.radius = 0.09
	sphere.height = 0.18
	sphere.radial_segments = 6
	sphere.rings = 3
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.8
	sphere.material = mat
	var arrays := sphere.get_mesh_arrays()
	var lifted := PackedVector3Array()
	for v in (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array):
		lifted.append(v + Vector3(0, 0.28, 0))   # blobs float above the ground like the old flowers
	arrays[Mesh.ARRAY_VERTEX] = lifted
	var arr := ArrayMesh.new()
	arr.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	arr.surface_set_material(0, mat)
	_flower_mesh = arr
	return arr

## Pure and thread-safe: decides where grass tufts and flowers go for one chunk and returns ready-to-upload
## MultiMesh buffers (12 floats per instance, +4 colour floats for flowers). Deterministic per chunk and seed.
const GRASS_LOOKS := ["", "meadow", "pine", "sun_meadow", "mist_forest", "fen", "ruin_meadow", "oasis"]

static func build_scatter(p_world_seed: int, chunk: Vector2i, quality: String = "high") -> Dictionary:
	var profile := GraphicsQuality.profile_for(quality)
	var grass_target := int(profile["grass_per_chunk"])
	var flower_target := int(profile["flowers_per_chunk"])
	var size := TerrainMeshBuilder.CHUNK_SIZE
	var origin := Vector2(float(chunk.x) * size, float(chunk.y) * size)
	var grass := PackedFloat32Array()
	var flowers := PackedFloat32Array()
	var variants := PackedInt32Array()
	var grass_count := 0
	var flower_count := 0
	var palette := [Color("#FFD84A"), Color("#FF7BAC"), Color("#FFFFFF"), Color("#B58CFF")]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(chunk.x, chunk.y, p_world_seed))
	for i in grass_target + flower_target:
		var x := origin.x + rng.randf() * size
		var z := origin.y + rng.randf() * size
		var h := TerrainSampler.height_at(p_world_seed, x, z)
		if h < 0.7: continue
		var biome := TerrainSampler.biome_at(p_world_seed, x, z)
		if biome != "meadow" and biome != "pine_forest": continue
		if not GRASS_LOOKS.has(TerrainSampler.look_at(p_world_seed, x, z)): continue
		if TerrainSampler.slope_at(p_world_seed, x, z) > 0.55: continue
		var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.7, 1.3))
		var pos := Vector3(x, h - 0.02, z)
		if i < grass_target:
			_push_transform(grass, basis, pos)
			grass_count += 1
		else:
			var variant := rng.randi() % palette.size()
			_push_transform(flowers, basis, pos)
			var col: Color = palette[variant]
			flowers.append_array(PackedFloat32Array([col.r, col.g, col.b, col.a]))
			variants.append(variant)
			flower_count += 1
	return {"grass": grass, "grass_count": grass_count, "flowers": flowers, "flower_count": flower_count, "flower_variants": variants,
		"decor": build_decor(p_world_seed, chunk, int(profile.get("decor_per_chunk", 0)))}

## Biome dressing from the flora library: [model id, relative weight, height in metres]. Rocks and ferns break up bare terrain.
const DECOR := {
	"meadow": [["bed_leaf", 4, 0.3], ["broad_leaf", 3, 0.5], ["sprout", 3, 0.5], ["rock_round", 1, 0.6]],
	"pine_forest": [["fern", 6, 0.45], ["glow_mushrooms", 2, 0.35], ["ivy", 2, 0.6], ["rock_round", 2, 0.6], ["rock_tall", 1, 1.3]],
	"rocky_hills": [["rock_tall", 3, 1.3], ["rock_round", 4, 0.6], ["sprout", 1, 0.5]],
	"shore": [["sprout", 3, 0.5], ["broad_leaf", 2, 0.5], ["rock_round", 1, 0.6]],
	"frost_highlands": [["rock_tall", 2, 1.3], ["rock_round", 3, 0.6]],
	"ember_isle": [["rock_tall", 3, 1.3], ["rock_round", 2, 0.6]],
}
const DECOR_RANGE_M := 90.0

## Pure and thread-safe: {model id: transform buffer} of decor props for one chunk (deterministic).
static func build_decor(p_world_seed: int, chunk: Vector2i, count: int) -> Dictionary:
	var out := {}
	if count <= 0: return out
	var size := TerrainMeshBuilder.CHUNK_SIZE
	var origin := Vector2(float(chunk.x) * size, float(chunk.y) * size)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(chunk.x, chunk.y, p_world_seed + 7919))
	for i in count:
		var x := origin.x + rng.randf() * size
		var z := origin.y + rng.randf() * size
		var h := TerrainSampler.height_at(p_world_seed, x, z)
		if h < 0.7: continue
		var biome := TerrainSampler.biome_at(p_world_seed, x, z)
		if not DECOR.has(biome): continue
		if TerrainSampler.slope_at(p_world_seed, x, z) > 0.8: continue
		var list: Array = DECOR[biome]
		var total := 0
		for e in list: total += int(e[1])
		var roll := rng.randi() % total
		var pick: Array = list[0]
		for e in list:
			roll -= int(e[1])
			if roll < 0:
				pick = e
				break
		var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.75, 1.35))
		if not out.has(pick[0]): out[pick[0]] = PackedFloat32Array()
		_push_transform(out[pick[0]], basis, Vector3(x, h - 0.04, z))
	return out

## MultiMesh buffer layout for TRANSFORM_3D: three rows of (basis row xyz, origin component).
static func _push_transform(buffer: PackedFloat32Array, b: Basis, o: Vector3) -> void:
	buffer.append_array(PackedFloat32Array([
		b.x.x, b.y.x, b.z.x, o.x,
		b.x.y, b.y.y, b.z.y, o.y,
		b.x.z, b.y.z, b.z.z, o.z]))

## Main thread: cheap. Hands the precomputed buffers to MultiMeshes.
func _apply_scatter(chunk_node: Node3D, data: Dictionary) -> void:
	var grass_count := int(data.get("grass_count", 0))
	if grass_count > 0:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _grass_blade_mesh()
		mm.instance_count = grass_count
		mm.buffer = data["grass"]
		var inst := MultiMeshInstance3D.new()
		inst.multimesh = mm
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		inst.visibility_range_end = GRASS_RANGE_M    # whole-chunk instance: far chunks drop out (saves a draw call each)
		chunk_node.add_child(inst)
	var flower_count := int(data.get("flower_count", 0))
	if flower_count > 0:
		_apply_flowers(chunk_node, data, flower_count)
	_apply_decor(chunk_node, data.get("decor", {}))

func _apply_decor(chunk_node: Node3D, decor: Dictionary) -> void:
	for id in decor:
		var buf: PackedFloat32Array = decor[id]
		var mesh := FloraKit.merged_mesh(str(id), _decor_height(str(id)))
		if mesh == null or buf.size() < 12: continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = buf.size() / 12
		mm.buffer = buf
		var inst := MultiMeshInstance3D.new()
		inst.multimesh = mm
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		inst.visibility_range_end = DECOR_RANGE_M
		chunk_node.add_child(inst)

static func _decor_height(id: String) -> float:
	for biome in DECOR:
		for e in DECOR[biome]:
			if e[0] == id: return float(e[2])
	return 0.5

# colour palette index -> real 3D flower (CC-BY flora library, light meshes only: 450-730 triangles each)
const FLOWER_MODELS: Array[String] = ["red_lily", "blue_lily", "amethyst_bud"]
const FLOWER_HEIGHT := 0.32
const GRASS_RANGE_M := 70.0
const FLOWER_RANGE_M := 48.0

func _apply_flowers(chunk_node: Node3D, data: Dictionary, flower_count: int) -> void:
	var buffer: PackedFloat32Array = data["flowers"]
	var variants: PackedInt32Array = data.get("flower_variants", PackedInt32Array())
	for v in FLOWER_MODELS.size():
		var mesh := FloraKit.merged_mesh(FLOWER_MODELS[v], FLOWER_HEIGHT)
		var picked := PackedFloat32Array()
		var n := 0
		for i in flower_count:
			if mesh != null and (variants.size() <= i or variants[i] % FLOWER_MODELS.size() != v):
				continue
			if mesh == null and v > 0:
				continue
			var base := i * 16
			if mesh != null:
				picked.append_array(buffer.slice(base, base + 12))   # transform only, textures carry the colour
			else:
				picked.append_array(buffer.slice(base, base + 16))   # fallback blobs keep their colour floats
			n += 1
		if n == 0:
			continue
		var fm := MultiMesh.new()
		fm.transform_format = MultiMesh.TRANSFORM_3D
		if mesh != null:
			fm.mesh = mesh
		else:
			fm.use_colors = true
			fm.mesh = _flower_blob_mesh()
		fm.instance_count = n
		fm.buffer = picked
		var finst := MultiMeshInstance3D.new()
		finst.multimesh = fm
		finst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		finst.visibility_range_end = FLOWER_RANGE_M  # up to 3 draw calls per chunk: only the nearby chunks need them
		chunk_node.add_child(finst)

## Kept for tools/tests: builds and applies the scatter synchronously.
func _scatter_grass(chunk_node: Node3D, chunk: Vector2i) -> void:
	_apply_scatter(chunk_node, build_scatter(world_seed, chunk))

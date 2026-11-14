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

var world_seed := 0
var target: Node3D
var view_radius := 2
var upload_budget := 1
var _active: Dictionary = {}
var _pending: Array[Vector2i] = []
var _jobs: Dictionary = {}
var _last_center := Vector2i(999999, 999999)

func configure(seed_value: int, follow_target: Node3D, radius: int = 2) -> void:
	world_seed = seed_value
	target = follow_target
	view_radius = clampi(radius, 1, 6)
	_refresh_queue()

func _process(_delta: float) -> void:
	if target == null or not is_instance_valid(target): return
	var center := _world_chunk(target.global_position)
	if center != _last_center: _refresh_queue()
	_poll_jobs()
	_start_jobs()

func _refresh_queue() -> void:
	if target == null: return
	var center := _world_chunk(target.global_position)
	_last_center = center
	_pending.clear()
	for z in range(center.y - view_radius, center.y + view_radius + 1):
		for x in range(center.x - view_radius, center.x + view_radius + 1):
			var chunk := Vector2i(x, z)
			if not _active.has(chunk) and not _has_job(chunk): _pending.append(chunk)
	_unload_far(center)

func _start_jobs() -> void:
	var running := _jobs.size()
	while running < 2 and not _pending.is_empty():
		var chunk: Vector2i = _pending.pop_front()
		var job := MeshJob.new()
		job.chunk = chunk
		var task := WorkerThreadPool.add_task(Callable(self, "_build_job").bind(job), false, "GreenLand terrain chunk")
		_jobs[task] = job
		running += 1

func _build_job(job: MeshJob) -> void:
	job.mesh = TerrainMeshBuilder.build_chunk(world_seed, job.chunk)

func _poll_jobs() -> void:
	var uploaded := 0
	for task in _jobs.keys():
		if uploaded >= upload_budget: break
		if not WorkerThreadPool.is_task_completed(int(task)): continue
		WorkerThreadPool.wait_for_task_completion(int(task))
		var job := _jobs[task] as MeshJob
		_jobs.erase(task)
		if job.mesh != null and _within_view(job.chunk):
			var instance := MeshInstance3D.new()
			instance.name = "Chunk_%d_%d" % [job.chunk.x, job.chunk.y]
			instance.mesh = job.mesh
			add_child(instance)
			_active[job.chunk] = instance
			_scatter_grass(instance, job.chunk)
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
	var arr := ArrayMesh.new()
	arr.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, sphere.get_mesh_arrays())
	arr.surface_set_material(0, mat)
	_flower_mesh = arr
	return arr

func _scatter_grass(chunk_node: Node3D, chunk: Vector2i) -> void:
	var size := TerrainMeshBuilder.CHUNK_SIZE
	var origin := Vector2(float(chunk.x) * size, float(chunk.y) * size)
	var grass_xf: Array = []
	var flower_xf: Array = []
	var flower_col: Array = []
	var palette := [Color("#FFD84A"), Color("#FF7BAC"), Color("#FFFFFF"), Color("#B58CFF")]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(chunk.x, chunk.y, world_seed))
	for i in GRASS_PER_CHUNK + FLOWERS_PER_CHUNK:
		var x := origin.x + rng.randf() * size
		var z := origin.y + rng.randf() * size
		var h := TerrainSampler.height_at(world_seed, x, z)
		if h < 0.7: continue
		var biome := TerrainSampler.biome_at(world_seed, x, z)
		if biome != "meadow" and biome != "pine_forest": continue
		if TerrainSampler.slope_at(world_seed, x, z) > 0.55: continue
		var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.7, 1.3))
		var xf := Transform3D(basis, Vector3(x, h - 0.02, z) - chunk_node.global_position)
		if i < GRASS_PER_CHUNK:
			grass_xf.append(xf)
		else:
			xf.origin.y += 0.28
			flower_xf.append(xf)
			flower_col.append(palette[rng.randi() % palette.size()])
	if not grass_xf.is_empty():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _grass_blade_mesh()
		mm.instance_count = grass_xf.size()
		for k in grass_xf.size(): mm.set_instance_transform(k, grass_xf[k])
		var inst := MultiMeshInstance3D.new()
		inst.multimesh = mm
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		chunk_node.add_child(inst)
	if not flower_xf.is_empty():
		var fm := MultiMesh.new()
		fm.transform_format = MultiMesh.TRANSFORM_3D
		fm.use_colors = true
		fm.mesh = _flower_blob_mesh()
		fm.instance_count = flower_xf.size()
		for k in flower_xf.size():
			fm.set_instance_transform(k, flower_xf[k])
			fm.set_instance_color(k, flower_col[k])
		var finst := MultiMeshInstance3D.new()
		finst.multimesh = fm
		finst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		chunk_node.add_child(finst)

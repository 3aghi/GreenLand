# STATUS: DONE
# PHASE: 1
# DEPENDS: sim/terrain_sampler.gd
# SPEC: Builds smooth-shaded 32 m terrain chunks (shared vertices, smooth normals, blended biome vertex colours).
# API: static func build_chunk(world_seed: int, chunk: Vector2i) -> ArrayMesh
# NOTES: Handoff 008 replaced the flat-shaded triangle soup (which looked spiky) with an indexed grid.
#   Normals come from central differences of TerrainSampler.height_at, so chunk borders match exactly.
class_name TerrainMeshBuilder
extends RefCounted

const CHUNK_SIZE := 32.0
const STEP := 1.28

static var _material: StandardMaterial3D = null

static func build_chunk(world_seed: int, chunk: Vector2i) -> ArrayMesh:
	var steps := int(round(CHUNK_SIZE / STEP))
	var count := steps + 1
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var origin := Vector2(chunk.x * CHUNK_SIZE, chunk.y * CHUNK_SIZE)
	vertices.resize(count * count)
	normals.resize(count * count)
	colors.resize(count * count)
	uvs.resize(count * count)
	for z in count:
		for x in count:
			var wx := origin.x + float(x) * STEP
			var wz := origin.y + float(z) * STEP
			var h := TerrainSampler.height_at(world_seed, wx, wz)
			var i := z * count + x
			vertices[i] = Vector3(wx, h, wz)
			normals[i] = _normal(world_seed, wx, wz)
			colors[i] = _vertex_color(world_seed, wx, wz, h, normals[i].y)
			uvs[i] = Vector2(wx, wz) * 0.08
	for z in steps:
		for x in steps:
			var a := z * count + x
			var b := a + 1
			var c := a + count
			var d := c + 1
			# Godot front faces are clockwise seen from above (+Y).
			indices.append_array(PackedInt32Array([a, b, c, b, d, c]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _get_material())
	return mesh

## Call once on the main thread before worker threads call build_chunk (creates the shared material).
static func warm_up() -> void:
	_get_material()

static func _get_material() -> StandardMaterial3D:
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
		_material.roughness = 0.92
		_material.metallic_specular = 0.08
		_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _material

static func _normal(world_seed: int, x: float, z: float) -> Vector3:
	var e := 0.8
	var hl := TerrainSampler.height_at(world_seed, x - e, z)
	var hr := TerrainSampler.height_at(world_seed, x + e, z)
	var hd := TerrainSampler.height_at(world_seed, x, z - e)
	var hu := TerrainSampler.height_at(world_seed, x, z + e)
	return Vector3(hl - hr, 2.0 * e, hd - hu).normalized()

static func _vertex_color(world_seed: int, x: float, z: float, h: float, up: float) -> Color:
	var biome := TerrainSampler.biome_at(world_seed, x, z)
	var base := _biome_color(biome)
	# Soft large-scale tint so the grass is not one flat colour.
	var tint := sin(x * 0.11 + z * 0.07) * 0.42 + sin(x * 0.043 - z * 0.09) * 0.38 + sin(x * 0.23 + z * 0.19) * 0.20
	base = base.lightened(tint * 0.10) if tint > 0.0 else base.darkened(-tint * 0.09)
	if h < 0.55:
		base = base.lerp(Color("#E9D8A6"), clampf((0.55 - h) / 0.55, 0.0, 1.0))
	if h <= 0.0:
		base = base.lerp(Color("#3E8FB8"), clampf(-h / 1.4, 0.0, 1.0))
	if biome != "coral_reef" and up < 0.86:
		base = base.lerp(Color("#8E8B84"), clampf((0.86 - up) * 3.0, 0.0, 0.8))
	return base

static func _biome_color(biome: String) -> Color:
	match biome:
		"meadow": return Color("#65B94C")
		"shore": return Color("#EBD9A0")
		"rocky_hills": return Color("#858B91")
		"pine_forest": return Color("#2F7847")
		"ember_isle": return Color("#6B4B3E")
		"coral_reef": return Color("#2F8FD6")
		_: return Color("#315F91")

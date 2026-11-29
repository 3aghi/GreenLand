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
	# Heights once for a grid padded by one vertex, normals by central differences on that grid (a neighbouring chunk samples the
	# same absolute points, so seams stay exact) - one height_at per vertex instead of five.
	var pad := count + 2
	var heights := PackedFloat32Array()
	heights.resize(pad * pad)
	for z in pad:
		for x in pad:
			heights[z * pad + x] = TerrainSampler.height_at(world_seed, origin.x + float(x - 1) * STEP, origin.y + float(z - 1) * STEP)
	for z in count:
		for x in count:
			var wx := origin.x + float(x) * STEP
			var wz := origin.y + float(z) * STEP
			var pi := (z + 1) * pad + (x + 1)
			var h := heights[pi]
			var i := z * count + x
			vertices[i] = Vector3(wx, h, wz)
			normals[i] = Vector3(heights[pi - 1] - heights[pi + 1], 2.0 * STEP, heights[pi - pad] - heights[pi + pad]).normalized()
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
	var look := TerrainSampler.look_at(world_seed, x, z)
	var base := _look_color(look) if look != "" else _biome_color(biome)
	# Soft large-scale tint so the grass is not one flat colour.
	var tint := sin(x * 0.11 + z * 0.07) * 0.42 + sin(x * 0.043 - z * 0.09) * 0.38 + sin(x * 0.23 + z * 0.19) * 0.20
	base = base.lightened(tint * 0.10) if tint > 0.0 else base.darkened(-tint * 0.09)
	var lt := TerrainSampler.landform_tint(world_seed, x, z)          # each designed landform has its own soil
	if lt.y > 0.0 and h > 0.55:
		var soil := Color("#8C9096")
		match int(lt.x):
			TerrainSampler.LF_MESA: soil = Color("#C98B5A")
			TerrainSampler.LF_VALLEY: soil = Color("#3F9A55")
			TerrainSampler.LF_CRATER: soil = Color("#5E5551")
			TerrainSampler.LF_TERRACE: soil = Color("#B7C45A")
		base = base.lerp(soil, lt.y * 0.7)
	if h > 26.0:
		base = base.lerp(Color("#F1F5F8"), clampf((h - 26.0) / 8.0, 0.0, 0.9))          # snow caps on the highest summits
	if h < 0.55:
		base = base.lerp(Color("#E9D8A6"), clampf((0.55 - h) / 0.55, 0.0, 1.0))
	if h <= 0.0:
		base = base.lerp(Color("#3E8FB8"), clampf(-h / 1.4, 0.0, 1.0))
	if biome != "coral_reef" and up < 0.86:
		base = base.lerp(Color("#8E8B84"), clampf((0.86 - up) * 3.0, 0.0, 0.8))
	return base

const LOOK_COLORS := {
	"snow": "#EEF3F6", "snow_pine": "#C9DADC", "tundra": "#9FAE8E", "glacier": "#BFE0EE", "ice_beach": "#D8E8EC",
	"frost_fen": "#8FA79A", "desert": "#DDB86E", "badlands": "#B5683C", "salt": "#EDE7DA", "black_sand": "#4A4745",
	"lava_rock": "#5A3B34", "scorched": "#6E4A36", "ash": "#6B6967", "mirage": "#E3C98F", "oasis": "#6CBF63",
	"crystal": "#8F88CC", "fen": "#5F7F4B", "mist_forest": "#3F7A5C", "sun_meadow": "#A8C74E", "cinder": "#5F5A55",
	"grey_rock": "#868C92", "iron_rock": "#6F7479", "storm_rock": "#5E6670", "ruin_stone": "#8E8A7C", "ruin_meadow": "#6FAF58",
	"reef_sand": "#F0E2B2", "summit": "#D9DEE6", "cloud": "#9CCFB4", "beach": "#EBD9A0", "pine": "#2F7847", "meadow": "#65B94C",
}

static func _look_color(look: String) -> Color:
	return Color(str(LOOK_COLORS.get(look, "#65B94C")))

static func _biome_color(biome: String) -> Color:
	match biome:
		"meadow": return Color("#65B94C")
		"shore": return Color("#EBD9A0")
		"rocky_hills": return Color("#858B91")
		"pine_forest": return Color("#2F7847")
		"ember_isle": return Color("#6B4B3E")
		"coral_reef": return Color("#2F8FD6")
		_: return Color("#315F91")

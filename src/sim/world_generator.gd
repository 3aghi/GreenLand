# STATUS: DONE
# PHASE: 1
# DEPENDS: sim/terrain_sampler.gd, sim/simulation.gd
# SPEC: Deterministic jittered-grid resource placement weighted by biome node density.
# API: static func generate_initial(sim: Simulation) -> void; static func generate_chunk(sim: Simulation, chunk: Vector2i, chunk_size: float) -> void
class_name WorldGenerator
extends RefCounted

const CELL_SIZE := 6.0
const CLEARING_RADIUS := 8.0
const DENSITY := 0.90   # fraction of the old density: the island is much bigger, keep node count playable on phones

static func generate_initial(sim: Simulation) -> void:
	for z in range(-2, 2):
		for x in range(-2, 2):
			generate_chunk(sim, Vector2i(x, z), 32.0)

static func active_map(sim: Simulation) -> int:
	return int(sim.world.flags.get("gen_map_id", 1))

static func map_seed(sim: Simulation, map_id: int = -1) -> int:
	var mid := map_id if map_id > 0 else active_map(sim)
	var offset := int(sim.data.get_def("maps", str(mid)).get("seed_offset", mid * 7919))
	return int(sim.world.world_seed) + offset

static func generate_chunk(sim: Simulation, chunk: Vector2i, chunk_size: float) -> void:
	var mid := active_map(sim)
	var key := "m%d_generated_%d_%d" % [mid, chunk.x, chunk.y]
	var generated: Dictionary = sim.world.flags.get("generated_chunks", {})
	if generated.has(key): return
	var seed := map_seed(sim, mid)
	var start_x := float(chunk.x) * chunk_size
	var start_z := float(chunk.y) * chunk_size
	var cells := int(ceil(chunk_size / CELL_SIZE))
	for cz in cells:
		for cx in cells:
			var cell_x := start_x + float(cx) * CELL_SIZE
			var cell_z := start_z + float(cz) * CELL_SIZE
			var x := cell_x + _unit(seed, cx, cz, chunk.x, chunk.y, 1) * CELL_SIZE
			var z := cell_z + _unit(seed, cx, cz, chunk.x, chunk.y, 2) * CELL_SIZE
			if x >= start_x + chunk_size or z >= start_z + chunk_size: continue
			if Vector2(x, z).length() < CLEARING_RADIUS: continue
			if TerrainSampler.is_water(sim.world.world_seed, x, z): continue
			if TerrainSampler.slope_at(sim.world.world_seed, x, z) > 0.65: continue
			var map_profile: Dictionary = sim.data.get_def("maps", str(mid))
			var profile_biome := str(map_profile.get("biome", ""))
			var biome := profile_biome if sim.data.has_def("biomes", profile_biome) else TerrainSampler.biome_at(sim.world.world_seed, x, z)
			var weights: Dictionary = {}
			for node_id in sim.data.get_def("biomes", biome).get("nodes", {}):
				if bool(sim.data.get_def("resource_nodes", str(node_id)).get("water_plant", false)): continue        # reeds / lotus grow in the shallows (SeabedNodesSystem), never on dry land
				weights[node_id] = sim.data.get_def("biomes", biome)["nodes"][node_id]
			var total := 0.0
			for node_id in weights: total += float(weights[node_id])
			if total <= 0.0: continue
			var chance := minf(0.5, total * CELL_SIZE * CELL_SIZE / 100.0 * DENSITY)
			if _unit(seed, cx, cz, chunk.x, chunk.y, 3) > chance: continue
			var roll := _unit(seed, cx, cz, chunk.x, chunk.y, 4) * total
			var selected := ""
			for node_id in weights:
				roll -= float(weights[node_id])
				if roll <= 0.0:
					selected = str(node_id)
					break
			if selected.is_empty(): selected = str(weights.keys()[0])
			sim.spawn_node(selected, Vector3(x, TerrainSampler.height_at(sim.world.world_seed, x, z), z), mid)
	generated[key] = true
	sim.world.flags["generated_chunks"] = generated

## Generates resource nodes for every chunk within `radius` chunks of a world position (lazy world growth).
static func ensure_around(sim: Simulation, pos: Vector3, radius: int, chunk_size: float = 32.0) -> void:
	var center := Vector2i(floori(pos.x / chunk_size), floori(pos.z / chunk_size))
	for cz in range(center.y - radius, center.y + radius + 1):
		for cx in range(center.x - radius, center.x + radius + 1):
			var mid := Vector2((float(cx) + 0.5) * chunk_size, (float(cz) + 0.5) * chunk_size)
			if TerrainSampler.island_index_at(sim.world.world_seed, mid.x, mid.y) < 0 and TerrainSampler.island_index_at(sim.world.world_seed, mid.x + chunk_size, mid.y) < 0 and TerrainSampler.island_index_at(sim.world.world_seed, mid.x - chunk_size, mid.y) < 0 and TerrainSampler.island_index_at(sim.world.world_seed, mid.x, mid.y + chunk_size) < 0 and TerrainSampler.island_index_at(sim.world.world_seed, mid.x, mid.y - chunk_size) < 0: continue
			generate_chunk(sim, Vector2i(cx, cz), chunk_size)

static func _unit(seed: int, x: int, z: int, cx: int, cz: int, salt: int) -> float:
	var value := sin(float(seed) * 0.001 + float(x * 127 + z * 311 + cx * 719 + cz * 997 + salt * 1597)) * 43758.5453
	return value - floor(value)

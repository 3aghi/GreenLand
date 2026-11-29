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
			var region_extra: Dictionary = sim.data.table("region_flora").get(TerrainSampler.region_at(sim.world.world_seed, x, z), {})
			for node_id in region_extra:
				if str(node_id) != "name_key": weights[node_id] = float(region_extra[node_id])          # region-exclusive resources: only found when exploring there
			_apply_look_rules(sim, weights, TerrainSampler.look_at(sim.world.world_seed, x, z))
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
	_spawn_landform_sites(sim, chunk, chunk_size, mid)
	_spawn_wayside(sim, chunk, chunk_size, mid)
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


## Landform sites: every designed landform (TerrainSampler.landform_cell) carries a small cluster of resources that fits it, so
## climbing a peak, crossing a mesa or entering a crater is worth the walk. Deterministic; spawned with the chunk that holds the centre.
const LANDFORM_SITES := {
	TerrainSampler.LF_PEAK: ["crystal_node", "crystal_node", "gold_vein", "iron_vein"],
	TerrainSampler.LF_MESA: ["sunpetal_patch", "sunpetal_patch", "beehive", "iron_vein", "berry_bush"],
	TerrainSampler.LF_VALLEY: ["spotted_mushroom_patch", "mushroom_patch", "moss_patch", "clay_bank", "lupine_patch"],
	TerrainSampler.LF_CRATER: ["amethyst_bud_patch", "amethyst_bud_patch", "crystal_node", "glimmer_mushroom_patch", "copper_vein"],
	TerrainSampler.LF_TERRACE: ["apple_tree", "apple_tree", "rose_patch", "berry_bush", "daisy_patch"],
}

static func _spawn_landform_sites(sim: Simulation, chunk: Vector2i, chunk_size: float, mid: int) -> void:
	var ws := sim.world.world_seed
	var x0 := float(chunk.x) * chunk_size
	var z0 := float(chunk.y) * chunk_size
	var cx0 := floori(x0 / TerrainSampler.LF_CELL)
	var cz0 := floori(z0 / TerrainSampler.LF_CELL)
	var cx1 := floori((x0 + chunk_size) / TerrainSampler.LF_CELL)
	var cz1 := floori((z0 + chunk_size) / TerrainSampler.LF_CELL)
	for cz in range(cz0, cz1 + 1):
		for cx in range(cx0, cx1 + 1):
			var f := TerrainSampler.landform_cell(ws, cx, cz)
			if f.is_empty(): continue
			var c: Vector2 = f["center"]
			if c.x < x0 or c.x >= x0 + chunk_size or c.y < z0 or c.y >= z0 + chunk_size: continue
			if TerrainSampler.island_index_at(ws, c.x, c.y) < 0 or TerrainSampler.is_water(ws, c.x, c.y): continue
			if int(f["kind"]) in [TerrainSampler.LF_PEAK, TerrainSampler.LF_MESA, TerrainSampler.LF_CRATER] and TerrainSampler._lf_hash(ws, cx, cz, 22) < 0.6:
				DungeonSystem.register_cave(sim, cx, cz)          # a cave mouth at the foot of the feature
			if int(f["kind"]) == TerrainSampler.LF_PEAK and float(f["amp"]) >= 0.55:          # the tallest peaks are guarded by a Summit Titan
				var dyn: Dictionary = sim.world.flags.get("dyn_habitats", {})
				var hid := "titan_%d_%d" % [cx, cz]
				if not dyn.has(hid):
					dyn[hid] = {"id": hid, "kind": "creature_nest", "creature": "summit_titan", "pos": [c.x, c.y], "radius": 14.0, "spawn_cap": 1, "respawn_s": 3600.0, "roam_radius": 50.0}
					sim.world.flags["dyn_habitats"] = dyn
			var list: Array = LANDFORM_SITES.get(int(f["kind"]), [])
			for i in list.size():
				var ang := TAU * (float(i) / float(list.size())) + TerrainSampler._lf_hash(ws, cx, cz, 9)
				var rad := 3.0 + 7.0 * TerrainSampler._lf_hash(ws, cx, cz, 10 + i)
				if int(f["kind"]) == TerrainSampler.LF_CRATER: rad += float(f["radius"]) * 0.12
				var p := c + Vector2(cos(ang), sin(ang)) * rad
				if TerrainSampler.is_water(ws, p.x, p.y): continue
				sim.spawn_node(str(list[i]), Vector3(p.x, TerrainSampler.height_at(ws, p.x, p.y), p.y), mid)


## Wayside discoveries: roughly one per 250 x 250 m of inland ground (never near the starter basin, landmarks, nests or plots):
## a ruined cache, an abandoned pack or a rune stone. Deterministic per chunk so every player finds the same ones.
const WAYSIDE := ["ruined_cache", "ruined_cache", "abandoned_pack", "abandoned_pack", "rune_stone"]
static func _spawn_wayside(sim: Simulation, chunk: Vector2i, chunk_size: float, mid: int) -> void:
	var ws := sim.world.world_seed
	if TerrainSampler._lf_hash(ws, chunk.x, chunk.y, 77) >= 0.02: return
	var x := (float(chunk.x) + 0.15 + 0.7 * TerrainSampler._lf_hash(ws, chunk.x, chunk.y, 78)) * chunk_size
	var z := (float(chunk.y) + 0.15 + 0.7 * TerrainSampler._lf_hash(ws, chunk.x, chunk.y, 79)) * chunk_size
	if Vector2(x, z).length() < 160.0: return
	if TerrainSampler.island_index_at(ws, x, z) < 0 or TerrainSampler.is_water(ws, x, z): return
	if TerrainSampler._keep_fade(x, z) < 0.999: return
	var kind := int(TerrainSampler._lf_hash(ws, chunk.x, chunk.y, 80) * float(WAYSIDE.size())) % WAYSIDE.size()
	sim.spawn_node(WAYSIDE[kind], Vector3(x, TerrainSampler.height_at(ws, x, z), z), mid)


## Makes the flora fit the ground it grows on (data/modules/gl_biomefit.json): no daisies on ice, snow-dusted pines in the
## frozen north, charred trunks on lava and ash, no pines in farmland. `remove` drops entries, `replace` moves a weight to another node.
static func _apply_look_rules(sim: Simulation, weights: Dictionary, look: String) -> void:
	if look == "": return
	var rules: Dictionary = sim.data.table("look_rules").get(look, {})
	if rules.is_empty(): return
	for rem in rules.get("remove", []): weights.erase(str(rem))
	var rep: Dictionary = rules.get("replace", {})
	for from in rep:
		if weights.has(from):
			var to := str(rep[from])
			weights[to] = float(weights.get(to, 0.0)) + float(weights[from])
			weights.erase(from)

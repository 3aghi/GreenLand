# STATUS: DONE
# PHASE: 3
# DEPENDS: sim/seabed.gd, sim/terrain_sampler.gd, sim/modules/dive_system.gd
# SPEC: Resource nodes on the sea floor (kelp forests, coral, pearl oysters, sunken chests). The habitat system skips water, so this module
#   scatters them itself: the sea floor is divided into CELL_M cells; for each player at/under water, every cell within RADIUS_M gets a
#   deterministic roll (world seed + cell) that decides whether it holds a node and which type fits its depth (SPECS). Spawned nodes carry
#   `uw_cell` so a cell is never filled twice (also across saves). Beyond KEEP_M from every player a node that was never touched is unloaded
#   (EVT_NODE_REMOVED); its cell regenerates identically when someone returns. Node y = seabed height + 0.1.
class_name SeabedNodesSystem
extends SimSystem

const CELL_M := 14.0
const RADIUS_M := 60.0
const KEEP_M := 130.0
const SCAN_TICKS := 40
const SPAWN_CHANCE := 0.42           # share of cells that hold anything
## type -> [min_depth, max_depth, weight]
const SPECS := {
	"seaweed_patch": [1.0, 7.0, 3.0],
	"kelp_forest": [3.0, 12.0, 3.0],
	"coral_cluster": [1.5, 9.0, 2.0],
	"pearl_oyster": [4.0, 16.0, 1.2],
	"sunken_chest": [7.0, 17.0, 0.35],
}

## Plants that stand in the shallows (def flag water_plant): type -> [min_depth, max_depth, weight, y_mode]  (y_mode 0 = on the surface, 1 = rooted on the floor)
const SHALLOW_SPECS := {
	"reed_patch": [0.2, 1.1, 3.0, 1],
	"moonbloom_plant": [0.4, 2.4, 1.0, 0],
}
const SHALLOW_CHANCE := 0.22

var _cleaned := false
var _cells: Dictionary = {}          # "map:cx:cz" -> node id
var _cache_nodes := -1

func tick(sim: Simulation, _dt: float) -> void:
	if sim.world.tick % SCAN_TICKS != 0: return
	_refresh_cells(sim)
	_remove_stranded(sim)
	var anchors: Array = []
	for pid in sim.world.players:
		var p: Dictionary = sim.world.players[pid]
		if not bool(p.get("online", true)): continue
		var pos: Vector3 = p["pos"]
		if DiveSystem.is_diving(p) or DiveSystem.water_nearby(sim.world.world_seed, pos.x, pos.z): anchors.append([pos, int(p.get("map_id", 1))])
	for a in anchors: _fill_around(sim, a[0], a[1])
	_unload_far(sim)

static func roll_shallow(world_seed: int, cx: int, cz: int) -> Dictionary:
	## Like roll_cell, for water plants in the shallows. Pure function of (seed, cell).
	var r := RandomNumberGenerator.new()
	r.seed = hash([world_seed, cx, cz, 104729])
	if r.randf() > SHALLOW_CHANCE: return {}
	var x := (float(cx) + r.randf_range(0.15, 0.85)) * CELL_M
	var z := (float(cz) + r.randf_range(0.15, 0.85)) * CELL_M
	if not TerrainSampler.is_water(world_seed, x, z): return {}
	var depth := Seabed.depth_at(world_seed, x, z)
	var weights := {}
	var total := 0.0
	for t in SHALLOW_SPECS:
		var s: Array = SHALLOW_SPECS[t]
		if depth >= float(s[0]) and depth <= float(s[1]):
			weights[t] = float(s[2])
			total += float(s[2])
	if total <= 0.0: return {}
	var pick := r.randf() * total
	for t in weights:
		pick -= float(weights[t])
		if pick <= 0.0:
			var y := 0.02 if int((SHALLOW_SPECS[t] as Array)[3]) == 0 else Seabed.height_at(world_seed, x, z)
			return {"type": t, "pos": Vector3(x, y, z)}
	return {}

static func roll_cell(world_seed: int, cx: int, cz: int) -> Dictionary:
	## {"type","pos"} for the cell, or {} when it stays empty. Pure function of (seed, cell).
	var h := hash([world_seed, cx, cz, 7919])
	var r := RandomNumberGenerator.new()
	r.seed = h
	if r.randf() > SPAWN_CHANCE: return {}
	var x := (float(cx) + r.randf_range(0.15, 0.85)) * CELL_M
	var z := (float(cz) + r.randf_range(0.15, 0.85)) * CELL_M
	if not TerrainSampler.is_water(world_seed, x, z): return {}
	var depth := Seabed.depth_at(world_seed, x, z)
	var weights := {}
	for t in SPECS:
		var s: Array = SPECS[t]
		if depth >= float(s[0]) and depth <= float(s[1]): weights[t] = float(s[2])
	if weights.is_empty(): return {}
	var total := 0.0
	for t in weights: total += float(weights[t])
	var pick := r.randf() * total
	for t in weights:
		pick -= float(weights[t])
		if pick <= 0.0: return {"type": t, "pos": Vector3(x, Seabed.height_at(world_seed, x, z) + 0.1, z)}
	return {}

func _remove_stranded(sim: Simulation) -> void:
	## Old saves / old generator: water plants standing on dry land are removed once.
	if _cleaned: return
	_cleaned = true
	var gone: Array = []
	for nid in sim.world.nodes:
		var n: Dictionary = sim.world.nodes[nid]
		if not bool(sim.data.get_def("resource_nodes", str(n.get("type", ""))).get("water_plant", false)): continue
		var np: Vector3 = n["pos"]
		if not TerrainSampler.is_water(sim.world.world_seed, np.x, np.z): gone.append(nid)
	for nid in gone:
		sim.world.nodes.erase(nid)
		sim.emit_event({"type": Ids.EVT_NODE_REMOVED, "node": nid})
	_cache_nodes = -1

func _key(mid: int, cx: int, cz: int) -> String:
	return "%d:%d:%d" % [mid, cx, cz]

func _refresh_cells(sim: Simulation) -> void:
	if _cache_nodes == sim.world.nodes.size() and not _cells.is_empty(): return
	_cells.clear()
	for nid in sim.world.nodes:
		var n: Dictionary = sim.world.nodes[nid]
		if n.has("uw_cell"): _cells[str(n["uw_cell"])] = str(nid)
	_cache_nodes = sim.world.nodes.size()

func _fill_around(sim: Simulation, pos: Vector3, mid: int) -> void:
	var c0 := Vector2i(floori(pos.x / CELL_M), floori(pos.z / CELL_M))
	var span := int(ceil(RADIUS_M / CELL_M))
	for dx in range(-span, span + 1):
		for dz in range(-span, span + 1):
			var cx := c0.x + dx
			var cz := c0.y + dz
			var key := _key(mid, cx, cz)
			if _cells.has(key): continue
			var cell_center := Vector2((float(cx) + 0.5) * CELL_M, (float(cz) + 0.5) * CELL_M)
			if cell_center.distance_to(Vector2(pos.x, pos.z)) > RADIUS_M: continue
			var skey := key + "s"
			if not _cells.has(skey):
				var sh := roll_shallow(sim.world.world_seed, cx, cz)
				if sh.is_empty():
					_cells[skey] = ""
				else:
					var sid := sim.spawn_node(str(sh["type"]), sh["pos"], mid)
					if not sid.is_empty():
						sim.world.nodes[sid]["uw_cell"] = skey
						_cells[skey] = sid
						_cache_nodes = sim.world.nodes.size()
			var spec := roll_cell(sim.world.world_seed, cx, cz)
			if spec.is_empty():
				_cells[key] = ""                      # remembered as empty for this session
				continue
			var nid := sim.spawn_node(str(spec["type"]), spec["pos"], mid)
			if nid.is_empty(): continue
			sim.world.nodes[nid]["uw_cell"] = key
			_cells[key] = nid
			_cache_nodes = sim.world.nodes.size()

func _unload_far(sim: Simulation) -> void:
	var gone: Array = []
	for nid in sim.world.nodes:
		var n: Dictionary = sim.world.nodes[nid]
		if not n.has("uw_cell") or not bool(n.get("alive", true)): continue          # a node that is respawning keeps its timer
		var np: Vector3 = n["pos"]
		var near := false
		for pid in sim.world.players:
			var pp: Vector3 = (sim.world.players[pid] as Dictionary)["pos"]
			if Vector2(pp.x - np.x, pp.z - np.z).length() <= KEEP_M: near = true; break
		if not near and int(n["hp"]) == int(n["max_hp"]): gone.append(nid)
	for nid in gone:
		var key := str((sim.world.nodes[nid] as Dictionary)["uw_cell"])
		sim.world.nodes.erase(nid)
		_cells.erase(key)
		sim.emit_event({"type": Ids.EVT_NODE_REMOVED, "node": nid})
	if not gone.is_empty(): _cache_nodes = sim.world.nodes.size()

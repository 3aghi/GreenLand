# STATUS: DONE
# SPEC: Walk-blocking for things the player builds or harvests (walls, stations, trees, boulders, ore veins),
#       shared by the host (MovementSystem) and client prediction (PlayerController) so they always agree.
class_name SolidObstacles
extends RefCounted

## Player-built pieces that stop walking. Radius in metres; doors, floors, roofs, beds, stairs and fields stay walkable.
const STRUCTURE_RADIUS := {
	"wood_wall": 0.95, "stone_wall": 0.95, "wall_wood": 0.95, "wall_stone": 0.95, "wall_royal": 0.95, "window_wood": 0.95, "fence": 0.7,
	"workbench": 0.8, "furnace": 0.8, "anvil": 0.5, "well": 0.7, "water_pump": 0.5, "storage_chest": 0.45, "mill": 1.1, "alchemy_table": 0.7,
	"aquarium": 0.8, "boss_altar": 1.2, "stone_fountain": 0.7, "flower_planter": 0.5, "garden_lantern_post": 0.2, "banner_pole": 0.2,
	"gl_animal_trough": 0.5, "gl_pet_house": 0.9, "production_basket": 0.35, "gl_cooking_pot": 0.45, "kitchen_range": 0.85, "rune_table": 0.8, "gl_trophy_stand": 0.4, "hearth_cornerstone": 0.7, "beacon": 0.6, "campfire": 0.35,
}

const SOLID_ROCKS := ["ember_crystal_node", "frostfang_ice_node", "star_shard_node", "origin_core_node", "prism_geode_node", "frost_salt_deposit", "sky_ore_vein"]

## Resource nodes that stop walking while they stand (a felled tree or mined-out rock no longer blocks).
static func node_radius(type_id: String) -> float:
	if type_id.ends_with("_tree"): return 0.45
	if type_id.ends_with("boulder"): return 0.9
	if type_id.ends_with("_vein") or type_id == "crystal_node" or type_id == "clay_bank": return 0.8
	if type_id == "coral_cluster": return 0.0                       # underwater: divers swim around it, it must not wall them in
	if type_id.ends_with("_cluster") or type_id.ends_with("_geode") or type_id in SOLID_ROCKS: return 0.8
	if type_id == "rune_stone" or type_id == "meteor_fragment": return 0.6
	if type_id == "beehive" or type_id == "gl_honey_hive": return 0.4
	return 0.0

const BROAD := 3.0
const CELL := 8.0
const MAX_SLOTS := 4
const REBUILD_MS := 2000

# Spatial hash of everything that can block walking. The old version scanned EVERY structure and node on each query
# (thousands of entries, 3-4 queries per move): it cost ~3 ms per AI step. A query now only looks at the 1-4 grid cells around the point.
# The grid is rebuilt when the dictionaries change size (or every 2 s as a safety net); entries are re-read live, so removed or
# dead things never block and alive-flag changes need no rebuild.
static var _slots: Array = []

static func _cell(v: float) -> int:
	return int(floorf(v / CELL))

static func _grid_for(structures: Dictionary, nodes: Dictionary) -> Dictionary:
	var now := Time.get_ticks_msec()
	for slot in _slots:
		if is_same(slot["s"], structures) and is_same(slot["n"], nodes):
			if int(slot["ns"]) != structures.size() or int(slot["nn"]) != nodes.size() or now - int(slot["ms"]) > REBUILD_MS \
					or str(slot["fs"]) != _first(structures) or str(slot["fn"]) != _first(nodes):
				_fill(slot, structures, nodes, now)
			return slot["grid"]
	var fresh := {"s": structures, "n": nodes}
	_fill(fresh, structures, nodes, now)
	_slots.push_front(fresh)
	if _slots.size() > MAX_SLOTS: _slots.pop_back()
	return fresh["grid"]

## Cheap fingerprint of the first entry (O(1)): catches "cleared and refilled to the same size" without scanning.
static func _first(d: Dictionary) -> String:
	for k in d:
		var v = d[k]
		return "%s|%s|%s" % [k, (v.get("pos", "") if v is Dictionary else ""), (v.get("type", v.get("building_id", "")) if v is Dictionary else "")]
	return ""

static func _fill(slot: Dictionary, structures: Dictionary, nodes: Dictionary, now: int) -> void:
	var grid := {}
	for sid in structures:
		var st: Dictionary = structures[sid]
		if float(STRUCTURE_RADIUS.get(str(st.get("building_id", st.get("type", ""))), 0.0)) <= 0.0 or st.has("vessel"): continue
		var p: Vector3 = st["pos"]
		var key := Vector2i(_cell(p.x), _cell(p.z))
		if not grid.has(key): grid[key] = []
		grid[key].append([0, sid])
	for nid in nodes:
		var n: Dictionary = nodes[nid]
		if node_radius(str(n.get("type", ""))) <= 0.0: continue
		var p: Vector3 = n["pos"]
		var key := Vector2i(_cell(p.x), _cell(p.z))
		if not grid.has(key): grid[key] = []
		grid[key].append([1, nid])
	slot["grid"] = grid
	slot["ns"] = structures.size()
	slot["nn"] = nodes.size()
	slot["fs"] = _first(structures)
	slot["fn"] = _first(nodes)
	slot["ms"] = now

static func blocked(structures: Dictionary, nodes: Dictionary, x: float, z: float, map_id: int = 1, radius: float = 0.3) -> bool:
	var grid := _grid_for(structures, nodes)
	for cx in range(_cell(x - BROAD), _cell(x + BROAD) + 1):
		for cz in range(_cell(z - BROAD), _cell(z + BROAD) + 1):
			var cell: Array = grid.get(Vector2i(cx, cz), [])
			for e in cell:
				if int(e[0]) == 0:
					var s: Dictionary = structures.get(e[1], {})
					if s.is_empty() or s.has("vessel"): continue
					var r: float = float(STRUCTURE_RADIUS.get(str(s.get("building_id", s.get("type", ""))), 0.0))
					if r <= 0.0: continue
					var p: Vector3 = s["pos"]
					var dx := x - p.x
					var dz := z - p.z
					var rr := r + radius
					if dx * dx + dz * dz < rr * rr: return true
				else:
					var n: Dictionary = nodes.get(e[1], {})
					if n.is_empty() or not bool(n.get("alive", true)): continue
					var r2 := node_radius(str(n.get("type", "")))
					if r2 <= 0.0: continue
					var p2: Vector3 = n["pos"]
					var dx2 := x - p2.x
					var dz2 := z - p2.z
					var rr2 := r2 + radius
					if dx2 * dx2 + dz2 * dz2 < rr2 * rr2: return true
	return false

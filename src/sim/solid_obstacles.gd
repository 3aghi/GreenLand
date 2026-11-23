# STATUS: DONE
# SPEC: Walk-blocking for things the player builds or harvests (walls, stations, trees, boulders, ore veins),
#       shared by the host (MovementSystem) and client prediction (PlayerController) so they always agree.
class_name SolidObstacles
extends RefCounted

## Player-built pieces that stop walking. Radius in metres; doors, floors, roofs, beds, stairs and fields stay walkable.
const STRUCTURE_RADIUS := {
	"wood_wall": 0.95, "stone_wall": 0.95, "wall_wood": 0.95, "wall_stone": 0.95, "wall_royal": 0.95, "window_wood": 0.95, "fence": 0.7,
	"workbench": 0.8, "furnace": 0.8, "anvil": 0.5, "well": 0.7, "water_pump": 0.5, "storage_chest": 0.45, "mill": 1.1, "alchemy_table": 0.7,
	"aquarium": 0.8, "gl_cooking_pot": 0.45, "kitchen_range": 0.85, "gl_trophy_stand": 0.4, "hearth_cornerstone": 0.7, "beacon": 0.6, "campfire": 0.35,
}

## Resource nodes that stop walking while they stand (a felled tree or mined-out rock no longer blocks).
static func node_radius(type_id: String) -> float:
	if type_id.ends_with("_tree"): return 0.45
	if type_id == "boulder": return 0.9
	if type_id.ends_with("_vein") or type_id == "crystal_node" or type_id == "clay_bank": return 0.8
	return 0.0

const BROAD := 3.0

static func blocked(structures: Dictionary, nodes: Dictionary, x: float, z: float, map_id: int = 1, radius: float = 0.3) -> bool:
	for sid in structures:
		var s: Dictionary = structures[sid]
		var r: float = float(STRUCTURE_RADIUS.get(str(s.get("building_id", s.get("type", ""))), 0.0))
		if r <= 0.0 or s.has("vessel"): continue
		var p: Vector3 = s["pos"]
		var dx := x - p.x
		if absf(dx) > BROAD: continue
		var dz := z - p.z
		var rr := r + radius
		if dx * dx + dz * dz < rr * rr: return true
	for nid in nodes:
		var n: Dictionary = nodes[nid]
		if not bool(n.get("alive", true)): continue
		var p: Vector3 = n["pos"]
		var dx := x - p.x
		if absf(dx) > BROAD: continue
		var r := node_radius(str(n.get("type", "")))
		if r <= 0.0: continue
		var dz := z - p.z
		var rr := r + radius
		if dx * dx + dz * dz < rr * rr: return true
	return false

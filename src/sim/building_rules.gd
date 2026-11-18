# STATUS: DONE
# PHASE: 1
# DEPENDS: sim/terrain_sampler.gd, sim/rules.gd
# SPEC: Shared pure placement validation and modular-piece snapping.
# API: static func can_place(world: WorldState, data: GameData, building_id: String, pos: Vector3, yaw: float) -> Dictionary; static func snap(...)
class_name BuildingRules
extends RefCounted

const GRID := 2.0
const MAX_SLOPE := 0.72

static func snap(world: WorldState, data: GameData, building_id: String, pos: Vector3, yaw: float) -> Dictionary:
	var def := data.get_def("buildings", building_id)
	var snapped := Vector3(roundf(pos.x / GRID) * GRID, pos.y, roundf(pos.z / GRID) * GRID)
	if bool(def.get("snap", false)):
		var quarter_turn := PI * 0.5
		yaw = roundf(yaw / quarter_turn) * quarter_turn
	snapped.y = TerrainSampler.height_at(world.world_seed, snapped.x, snapped.z)
	return {"pos": snapped, "yaw": yaw}

static func can_place(world: WorldState, data: GameData, building_id: String, pos: Vector3, _yaw: float) -> Dictionary:
	var def := data.get_def("buildings", building_id)
	if def.is_empty(): return {"ok": false, "error": "unknown_building"}
	var water := TerrainSampler.is_water(world.world_seed, pos.x, pos.z)
	if water and not bool(def.get("needs_shore", false)):
		return {"ok": false, "error": "water"}
	if bool(def.get("needs_shore", false)) and TerrainSampler.biome_at(world.world_seed, pos.x, pos.z) != "shore":
		return {"ok": false, "error": "needs_shore"}
	if TerrainSampler.slope_at(world.world_seed, pos.x, pos.z) > MAX_SLOPE:
		return {"ok": false, "error": "slope"}
	var radius := maxf(0.8, float(def.get("size", 1.0)) * 0.5)
	for nid in world.nodes:
		var node: Dictionary = world.nodes[nid]
		if bool(node.get("alive", true)) and _distance(pos, node.get("pos", Vector3.ZERO)) < radius + 0.9:
			return {"ok": false, "error": "blocked"}
	for sid in world.structures:
		var structure: Dictionary = world.structures[sid]
		var other_def := data.get_def("buildings", str(structure.get("building_id", structure.get("type", ""))))
		var other_radius := maxf(0.8, float(other_def.get("size", 1.0)) * 0.5)
		if _distance(pos, structure.get("pos", Vector3.ZERO)) < radius + other_radius:
			return {"ok": false, "error": "blocked"}
	return {"ok": true, "error": ""}

## On a vessel's deck: only overlap with other pieces matters (no water / slope / terrain rules).
static func can_place_on_deck(world: WorldState, data: GameData, building_id: String, pos: Vector3) -> Dictionary:
	var def := data.get_def("buildings", building_id)
	if def.is_empty(): return {"ok": false, "error": "unknown_building"}
	if bool(def.get("needs_shore", false)) or int(def.get("crop_plots", 0)) > 0 or bool(def.get("beacon", false)): return {"ok": false, "error": "not_on_deck"}
	var radius := maxf(0.8, float(def.get("size", 1.0)) * 0.5)
	for sid in world.structures:
		var other: Dictionary = world.structures[sid]
		if str(other.get("vessel", "")).is_empty(): continue      # only deck pieces collide with deck pieces
		var other_def := data.get_def("buildings", str(other.get("building_id", other.get("type", ""))))
		if _distance(pos, other.get("pos", Vector3.ZERO)) < radius + maxf(0.8, float(other_def.get("size", 1.0)) * 0.5):
			return {"ok": false, "error": "blocked"}
	return {"ok": true, "error": ""}

static func _distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

# STATUS: DONE
# PHASE: 9
# DEPENDS: sim/game_data.gd, sim/rules.gd
# SPEC: Pure geometry of vessels (boats, car, airship) shared by host and client prediction.
#   A vessel is a structure whose building def has a "vessel" block. Its deck is a disc of the hull radius;
#   anything standing on it (players, house pieces) is attached to it and travels with it.
class_name VesselDeck
extends RefCounted

const DECK_Y := 0.55
const DECK_SHRINK := 0.9      ## usable deck = hull radius * this

static func def_of(data: GameData, structure: Dictionary) -> Dictionary:
	return data.get_def("buildings", str(structure.get("building_id", structure.get("type", "")))).get("vessel", {})

static func is_vessel(data: GameData, structure: Dictionary) -> bool:
	var b := str(structure.get("building_id", structure.get("type", "")))
	return b.begins_with("vessel_") and not def_of(data, structure).is_empty()

## The vessel whose deck contains (x, z) and whose deck height is near y (so an airship does not carry people far below it).
static func vessel_at(structures: Dictionary, data: GameData, x: float, z: float, y: float = INF) -> Dictionary:
	for sid in structures:
		var st: Dictionary = structures[sid]
		if not str(st.get("building_id", st.get("type", ""))).begins_with("vessel_"): continue
		var vd := def_of(data, st)
		if vd.is_empty(): continue
		var pos: Vector3 = st.get("pos", Vector3.ZERO)
		var r := float(vd.get("radius", 2.0)) * DECK_SHRINK
		var dx := x - pos.x
		var dz := z - pos.z
		if dx * dx + dz * dz > r * r: continue
		if y != INF and absf(y - (pos.y + DECK_Y)) > 3.0: continue
		return st
	return {}

static func deck_y(vessel: Dictionary) -> float:
	return (vessel.get("pos", Vector3.ZERO) as Vector3).y + DECK_Y

## World position -> offset in the vessel's own frame, and back.
static func to_local(vessel: Dictionary, world_pos: Vector3) -> Vector3:
	var basis := Basis(Vector3.UP, float(vessel.get("yaw", 0.0)))
	return basis.inverse() * (world_pos - (vessel.get("pos", Vector3.ZERO) as Vector3))

static func to_world(vessel: Dictionary, local: Vector3) -> Vector3:
	return (vessel.get("pos", Vector3.ZERO) as Vector3) + Basis(Vector3.UP, float(vessel.get("yaw", 0.0))) * local

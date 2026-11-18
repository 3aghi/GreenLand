# STATUS: DONE
# PHASE: 9
# DEPENDS: data/landmark_colliders.json
# SPEC: Baked walk-blocking circles of landmark buildings/walls; MovementSystem refuses moves into them.
class_name LandmarkColliders
extends RefCounted
## Server-side walk-blocking circles of landmark buildings and walls, baked from LandmarkView by
## tools/bake/bake_colliders.gd into data/landmark_colliders.json. A walker slightly thinner than the
## client's (SERVER_RADIUS < client 0.4) is used so prediction never gets rejected at a wall edge.

const PATH := "res://data/landmark_colliders.json"
const SERVER_RADIUS := 0.3
const BROAD := 60.0     ## a landmark's circles all lie within this many metres of its first circle

static var _circles: Array = []     ## [Vector3(x, z, r)]
static var _loaded := false

static func _load() -> void:
	if _loaded: return
	_loaded = true
	if not FileAccess.file_exists(PATH): return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if typeof(parsed) != TYPE_DICTIONARY: return
	for id in parsed:
		for c in parsed[id]:
			_circles.append(Vector3(float(c[0]), float(c[1]), float(c[2])))

static func count() -> int:
	_load()
	return _circles.size()

## True when a walker of `radius` at (x, z) overlaps a building or wall.
static func blocked(x: float, z: float, radius: float = SERVER_RADIUS) -> bool:
	_load()
	for v in _circles:
		var dx := x - (v as Vector3).x
		if absf(dx) > 12.0: continue
		var dz := z - (v as Vector3).y
		var r := (v as Vector3).z + radius
		if dx * dx + dz * dz < r * r: return true
	return false

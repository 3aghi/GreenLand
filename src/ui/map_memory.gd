# STATUS: DONE
# SPEC: Client-side memory of the world map: which 32 m cells the player has explored (fog of war) and the pins the
#   player placed. Persisted in user://map_memory.json per (world seed, player id). Pure data, no nodes.
# API: touch(key, pos) -> bool changed; is_revealed(key, x, z); pins(key); add_pin(key, p); remove_pin_near(key, p, r);
#   flush(); revealed_copy(key)
class_name MapMemory
extends RefCounted

const CELL_M := 32.0
const REVEAL_M := 160.0
const PATH := "user://map_memory.json"
const MAX_PINS := 24

static var _data: Dictionary = {}     # key -> {"cells": Dictionary[Vector2i, true], "pins": Array[Vector2]}
static var _loaded := false
static var _dirty := false
static var path_override := ""

static func key_for(world_seed: int, player_id: String) -> String:
	return "%d_%s" % [world_seed, player_id]

static func _entry(key: String) -> Dictionary:
	_load()
	if not _data.has(key): _data[key] = {"cells": {}, "pins": []}
	return _data[key]

static func cell_of(x: float, z: float) -> Vector2i:
	return Vector2i(int(floor(x / CELL_M)), int(floor(z / CELL_M)))

## Reveals the cells around `pos`. Returns true when something new was revealed.
static func touch(key: String, pos: Vector3) -> bool:
	var cells: Dictionary = _entry(key)["cells"]
	var c := cell_of(pos.x, pos.z)
	var r := int(ceil(REVEAL_M / CELL_M))
	var changed := false
	for dx in range(-r, r + 1):
		for dz in range(-r, r + 1):
			if Vector2(dx, dz).length() * CELL_M > REVEAL_M + CELL_M * 0.5: continue
			var k := Vector2i(c.x + dx, c.y + dz)
			if not cells.has(k):
				cells[k] = true
				changed = true
	if changed: _dirty = true
	return changed

static func is_revealed(key: String, x: float, z: float) -> bool:
	return (_entry(key)["cells"] as Dictionary).has(cell_of(x, z))

static func revealed_copy(key: String) -> Dictionary:
	return (_entry(key)["cells"] as Dictionary).duplicate()

static func revealed_count(key: String) -> int:
	return (_entry(key)["cells"] as Dictionary).size()

static func pins(key: String) -> Array:
	return _entry(key)["pins"]

static func add_pin(key: String, p: Vector2) -> bool:
	var list: Array = _entry(key)["pins"]
	if list.size() >= MAX_PINS: return false
	list.append(p)
	_dirty = true
	return true

## Removes the pin closest to `p` within `radius` metres. Returns true if one was removed.
static func remove_pin_near(key: String, p: Vector2, radius: float) -> bool:
	var list: Array = _entry(key)["pins"]
	var best := -1
	var best_d := radius
	for i in list.size():
		var d := (list[i] as Vector2).distance_to(p)
		if d <= best_d:
			best_d = d
			best = i
	if best < 0: return false
	list.remove_at(best)
	_dirty = true
	return true

static func _path() -> String:
	return path_override if path_override != "" else PATH

static func flush() -> void:
	if not _dirty: return
	_dirty = false
	var out := {}
	for key in _data:
		var flat := PackedInt32Array()
		for c in (_data[key]["cells"] as Dictionary):
			flat.append(c.x)
			flat.append(c.y)
		var pin_list := []
		for p in _data[key]["pins"]: pin_list.append([p.x, p.y])
		out[key] = {"cells": Array(flat), "pins": pin_list}
	var f := FileAccess.open(_path(), FileAccess.WRITE)
	if f == null: return
	f.store_string(JSON.stringify(out))

static func _load() -> void:
	if _loaded: return
	_loaded = true
	if not FileAccess.file_exists(_path()): return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(_path()))
	if typeof(parsed) != TYPE_DICTIONARY: return
	for key in parsed:
		var e: Dictionary = parsed[key]
		var cells := {}
		var flat: Array = e.get("cells", [])
		for i in range(0, flat.size() - 1, 2): cells[Vector2i(int(flat[i]), int(flat[i + 1]))] = true
		var pin_list: Array = []
		for p in e.get("pins", []): pin_list.append(Vector2(float(p[0]), float(p[1])))
		_data[str(key)] = {"cells": cells, "pins": pin_list}

## Test helper: forget everything in memory (not the file).
static func reset_for_tests(file_path: String) -> void:
	_data = {}
	_loaded = false
	_dirty = false
	path_override = file_path

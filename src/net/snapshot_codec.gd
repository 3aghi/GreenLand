# STATUS: DONE
# PHASE: 4
# DEPENDS: sim/world_state.gd
# SPEC: Dictionary snapshot delta encoding with deletion lists, Vector3-safe var serialization and compression.
# API: static func encode_delta(prev: Dictionary, cur: Dictionary) -> PackedByteArray; static func apply_delta(base: Dictionary, delta: PackedByteArray) -> Dictionary
class_name SnapshotCodec
extends RefCounted

const VERSION := 1
const MAX_DECOMPRESSED := 32 * 1024 * 1024
const ENTITY_MAPS := ["players", "nodes", "structures", "creatures"]

static func encode_delta(prev: Dictionary, cur: Dictionary) -> PackedByteArray:
	var delta := {"version": VERSION, "set": {}, "maps": {}}
	for key in cur:
		if key in ENTITY_MAPS:
			var old_map: Dictionary = prev.get(key, {})
			var new_map: Dictionary = cur.get(key, {})
			var changed := {}
			var removed: Array[String] = []
			for entity_id in new_map:
				if not old_map.has(entity_id) or old_map[entity_id] != new_map[entity_id]: changed[str(entity_id)] = new_map[entity_id]
			for entity_id in old_map:
				if not new_map.has(entity_id): removed.append(str(entity_id))
			if not changed.is_empty() or not removed.is_empty(): delta["maps"][key] = {"set": changed, "remove": removed}
		elif not prev.has(key) or prev[key] != cur[key]:
			delta["set"][key] = cur[key]
	for key in prev:
		if not cur.has(key): delta["set"][key] = null
	return var_to_bytes(delta).compress(FileAccess.COMPRESSION_DEFLATE)

static func apply_delta(base: Dictionary, bytes: PackedByteArray) -> Dictionary:
	var raw := bytes.decompress_dynamic(MAX_DECOMPRESSED, FileAccess.COMPRESSION_DEFLATE)
	if raw.is_empty(): return base.duplicate(true)
	var decoded: Variant = bytes_to_var(raw)
	if not decoded is Dictionary or int(decoded.get("version", 0)) != VERSION: return base.duplicate(true)
	var result := base.duplicate(true)
	for key in decoded.get("set", {}):
		if decoded["set"][key] == null: result.erase(key)
		else: result[key] = decoded["set"][key]
	for map_name in decoded.get("maps", {}):
		var target: Dictionary = result.get(map_name, {}).duplicate(true)
		var change: Dictionary = decoded["maps"][map_name]
		for entity_id in change.get("remove", []): target.erase(str(entity_id))
		for entity_id in change.get("set", {}): target[entity_id] = change["set"][entity_id]
		result[map_name] = target
	return result

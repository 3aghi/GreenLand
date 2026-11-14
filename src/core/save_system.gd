# STATUS: DONE
# PHASE: 0
# DEPENDS: src/sim/world_state.gd
# SPEC: Save/load a world snapshot (Simulation.snapshot()) to user://saves/<slot>.gls using
#   var_to_str / str_to_var, which keep exact types (int vs float, Vector3). Never use JSON for
#   saves. Writes to a temp file first, then renames, so a crash never corrupts the old save.
class_name SaveSystem
extends RefCounted

const SAVE_DIR := "user://saves/"
const EXT := ".gls"
const FORMAT := 1

static func save_world(slot: String, snapshot: Dictionary) -> bool:
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	var path := SAVE_DIR + slot + EXT
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(var_to_str({"format": FORMAT, "snapshot": snapshot}))
	f.close()
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	return DirAccess.rename_absolute(tmp, path) == OK

static func load_world(slot: String) -> Dictionary:
	var path := SAVE_DIR + slot + EXT
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed = str_to_var(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	var snap = parsed.get("snapshot", {})
	if typeof(snap) != TYPE_DICTIONARY:
		return {}
	return snap

static func has_slot(slot: String) -> bool:
	return FileAccess.file_exists(SAVE_DIR + slot + EXT)

static func list_slots() -> Array:
	var out: Array = []
	var dir := DirAccess.open(SAVE_DIR)
	if dir == null:
		return out
	for f in dir.get_files():
		if f.ends_with(EXT):
			out.append(f.trim_suffix(EXT))
	out.sort()
	return out

static func delete_slot(slot: String) -> void:
	var path := SAVE_DIR + slot + EXT
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)

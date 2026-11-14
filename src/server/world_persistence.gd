# STATUS: DONE
# PHASE: 5
# DEPENDS: sim/world_state.gd
# SPEC: Atomic versioned world snapshot persistence under user://worlds/.
class_name WorldPersistence
extends RefCounted

const FORMAT := 1

static func save_world(world_name: String, snapshot: Dictionary) -> bool:
	var dir := "user://worlds"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var path := _path(world_name)
	var temp := path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null: return false
	file.store_string(var_to_str({"format": FORMAT, "snapshot": snapshot}))
	file.close()
	var backup := path + ".bak"
	var absolute_path := ProjectSettings.globalize_path(path)
	var absolute_temp := ProjectSettings.globalize_path(temp)
	var absolute_backup := ProjectSettings.globalize_path(backup)
	if FileAccess.file_exists(backup): DirAccess.remove_absolute(absolute_backup)
	if FileAccess.file_exists(path) and DirAccess.rename_absolute(absolute_path, absolute_backup) != OK: return false
	if DirAccess.rename_absolute(absolute_temp, absolute_path) != OK:
		if FileAccess.file_exists(backup): DirAccess.rename_absolute(absolute_backup, absolute_path)
		return false
	if FileAccess.file_exists(backup): DirAccess.remove_absolute(absolute_backup)
	return true

static func load_world(world_name: String) -> Dictionary:
	var path := _path(world_name)
	if not FileAccess.file_exists(path): return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null: return {}
	var parsed: Variant = str_to_var(file.get_as_text())
	file.close()
	if not parsed is Dictionary or int(parsed.get("format", 0)) != FORMAT: return {}
	var snapshot: Variant = parsed.get("snapshot", {})
	return snapshot if snapshot is Dictionary else {}

static func _path(world_name: String) -> String:
	var safe := world_name.strip_edges().to_lower().replace("..", "_").replace("/", "_").replace("\\", "_")
	if safe.is_empty(): safe = "world1"
	return "user://worlds/" + safe + ".gls"

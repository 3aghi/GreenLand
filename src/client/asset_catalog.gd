# STATUS: DONE
# PHASE: 1
# DEPENDS: client/placeholder_factory.gd
# SPEC: Maps content ids to imported visuals when assets/catalog.json defines a scene; otherwise uses original placeholders.
# API:
#   static func make_visual(kind: String, id: String) -> Node3D
class_name AssetCatalog
extends RefCounted

const CATALOG_PATH := "res://assets/catalog.json"
static var _catalog: Dictionary = {}
static var _loaded := false

static func make_visual(kind: String, id: String) -> Node3D:
	_load_catalog()
	var key := "%s.%s" % [kind, id]
	var entry: Variant = _catalog.get(key, _catalog.get(kind, {}))
	var path := ""
	if entry is String:
		path = entry
	elif entry is Dictionary:
		path = str(entry.get(id, entry.get("scene", "")))
	if not path.is_empty() and ResourceLoader.exists(path):
		var packed := load(path) as PackedScene
		if packed != null:
			var instance := packed.instantiate()
			if instance is Node3D:
				return instance as Node3D
			instance.free()
	return PlaceholderFactory.make(_placeholder_kind(kind), id)

static func reload() -> void:
	_loaded = false
	_catalog.clear()
	_load_catalog()

static func _load_catalog() -> void:
	if _loaded:
		return
	_loaded = true
	if not FileAccess.file_exists(CATALOG_PATH):
		return
	var file := FileAccess.open(CATALOG_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if parsed is Dictionary:
		_catalog = parsed

static func _placeholder_kind(kind: String) -> String:
	match kind:
		"resource", "resources", "node": return "node"
		"building", "buildings", "structure": return "structure"
		"character", "characters", "player": return "player"
		"creature", "creatures": return "creature"
		_: return kind

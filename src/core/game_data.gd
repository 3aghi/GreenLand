# STATUS: DONE
# PHASE: 0
# DEPENDS:
# SPEC: Loads every data/*.json table into memory. Pure data, no autoload, so tests and the
#   dedicated server can create their own instance. Numbers parsed from JSON are floats: always
#   wrap with int() when an integer is needed.
class_name GameData
extends RefCounted

const DATA_DIR := "res://data/"
# When adding a table: add it here, to tools/validate_data.py and to data/README.md.
const TABLES := [
	"items", "recipes", "resource_nodes", "creatures", "buildings",
	"biomes", "rarity", "skills", "loot_tables", "quests", "shops", "progression",
	"crops", "abilities", "pet_evolution",
	"maps", "realms", "world_contracts",
]

var tables: Dictionary = {}
var errors: Array = []

func load_all() -> bool:
	errors.clear()
	for t in TABLES:
		var parsed = _load_json("%s%s.json" % [DATA_DIR, t])
		if typeof(parsed) != TYPE_DICTIONARY:
			errors.append("Table '%s' is missing or is not a JSON object" % t)
			tables[t] = {}
		else:
			tables[t] = parsed
	_merge_modules()
	return errors.is_empty()

## Merges every data/modules/*.json file into the tables. A module file is {"items": {id: def}, "recipes": {...}, ...}.
## Ids must be new (a duplicate id is an error). This lets parallel authors add content without editing shared files.
func _merge_modules() -> void:
	var dir := DirAccess.open(DATA_DIR + "modules")
	if dir == null: return
	var files := Array(dir.get_files())
	files.sort()
	for file_name in files:
		if not str(file_name).ends_with(".json"): continue
		var parsed = _load_json("%smodules/%s" % [DATA_DIR, file_name])
		if typeof(parsed) != TYPE_DICTIONARY:
			errors.append("Module '%s' is not a JSON object" % file_name)
			continue
		for table_name in parsed:
			if typeof(parsed[table_name]) != TYPE_DICTIONARY: continue
			if not tables.has(table_name): tables[table_name] = {}
			for id in parsed[table_name]:
				if tables[table_name].has(id):
					errors.append("Module '%s': duplicate id '%s.%s'" % [file_name, table_name, id])
				else:
					tables[table_name][id] = parsed[table_name][id]

func table(table_name: String) -> Dictionary:
	return tables.get(table_name, {})

func get_def(table_name: String, id: String) -> Dictionary:
	return table(table_name).get(id, {})

func has_def(table_name: String, id: String) -> bool:
	return table(table_name).has(id)

func _load_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	return JSON.parse_string(f.get_as_text())

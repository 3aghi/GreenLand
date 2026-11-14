# STATUS: DONE
# PHASE: 1
# DEPENDS:
# SPEC: Persistent typed user settings in user://settings.cfg.
# API: static func get_value(section: String, key: String, default: Variant) -> Variant; static func set_value(section: String, key: String, value: Variant) -> void
class_name SettingsStore
extends RefCounted

const PATH := "user://settings.cfg"
static var _config: ConfigFile
static var _loaded := false

static func get_value(section: String, key: String, default: Variant) -> Variant:
	_load()
	var value: Variant = _config.get_value(section, key, default)
	if typeof(default) == TYPE_FLOAT and typeof(value) == TYPE_INT: return float(value)
	if typeof(default) == TYPE_INT and typeof(value) == TYPE_FLOAT: return int(value)
	if typeof(value) != typeof(default) and default != null: return default
	return value

static func set_value(section: String, key: String, value: Variant) -> void:
	_load()
	_config.set_value(section, key, value)
	var err := _config.save(PATH)
	if err != OK: push_warning("Settings save failed: %s" % error_string(err))

static func reset() -> void:
	_config = ConfigFile.new()
	_loaded = true
	_config.save(PATH)

static func _load() -> void:
	if _loaded: return
	_loaded = true
	_config = ConfigFile.new()
	var err := _config.load(PATH)
	if err != OK and err != ERR_FILE_NOT_FOUND:
		push_warning("Settings load failed: %s" % error_string(err))

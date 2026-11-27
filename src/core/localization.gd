# STATUS: DONE
# PHASE: 1
# DEPENDS: core/game_data.gd
# SPEC: Loads localized JSON strings (Persian default), formats placeholders and optionally Persian digits.
# API:
#   static func set_language(lang: String) -> void
#   static func tr_key(key: String, args: Array = []) -> String
#   static func fmt_number(n: float) -> String
class_name Localization
extends RefCounted

static var language := "fa"
static var persian_digits := true
static var _strings: Dictionary = {}
static var _loaded_lang := ""

static func set_language(lang: String) -> void:
	language = "en" if lang.to_lower().begins_with("en") else "fa"
	persian_digits = language == "fa"          # Persian digits only in the Persian UI; the English UI is fully English
	_loaded_lang = ""
	_load_strings()

static func tr_key(key: String, args: Array = []) -> String:
	_load_strings()
	var result := str(_strings.get(key, key))
	for i in args.size():
		result = result.replace("{%d}" % i, str(args[i]))
	return result

static func fmt_number(n: float) -> String:
	var value := str(int(n)) if is_equal_approx(n, roundf(n)) else ("%.2f" % n).trim_suffix("0").trim_suffix(".")
	if persian_digits:
		var western := "0123456789"
		for i in 10:
			value = value.replace(western.substr(i, 1), String.chr(0x06F0 + i))
	return value

static func join_rtl(parts: Array, separator: String = " ") -> String:
	var values: PackedStringArray = []
	for part in parts:
		values.append(str(part))
	return separator.join(values)

static func _load_strings() -> void:
	if _loaded_lang == language:
		return
	_loaded_lang = language
	_strings.clear()
	var path := "res://data/localization/%s.json" % language
	if not FileAccess.file_exists(path):
		path = "res://data/localization/en.json"
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if parsed is Dictionary:
		_strings = parsed
	# Module strings: data/localization/modules/<name>.<lang>.json (flat key -> text), added if the key is new.
	var mdir := DirAccess.open("res://data/localization/modules")
	if mdir != null:
		for file_name in mdir.get_files():
			if not str(file_name).ends_with(".%s.json" % language): continue
			var mf := FileAccess.open("res://data/localization/modules/%s" % file_name, FileAccess.READ)
			if mf == null: continue
			var extra: Variant = JSON.parse_string(mf.get_as_text())
			if extra is Dictionary:
				for k in extra:
					if not _strings.has(k): _strings[k] = extra[k]

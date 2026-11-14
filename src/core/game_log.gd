# STATUS: DONE
# PHASE: 1
# DEPENDS:
# SPEC: Levelled logger with a 200-line in-memory ring buffer for debug overlays and crash reports.
# API: static info(msg), warn(msg), error(msg), entries() -> Array[String], clear() -> void
class_name GameLog
extends RefCounted

const MAX_ENTRIES := 200
static var _entries: Array[String] = []

static func info(msg: String) -> void:
	_write("INFO", msg)

static func warn(msg: String) -> void:
	_write("WARN", msg)

static func error(msg: String) -> void:
	_write("ERROR", msg)

static func entries() -> Array[String]:
	return _entries.duplicate()

static func clear() -> void:
	_entries.clear()

static func _write(level: String, msg: String) -> void:
	var line := "[%s] %s" % [level, msg]
	_entries.append(line)
	while _entries.size() > MAX_ENTRIES:
		_entries.pop_front()
	match level:
		"ERROR": printerr(line)
		"WARN": print("WARNING: " + line)
		_: print(line)

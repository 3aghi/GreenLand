# STATUS: DONE
# PHASE: 1
# DEPENDS:
# SPEC: Safe platform helpers for Android and desktop fallback.
# API: static func performance_tier() -> int; static func local_ip() -> String
class_name PlatformUtils
extends RefCounted

static func performance_tier() -> int:
	var cores := OS.get_processor_count()
	var memory_mb := int(OS.get_memory_info().get("physical", 0) / 1048576)
	if OS.has_feature("mobile"):
		if cores <= 4 or (memory_mb > 0 and memory_mb < 3500): return 0
		if cores <= 8 or (memory_mb > 0 and memory_mb < 6500): return 1
		return 2
	return 2 if cores >= 8 else 1

static func local_ip() -> String:
	var addresses := IP.get_local_addresses()
	for address in addresses:
		var value := str(address)
		if value.contains(":") or value.begins_with("127.") or value.begins_with("169.254."):
			continue
		return value
	return ""

static func apply_mobile_defaults() -> void:
	if OS.has_feature("mobile"):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		if OS.has_feature("android"):
			DisplayServer.screen_set_keep_on(true)

static func safe_area_insets() -> Rect2i:
	var size := DisplayServer.window_get_size()
	if not OS.has_feature("mobile"):
		return Rect2i(Vector2i.ZERO, size)
	var usable := DisplayServer.get_display_safe_area()
	return Rect2i(usable.position, usable.size)

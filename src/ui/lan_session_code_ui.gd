# STATUS: DONE
# PHASE: 7
## Small in-world LAN join-code panel shown only to the map host.
class_name LanSessionCodeUI
extends PanelContainer

var code_label: Label
var _code := ""

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 120
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 0.0
	anchor_bottom = 0.0
	offset_left = -190.0
	offset_right = 190.0
	offset_top = 10.0
	offset_bottom = 104.0
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.025, 0.08, 0.12, 0.9)
	style.border_color = Color(0.25, 0.78, 0.72, 0.95)
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 7
	style.content_margin_bottom = 7
	add_theme_stylebox_override("panel", style)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	add_child(column)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	column.add_child(row)
	var title := Label.new()
	title.text = Localization.tr_key("lan.map_code")
	title.add_theme_color_override("font_color", Color("#9fffe2"))
	row.add_child(title)
	code_label = Label.new()
	code_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	code_label.text = _code
	row.add_child(code_label)
	var copy := Button.new()
	copy.text = Localization.tr_key("lan.copy")
	copy.pressed.connect(_copy_code)
	row.add_child(copy)
	var hint := Label.new()
	hint.text = Localization.tr_key("lan.same_wifi")
	hint.add_theme_font_size_override("font_size", 11)
	hint.add_theme_color_override("font_color", Color("#b9d8d5"))
	column.add_child(hint)

func configure(code: String) -> void:
	_code = code.strip_edges()
	if code_label != null:
		code_label.text = _code if not _code.is_empty() else "No Wi-Fi IP"

func _copy_code() -> void:
	if not _code.is_empty():
		DisplayServer.clipboard_set(_code)

static func format_join_code(address: String, port: int) -> String:
	return "GL1|%s|%d" % [address.strip_edges(), clampi(port, 1024, 65535)]

static func parse_join_code(raw_code: String) -> Dictionary:
	var value := raw_code.strip_edges()
	if value.is_empty():
		return {"ok": false}
	var address := ""
	var port := 47778
	if value.begins_with("GL1|"):
		var code_parts := value.split("|", false)
		if code_parts.size() != 3 or not code_parts[2].is_valid_int():
			return {"ok": false}
		address = code_parts[1].strip_edges()
		port = int(code_parts[2])
	elif value.count(":") == 1:
		var address_parts := value.split(":", false)
		if address_parts.size() != 2 or not address_parts[1].is_valid_int():
			return {"ok": false}
		address = address_parts[0].strip_edges()
		port = int(address_parts[1])
	else:
		address = value
	if not address.is_valid_ip_address() or port < 1024 or port > 65535:
		return {"ok": false}
	return {"ok": true, "ip": address, "port": port}

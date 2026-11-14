# STATUS: DONE
# PHASE: 1
# DEPENDS:
# SPEC: Builds a consistent touch-friendly dark UI theme without external assets.
class_name UIThemeBuilder
extends RefCounted

static func build() -> Theme:
	var theme := Theme.new()
	var default_font: Font = null
	var font_file := FontFile.new()
	var font_error := font_file.load_dynamic_font("res://assets/fonts/NotoSansArabicUI-Regular.ttf")
	if font_error == OK:
		default_font = font_file
	if default_font != null:
		theme.default_font = default_font
		theme.default_font_size = 16
	else:
		push_warning("Persian font could not be loaded; using the engine fallback font.")
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("#263442")
	normal.set_corner_radius_all(11)
	normal.border_width_left = 1
	normal.border_width_top = 1
	normal.border_width_right = 1
	normal.border_width_bottom = 1
	normal.border_color = Color("#6C9A9A")
	normal.shadow_color = Color(0, 0, 0, 0.28)
	normal.shadow_size = 3
	normal.content_margin_left = 12
	normal.content_margin_right = 12
	normal.content_margin_top = 8
	normal.content_margin_bottom = 8
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color("#355767")
	hover.border_color = Color("#9BD8C9")
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color("#172F35")
	pressed.border_color = Color("#E6C56E")	
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color("#14262E", 0.94)
	panel.set_corner_radius_all(14)
	panel.border_width_left = 1
	panel.border_width_top = 1
	panel.border_width_right = 1
	panel.border_width_bottom = 1
	panel.border_color = Color("#527D7D", 0.92)
	panel.shadow_color = Color(0, 0, 0, 0.32)
	panel.shadow_size = 5
	panel.content_margin_left = 12
	panel.content_margin_right = 12
	panel.content_margin_top = 10
	panel.content_margin_bottom = 10
	theme.set_stylebox("panel", "Panel", panel)
	theme.set_stylebox("panel", "PanelContainer", panel)
	for type_name in ["Button", "OptionButton"]:
		theme.set_stylebox("normal", type_name, normal)
		theme.set_stylebox("hover", type_name, hover)
		theme.set_stylebox("pressed", type_name, pressed)
		theme.set_color("font_color", type_name, Color("#F4F7FA"))
		theme.set_font_size("font_size", type_name, 16)
		theme.set_color("font_hover_color", type_name, Color.WHITE)
		theme.set_color("font_pressed_color", type_name, Color("#FFE6A1"))
		theme.set_color("font_disabled_color", type_name, Color("#9AA6AE"))
	return theme

static func apply(root: Control) -> void:
	if root != null: root.theme = build()

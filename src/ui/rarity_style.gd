# STATUS: DONE
# PHASE: 1
# DEPENDS: core/game_data.gd
# SPEC: Shared rarity colours and style helpers.
# API: static func color_of(data: GameData, rarity_id: String) -> Color
class_name RarityStyle
extends RefCounted

static func color_of(data: GameData, rarity_id: String) -> Color:
	var def := data.get_def("rarity", rarity_id) if data != null else {}
	return Color.from_string(str(def.get("color", "#9AA3AD")), Color.GRAY)

static func panel_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.09, 0.12, 0.94)
	style.border_color = color
	style.set_border_width_all(2)
	style.set_corner_radius_all(7)
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	return style

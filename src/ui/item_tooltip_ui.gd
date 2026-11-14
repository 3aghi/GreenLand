# STATUS: DONE
# PHASE: 1
# DEPENDS: ui/rarity_style.gd
# SPEC: Compact item tooltip with localized name, rarity and item stats.
class_name ItemTooltipUI
extends Control

var data: GameData
var item_id := ""
var title_label: Label
var body_label: Label
var rarity_label: Label

func _ready() -> void:
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(panel)
	var column := VBoxContainer.new()
	panel.add_child(column)
	title_label = Label.new()
	column.add_child(title_label)
	rarity_label = Label.new()
	column.add_child(rarity_label)
	body_label = Label.new()
	body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(body_label)
	hide()

func show_item(p_data: GameData, value: String) -> void:
	data = p_data
	item_id = value
	var def := data.get_def("items", item_id)
	if def.is_empty(): hide(); return
	var rarity := str(def.get("rarity", "common"))
	var color := RarityStyle.color_of(data, rarity)
	title_label.text = Localization.tr_key(str(def.get("name_key", item_id)))
	rarity_label.text = Localization.tr_key(str(data.get_def("rarity", rarity).get("name_key", rarity)))
	rarity_label.add_theme_color_override("font_color", color)
	var stats: Array[String] = []
	for stat in ["food", "water", "heal", "light_radius", "damage", "defense"]:
		if def.has(stat): stats.append("%s: %s" % [stat, str(def[stat])])
	body_label.text = "\n".join(stats)
	show()

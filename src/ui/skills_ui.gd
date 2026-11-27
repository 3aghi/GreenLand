# STATUS: DONE
# PHASE: 7
# DEPENDS: ui/action_buttons_ui.gd, data/abilities.json
# SPEC: Panel listing every ability with its unlock level; the player binds unlocked abilities to HUD
#   skill buttons A and B (stored in ActionButtonsUI.slots). Opened with EventBus.ui_panel_requested("skills").
class_name SkillsUI
extends Control

var client: GameClient

var _grid: GridContainer

func _ready() -> void:
	var magic_btn := Button.new()
	magic_btn.text = Localization.tr_key("skills.draw_magic")
	magic_btn.pressed.connect(func(): EventBus.ui_panel_requested.emit("magic_draw"))
	add_child(magic_btn)

	var parts := PanelKit.scaffold(self, Localization.tr_key("ui.skills"), 1)
	_grid = parts[1]
	(parts[0] as VBoxContainer).add_child(PanelKit.close_button(self))

func bind(p_client: GameClient) -> void:
	client = p_client
	refresh()

func refresh() -> void:
	if _grid == null or client == null: return
	PanelKit.clear(_grid)
	var me: Dictionary = client.mirror.players.get(client.player_id, {})
	var level := int(me.get("level", 1))
	for id in Game.data.table("abilities"):
		var def: Dictionary = Game.data.get_def("abilities", str(id))
		var unlock := int(def.get("unlock_level", 1))
		var open := level >= unlock
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", RarityStyle.panel_style(Color(0.6, 0.45, 0.95) if open else Color(0.3, 0.3, 0.36)))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		card.add_child(row)
		var tile := ItemTile.make(str(def.get("icon", "burst")), Localization.tr_key(str(def.get("name_key", ""))), Color(1, 0.95, 0.7), Color(0.6, 0.45, 0.95), "" if open else Localization.tr_key("ui.lv_short") % unlock)
		tile.custom_minimum_size = Vector2(100, 98)
		tile.dimmed = not open
		row.add_child(tile)
		var desc := Label.new()
		desc.text = Localization.tr_key(str(def.get("desc_key", ""))) + "\n%ds" % int(def.get("cooldown_s", 0))
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		desc.custom_minimum_size = Vector2(100, 0)
		desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		desc.modulate = Color(1, 1, 1, 1.0 if open else 0.5)
		row.add_child(desc)
		var buttons := VBoxContainer.new()
		row.add_child(buttons)
		for k in 2:
			var button := Button.new()
			button.text = "A" if k == 0 else "B"
			button.custom_minimum_size = Vector2(52, 44)
			button.disabled = not open
			button.toggle_mode = true
			button.button_pressed = str(ActionButtonsUI.slots[k]) == str(id)
			button.pressed.connect(_bind_slot.bind(k, str(id)))
			buttons.add_child(button)
		_grid.add_child(card)

func _bind_slot(index: int, ability_id: String) -> void:
	ActionButtonsUI.slots[index] = ability_id
	var hud := get_tree().get_first_node_in_group("hud_action_buttons")
	if hud != null and hud.has_method("on_slots_changed"): hud.on_slots_changed()
	refresh()

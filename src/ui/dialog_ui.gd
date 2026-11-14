# STATUS: DONE
# PHASE: 2
# DEPENDS:
# SPEC: Reusable localized NPC dialog panel with optional response actions.
class_name DialogUI
extends Control

signal response_selected(response_id: String)
var title_label: Label
var body_label: Label
var responses: VBoxContainer

func _ready() -> void:
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.position = Vector2(-220, -170)
	panel.custom_minimum_size = Vector2(440, 340)
	add_child(panel)
	var column := VBoxContainer.new()
	panel.add_child(column)
	title_label = Label.new()
	column.add_child(title_label)
	body_label = Label.new()
	body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(body_label)
	responses = VBoxContainer.new()
	column.add_child(responses)
	var close := Button.new()
	close.text = Localization.tr_key("ui.close")
	close.pressed.connect(hide)
	column.add_child(close)

func set_dialog(title_key: String, body_key: String, options: Array = []) -> void:
	title_label.text = Localization.tr_key(title_key)
	body_label.text = Localization.tr_key(body_key)
	for child in responses.get_children(): child.queue_free()
	for option in options:
		var response_id := str(option.get("id", ""))
		var button := Button.new()
		button.text = Localization.tr_key(str(option.get("text_key", response_id)))
		button.pressed.connect(_select_response.bind(response_id))
		responses.add_child(button)
	show()

func _select_response(response_id: String) -> void:
	response_selected.emit(response_id)

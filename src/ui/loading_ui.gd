# STATUS: DONE
# PHASE: 1
# DEPENDS:
# SPEC: Reusable loading screen with progress, status and rotating localized tips.
class_name LoadingUI
extends Control

var progress_bar: ProgressBar
var status_label: Label
var tip_label: Label
var _tips := ["loading.tip.explore", "loading.tip.gather", "loading.tip.shelter"]
var _tip_index := 0

func _ready() -> void:
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(280, 120)
	center.add_child(column)
	status_label = Label.new()
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.text = Localization.tr_key("loading.preparing")
	column.add_child(status_label)
	progress_bar = ProgressBar.new()
	progress_bar.min_value = 0
	progress_bar.max_value = 100
	progress_bar.show_percentage = true
	column.add_child(progress_bar)
	tip_label = Label.new()
	tip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(tip_label)
	_refresh_tip()

func set_progress(value: float, message_key: String = "loading.preparing") -> void:
	if progress_bar != null: progress_bar.value = clampf(value, 0.0, 100.0)
	if status_label != null: status_label.text = Localization.tr_key(message_key)

func next_tip() -> void:
	_tip_index = (_tip_index + 1) % _tips.size()
	_refresh_tip()

func _refresh_tip() -> void:
	if tip_label != null: tip_label.text = Localization.tr_key(_tips[_tip_index])

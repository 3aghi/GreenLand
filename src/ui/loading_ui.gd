# STATUS: DONE
# PHASE: 9
# DEPENDS: ui/lobby_backdrop.gd, ui/lobby_palette.gd
# SPEC: Loading / connecting screen over the lobby artwork: game title, glass card with a glowing progress bar,
#   status text and rotating localized tips. Opaque, so the world can finish building behind it.
class_name LoadingUI
extends Control

var progress_bar: ProgressBar
var status_label: Label
var tip_label: Label
var _spark: Label
var _tips := ["loading.tip.explore", "loading.tip.gather", "loading.tip.shelter"]
var _tip_index := 0
var _t := 0.0
var _tip_timer := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = LobbyPalette.build_theme()
	var backdrop := LobbyBackdrop.new(0.12)
	add_child(backdrop)
	var title := Label.new()
	title.text = Localization.tr_key("ui.game_title")
	title.add_theme_font_size_override("font_size", 54)
	title.add_theme_color_override("font_color", LobbyPalette.GOLD)
	title.add_theme_color_override("font_outline_color", Color(0.25, 0.12, 0.0, 0.95))
	title.add_theme_constant_override("outline_size", 10)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.anchor_left = 0.0
	title.anchor_right = 1.0
	title.offset_top = 36
	title.offset_bottom = 110
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(title)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.offset_top = 150
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(520, 0)
	center.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	card.add_child(column)
	_spark = Label.new()
	_spark.text = "✦"
	_spark.add_theme_font_size_override("font_size", 30)
	_spark.add_theme_color_override("font_color", LobbyPalette.CRYSTAL)
	_spark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_spark)
	status_label = Label.new()
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.add_theme_font_size_override("font_size", 20)
	status_label.text = Localization.tr_key("loading.preparing")
	column.add_child(status_label)
	progress_bar = ProgressBar.new()
	progress_bar.min_value = 0
	progress_bar.max_value = 100
	progress_bar.show_percentage = false
	progress_bar.custom_minimum_size = Vector2(0, 22)
	column.add_child(progress_bar)
	tip_label = Label.new()
	tip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip_label.add_theme_color_override("font_color", Color(0.85, 0.93, 1.0))
	tip_label.custom_minimum_size = Vector2(480, 0)
	column.add_child(tip_label)
	_refresh_tip()

func _process(delta: float) -> void:
	_t += delta
	_tip_timer += delta
	if _spark != null:
		_spark.modulate.a = 0.55 + 0.45 * sin(_t * 3.0)
		_spark.rotation = _t * 0.6
		_spark.pivot_offset = _spark.size * 0.5
	if _tip_timer >= 4.5:
		_tip_timer = 0.0
		next_tip()

func set_progress(value: float, message_key: String = "loading.preparing") -> void:
	if progress_bar != null: progress_bar.value = clampf(value, 0.0, 100.0)
	if status_label != null: status_label.text = Localization.tr_key(message_key)

func next_tip() -> void:
	_tip_index = (_tip_index + 1) % _tips.size()
	_refresh_tip()

func _refresh_tip() -> void:
	if tip_label != null: tip_label.text = Localization.tr_key(_tips[_tip_index])

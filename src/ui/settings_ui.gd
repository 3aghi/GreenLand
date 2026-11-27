# STATUS: DONE
# PHASE: 1
# DEPENDS:
# SPEC: Settings panel for language, audio, graphics, camera sensitivity and handedness.
class_name SettingsUI
extends Control

func _ready() -> void:
	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(column)
	_add_heading(column, "settings.title")
	var language := OptionButton.new()
	language.add_item("فارسی", 0)           # each language is named in itself
	language.add_item("English", 1)
	language.select(0 if str(SettingsStore.get_value("general", "language", "fa")) == "fa" else 1)
	language.item_selected.connect(func(index: int):
		var lang := "fa" if index == 0 else "en"
		SettingsStore.set_value("general", "language", lang)
		Localization.set_language(lang)
		EventBus.language_changed.emit()
	)
	column.add_child(language)
	_add_slider(column, "settings.music", "audio", "music", 1.0)
	_add_slider(column, "settings.sfx", "audio", "sfx", 1.0)
	_add_slider(column, "settings.camera", "controls", "camera_sensitivity", 1.0)
	var graphics := OptionButton.new()
	for quality in ["low", "medium", "high"]: graphics.add_item(Localization.tr_key("settings." + quality))
	graphics.select(int(SettingsStore.get_value("graphics", "quality_index", PlatformUtils.performance_tier())))
	graphics.item_selected.connect(func(index: int):
		SettingsStore.set_value("graphics", "quality_index", index)
		SettingsStore.set_value("graphics", "quality", ["low", "medium", "high"][index])
	)
	column.add_child(graphics)
	var left := CheckBox.new()
	left.text = Localization.tr_key("settings.left_handed")
	left.button_pressed = bool(SettingsStore.get_value("controls", "left_handed", false))
	left.toggled.connect(func(value: bool): SettingsStore.set_value("controls", "left_handed", value))
	column.add_child(left)
	var close := Button.new()
	close.text = Localization.tr_key("ui.close")
	close.pressed.connect(queue_free)
	column.add_child(close)

func _add_heading(parent: VBoxContainer, key: String) -> void:
	var label := Label.new()
	label.text = Localization.tr_key(key)
	label.add_theme_font_size_override("font_size", 22)
	parent.add_child(label)

func _add_slider(parent: VBoxContainer, key: String, section: String, setting: String, fallback: float) -> void:
	var label := Label.new()
	label.text = Localization.tr_key(key)
	parent.add_child(label)
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = float(SettingsStore.get_value(section, setting, fallback))
	slider.value_changed.connect(func(value: float): SettingsStore.set_value(section, setting, value))
	parent.add_child(slider)

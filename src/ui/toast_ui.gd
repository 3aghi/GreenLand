# STATUS: DONE
# PHASE: 1
# DEPENDS:
# SPEC: Short-lived localized toast notifications driven by EventBus.
class_name ToastUI
extends Control

class ToastGlyph extends Control:
	var kind := ""
	var tint := Color.WHITE
	func _draw() -> void:
		if not kind.is_empty(): UiIcons.draw(self, kind, size * 0.5, minf(size.x, size.y) * 0.42, tint)

var label: Label
var icon_view: ToastGlyph
var _remaining := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	label = Label.new()
	label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	label.position = Vector2(-155, 40)
	label.custom_minimum_size = Vector2(330, 48)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", Color.WHITE)
	label.add_theme_color_override("font_shadow_color", Color.BLACK)
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)
	add_child(label)
	icon_view = ToastGlyph.new()
	icon_view.position = Vector2(-205, 43)
	icon_view.custom_minimum_size = Vector2(42, 42)
	icon_view.size = icon_view.custom_minimum_size
	add_child(icon_view)
	icon_view.hide()
	label.hide()
	EventBus.toast_requested.connect(_on_toast)

func _on_toast(text_key: String, args: Array) -> void:
	var format_args := args.duplicate()
	if text_key == "ui.gathered_item" and args.size() >= 3:
		icon_view.kind = str(args[2])
		icon_view.tint = Color("#F4D68B")
		icon_view.show()
		format_args = [args[0], args[1]]
	else:
		icon_view.hide()
	label.text = Localization.tr_key(text_key, format_args)
	label.show()
	label.modulate.a = 1.0
	icon_view.modulate.a = 1.0
	_remaining = 2.5

func _process(delta: float) -> void:
	if _remaining <= 0.0: return
	_remaining -= delta
	if _remaining < 0.45:
		label.modulate.a = clampf(_remaining / 0.45, 0.0, 1.0)
		icon_view.modulate.a = label.modulate.a
	if _remaining <= 0.0:
		label.hide()
		icon_view.hide()

func _exit_tree() -> void:
	if EventBus.toast_requested.is_connected(_on_toast): EventBus.toast_requested.disconnect(_on_toast)

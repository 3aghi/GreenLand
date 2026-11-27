# STATUS: DONE
# PHASE: 9
# DEPENDS: ui/ui_kit.gd
# SPEC: Photo mode: hides every other HUD control, shows a shutter and a close button. The shutter saves the screen as
#   a PNG in user://photos/ (one frame without any UI) and shows a short "saved" note.
class_name PhotoModeUI
extends Control

signal closed

var _hidden: Array = []
var _shutter: Button
var _close: Button
var _note: Label

static func photo_path(stamp: Dictionary) -> String:
	return "user://photos/greenland_%04d%02d%02d_%02d%02d%02d.png" % [int(stamp.get("year", 0)), int(stamp.get("month", 0)),
		int(stamp.get("day", 0)), int(stamp.get("hour", 0)), int(stamp.get("minute", 0)), int(stamp.get("second", 0))]

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_shutter = _make_button("📷", Vector2(1.0, 0.5), Vector2(-70.0, 0.0), 84.0)
	_shutter.pressed.connect(_take)
	_close = _make_button("✕", Vector2(1.0, 0.0), Vector2(-60.0, 50.0), 60.0)
	_close.pressed.connect(close)
	_note = UiKit.make_label("", 18, Color.WHITE, 4)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiKit.place(_note, Vector2(0.5, 1.0), Vector2(0.0, -40.0), Vector2(520.0, 30.0))
	add_child(_note)

func _make_button(text: String, anchor: Vector2, offset: Vector2, size: float) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", int(size * 0.42))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.08, 0.1, 0.65)
	sb.set_corner_radius_all(int(size * 0.5))
	sb.border_color = Color(1, 1, 1, 0.8)
	sb.set_border_width_all(2)
	for st in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(st, sb)
	UiKit.place(b, anchor, offset, Vector2.ONE * size)
	add_child(b)
	return b

func open() -> void:
	_hidden.clear()
	var hud := get_parent()
	if hud != null:
		for c in hud.get_children():
			if c != self and c is CanvasItem and (c as CanvasItem).visible:
				_hidden.append(c)
				(c as CanvasItem).visible = false
	_note.text = ""
	visible = true
	mouse_filter = Control.MOUSE_FILTER_PASS

func close() -> void:
	if not visible: return
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in _hidden:
		if is_instance_valid(c): (c as CanvasItem).visible = true
	_hidden.clear()
	closed.emit()

func _take() -> void:
	_shutter.visible = false
	_close.visible = false
	_note.visible = false
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	_shutter.visible = true
	_close.visible = true
	_note.visible = true
	DirAccess.make_dir_recursive_absolute("user://photos")
	var path := photo_path(Time.get_datetime_dict_from_system())
	var ok := img != null and img.save_png(path) == OK
	_note.text = Localization.tr_key("photo.saved") if ok else Localization.tr_key("photo.failed")

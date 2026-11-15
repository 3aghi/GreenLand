# STATUS: DONE
# PHASE: 7
# DEPENDS: ui/gesture_recognizer.gd, ui/panel_kit.gd, net/game_client.gd
# SPEC: Utopia-style magic: draw the spell shape with a finger on a canvas (zigzag = lightning, circle = heal,
#   triangle = wall, V = short fly). The stroke is recognised by GestureRecognizer and cast with CMD_CAST.
#   The four guide chips above the canvas show what to draw and still work as plain buttons (fallback).
class_name MagicDrawUI
extends Control

signal shape_drawn(id: String, score: float)

const SHAPES := [
	{"id": "lightning", "key": "magic.lightning"},
	{"id": "circle", "key": "magic.circle"},
	{"id": "triangle", "key": "magic.triangle"},
	{"id": "v", "key": "magic.v"},
]
const OK_COLOR := Color(0.55, 1.0, 0.65)
const FAIL_COLOR := Color(1.0, 0.45, 0.4)
const DRAW_COLOR := Color(0.65, 0.9, 1.0)

var client: GameClient
var canvas: GestureCanvas
var status: Label
var _done := false

## Finger canvas: collects one stroke at a time and reports it when the finger lifts.
class GestureCanvas extends Control:
	signal stroke_finished(points: PackedVector2Array)
	var points := PackedVector2Array()
	var color := MagicDrawUI.DRAW_COLOR
	var hint := ""
	var _drawing := false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		custom_minimum_size = Vector2(0, 220)
		clip_contents = true

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			var mb := event as InputEventMouseButton
			if mb.pressed:
				points = PackedVector2Array([mb.position])
				color = MagicDrawUI.DRAW_COLOR
				_drawing = true
			elif _drawing:
				_drawing = false
				points.append(mb.position)
				stroke_finished.emit(points)
			queue_redraw()
			accept_event()
		elif event is InputEventMouseMotion and _drawing:
			var pos := (event as InputEventMouseMotion).position
			if points.is_empty() or points[points.size() - 1].distance_to(pos) >= 3.0:
				points.append(pos)
				queue_redraw()
			accept_event()

	func clear_stroke() -> void:
		points = PackedVector2Array()
		_drawing = false
		queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color(0.04, 0.06, 0.12, 0.92))
		draw_rect(r, Color(0.45, 0.7, 1.0, 0.55), false, 2.0)
		var step := 40.0
		var x := step
		while x < size.x:
			draw_line(Vector2(x, 0), Vector2(x, size.y), Color(1, 1, 1, 0.04))
			x += step
		var y := step
		while y < size.y:
			draw_line(Vector2(0, y), Vector2(size.x, y), Color(1, 1, 1, 0.04))
			y += step
		if points.size() >= 2:
			draw_polyline(points, Color(color.r, color.g, color.b, 0.22), 14.0, true)   # glow
			draw_polyline(points, color, 5.0, true)
		elif points.is_empty() and hint != "":
			var font := get_theme_default_font()
			var fs := 18
			var w := font.get_string_size(hint, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x
			draw_string(font, Vector2((size.x - w) * 0.5, size.y * 0.5), hint, HORIZONTAL_ALIGNMENT_LEFT, size.x - 16.0, fs, Color(1, 1, 1, 0.45))

## One tappable preview of a spell shape (also the button fallback). The name is drawn under the shape.
class GuideChip extends Button:
	var shape_id := ""
	var label := ""

	func _init(p_id: String, p_label: String) -> void:
		shape_id = p_id
		label = p_label
		custom_minimum_size = Vector2(0, 92)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		focus_mode = Control.FOCUS_NONE

	func _draw() -> void:
		var g := GestureRecognizer.guide(shape_id)
		var box := minf(size.x - 20.0, size.y - 36.0)
		if box <= 4.0:
			return
		var c := Vector2(size.x * 0.5, 8.0 + box * 0.5)
		var pts := PackedVector2Array()
		for p in g:
			pts.append(c + p * box)
		draw_polyline(pts, Color(0.7, 0.92, 1.0, 0.9), 2.5, true)
		var font := get_theme_default_font()
		var fs := 13
		var w := minf(font.get_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x, size.x - 8.0)
		draw_string(font, Vector2((size.x - w) * 0.5, size.y - 10.0), label, HORIZONTAL_ALIGNMENT_LEFT, size.x - 8.0, fs, Color(1, 1, 1, 0.92))

func _ready() -> void:
	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.add_theme_constant_override("separation", 8)
	add_child(column)
	var head := Label.new()
	head.text = Localization.tr_key("magic.title")
	head.add_theme_font_size_override("font_size", 22)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(head)
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", 6)
	column.add_child(chips)
	for s in SHAPES:
		var chip := GuideChip.new(str(s.id), Localization.tr_key(str(s.key)))
		chip.pressed.connect(_cast_shape.bind(str(s.id), 1.0))
		chips.add_child(chip)
	canvas = GestureCanvas.new()
	canvas.hint = Localization.tr_key("magic.hint")
	canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	canvas.stroke_finished.connect(_on_stroke)
	column.add_child(canvas)
	status = Label.new()
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.custom_minimum_size = Vector2(0, 26)
	status.add_theme_font_size_override("font_size", 16)
	column.add_child(status)
	column.add_child(PanelKit.close_button(self))

func bind(p_client: GameClient) -> void:
	client = p_client

func _on_stroke(points: PackedVector2Array) -> void:
	if _done:
		return
	var result := GestureRecognizer.recognize(points)
	var id := str(result["id"])
	if id == "":
		canvas.color = FAIL_COLOR
		canvas.queue_redraw()
		status.text = Localization.tr_key("magic.fail")
		status.add_theme_color_override("font_color", FAIL_COLOR)
		shape_drawn.emit("", float(result["score"]))
		return
	canvas.color = OK_COLOR
	canvas.queue_redraw()
	status.text = "✓ " + Localization.tr_key("magic." + id)
	status.add_theme_color_override("font_color", OK_COLOR)
	shape_drawn.emit(id, float(result["score"]))
	_cast_shape(id, float(result["score"]), true)

func _cast_shape(id: String, _score: float, delayed_close: bool = false) -> void:
	if _done:
		return
	_done = true
	if client != null:
		client.send_command({"type": Ids.CMD_CAST, "draw": id})
	if delayed_close and is_inside_tree():
		get_tree().create_timer(0.55).timeout.connect(func():
			if is_instance_valid(self):
				queue_free())
	else:
		queue_free()

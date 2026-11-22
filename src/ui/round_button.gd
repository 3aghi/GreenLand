# STATUS: DONE
# PHASE: 6
# DEPENDS: ui/ui_kit.gd, ui/ui_icons.gd
# SPEC: Circular HUD button with a vector icon, ring, optional cooldown pie, badge text and
#   selected bracket. It reads RAW touch events in _input (not mouse-emulated GUI events) so that a
#   second finger can press it while the first finger holds the joystick. Mouse works too
#   (project setting emulate_touch_from_mouse is on).
# API:
#   signal pressed ; signal press_started ; signal press_ended ; signal held   (held repeats every hold_interval while down)
#   var kind: String (UiIcons kind) ; var radius: float ; var fill: Color ; var ring: Color ; var icon_color: Color
#   var caption: String ; var badge: String ; var cooldown: float (0..1 remaining) ; var selected: bool ; var hold_interval: float (0 = off)
#   var progress: float (-1 = hidden, else 0..1 ring arc) ; var progress_color: Color
class_name RoundButton
extends Control

signal pressed
signal press_started
signal press_ended
signal held

var kind := ""
var radius := 40.0 : set = _set_radius
var fill := UiKit.TEAL
var ring := UiKit.TEAL_RING
var ring_width := 2.5
var icon_color := UiKit.WHITE_SOFT
var icon_scale := 0.58
var caption := ""
var badge := ""
var cooldown := 0.0
var selected := false
var hold_interval := 0.0
var progress := -1.0
var progress_color := Color(0.4, 1.0, 0.5, 1.0)
var rounded_square := false
var _finger := -999
var _down := false
var _hold_time := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2.ONE * radius * 2.0
	size = custom_minimum_size

func _set_radius(v: float) -> void:
	radius = v
	custom_minimum_size = Vector2.ONE * radius * 2.0
	queue_redraw()

func is_down() -> bool:
	return _down

func _center() -> Vector2:
	return get_global_rect().get_center()

## Touch target radius in canvas px: the drawn radius + 6, never below MIN_HIT (about 48 dp on a 1280-wide canvas phone),
## so the small round shortcuts (pause, mail, chat ...) stay easy to hit without changing how they look.
const MIN_HIT := 30.0
static func hit_radius(r: float) -> float:
	return maxf(r + 6.0, MIN_HIT)

func _hit(p: Vector2) -> bool:
	return p.distance_to(_center()) <= hit_radius(maxf(radius, get_global_rect().size.x * 0.5))

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			if _down or UiKit.blocked: return
			if UiKit.owner_of(t.index) != null: return
			if _hit(t.position) and UiKit.claim(t.index, self):
				_finger = t.index
				_down = true
				_hold_time = 0.0
				get_viewport().set_input_as_handled()
				queue_redraw()
				press_started.emit()
		elif t.index == _finger:
			var inside := _hit(t.position)
			_end(inside)
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == _finger:
			get_viewport().set_input_as_handled()

func _end(emit_pressed: bool) -> void:
	UiKit.release(_finger, self)
	_finger = -999
	_down = false
	queue_redraw()
	press_ended.emit()
	if emit_pressed:
		if hold_interval <= 0.0: EventBus.sfx_requested.emit("ui_click")
		pressed.emit()

func _process(delta: float) -> void:
	if _down and UiKit.blocked:
		_end(false)
		return
	if _down and hold_interval > 0.0:
		_hold_time += delta
		if _hold_time >= hold_interval:
			_hold_time = 0.0
			held.emit()

## Android may interrupt a held action without delivering its finger-up event.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and _down:
		_end(false)

func _exit_tree() -> void:
	if _finger != -999: UiKit.release(_finger, self)

func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.5
	var f := fill
	if _down: f = fill.lightened(0.18)
	draw_circle(c + Vector2(0, 2.5), r + 1.5, Color(0, 0, 0, 0.28))
	draw_circle(c, r, f)
	draw_arc(c, r - ring_width * 0.5, 0.0, TAU, 48, ring, ring_width, true)
	draw_arc(c, r - 5.0, -PI * 0.88, -PI * 0.12, 24, Color(1, 1, 1, 0.16), 1.4, true)
	if _down:
		draw_circle(c, r - 3.0, Color(1, 1, 1, 0.08))
	if progress >= 0.0:
		draw_arc(c, r - 1.0, -PI * 0.5, -PI * 0.5 + TAU * clampf(progress, 0.0, 1.0), 40, progress_color, 4.0, true)
	if kind != "":
		UiIcons.draw(self, kind, c, r * icon_scale * (0.92 if _down else 1.0), icon_color)
	if cooldown > 0.0:
		var pts := PackedVector2Array([c])
		var a0 := -PI * 0.5
		var a1 := a0 + TAU * clampf(cooldown, 0.0, 1.0)
		for i in 25:
			var a := lerpf(a0, a1, float(i) / 24.0)
			pts.append(c + Vector2(cos(a), sin(a)) * (r - 1.0))
		draw_colored_polygon(pts, Color(0, 0, 0, 0.55))
	if selected:
		_draw_brackets(c, r)
	if caption != "":
		var font := get_theme_default_font()
		var fs := int(clampf(r * 0.3, 10.0, 20.0))
		var w := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x
		draw_string_outline(font, Vector2(c.x - w * 0.5, size.y - 2.0), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0, 0, 0, 0.9))
		draw_string(font, Vector2(c.x - w * 0.5, size.y - 2.0), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
	if badge != "":
		var bf := get_theme_default_font()
		var bs := int(clampf(r * 0.38, 10.0, 18.0))
		var bw := bf.get_string_size(badge, HORIZONTAL_ALIGNMENT_LEFT, -1, bs).x
		var bpos := Vector2(size.x - bw - 6.0, bs + 2.0)
		draw_string_outline(bf, bpos, badge, HORIZONTAL_ALIGNMENT_LEFT, -1, bs, 4, Color(0, 0, 0, 0.9))
		draw_string(bf, bpos, badge, HORIZONTAL_ALIGNMENT_LEFT, -1, bs, Color.WHITE)

func _draw_brackets(c: Vector2, r: float) -> void:
	var col := UiKit.GOLD
	var len := r * 0.42
	var m := r + 5.0
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			var corner := c + Vector2(float(sx) * m, float(sy) * m)
			draw_line(corner, corner - Vector2(float(sx) * len, 0), col, 3.0, true)
			draw_line(corner, corner - Vector2(0, float(sy) * len), col, 3.0, true)

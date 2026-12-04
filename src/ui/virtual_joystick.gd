# STATUS: DONE
# PHASE: 6
# DEPENDS: ui/ui_kit.gd
# SPEC: Touch joystick. A fixed, always-visible base (bottom-left, arrows + knob) like most mobile
#   action games; a touch that starts near the base uses it, a touch elsewhere in the left half of
#   the screen floats the stick to the finger. Uses raw ScreenTouch/ScreenDrag in _input so it
#   works together with other fingers on the action buttons. Output: `value` (x right, y down, 0..1).
# API:
#   var value: Vector2 ; var sprint_latched: bool (true when the stick is pushed to its rim)
#   var left_handed: bool   # mirror to the right side
class_name TouchJoystick
extends Control

var value := Vector2.ZERO
var sprint_latched := false
var left_handed := false
var radius := 70.0
var knob_radius := 28.0
const MOVE_DEADZONE := 0.14
const SPRINT_ENTER_MAG := 0.97
const SPRINT_EXIT_MAG := 0.90
var _finger := -999
var _origin := Vector2.ZERO
var _knob := Vector2.ZERO
var _floating := false
var _active := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(queue_redraw)

func base_center() -> Vector2:
	var x := clampf(size.x * 0.25, 130.0, 360.0)
	var y := size.y * 0.75
	if left_handed: x = size.x - x
	return Vector2(x, y)

func _in_zone(p: Vector2) -> bool:
	var zone_min := size.x * 0.13
	var zone_max := size.x * 0.56
	if left_handed:
		zone_min = size.x * 0.44
		zone_max = size.x * 0.87
	return p.x >= zone_min and p.x <= zone_max and p.y >= size.y * 0.28

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			if _finger != -999 or UiKit.blocked: return
			if UiKit.owner_of(t.index) != null: return
			if not _in_zone(t.position): return
			if not UiKit.claim(t.index, self): return
			_finger = t.index
			var base := base_center()
			_floating = t.position.distance_to(base) > radius * 1.7
			_origin = t.position if _floating else base
			_active = true
			_update(t.position)
			get_viewport().set_input_as_handled()
		elif t.index == _finger:
			_reset()
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == _finger:
			_update(d.position)
			get_viewport().set_input_as_handled()

## Pure radial response curve: removes the deadzone, then maps the remaining travel to 0..1.
## Kept shared with tests so the exact live touch response can be verified without a renderer.
static func analog_value_for_offset(offset: Vector2, stick_radius: float, deadzone: float = MOVE_DEADZONE) -> Vector2:
	if stick_radius <= 0.0:
		return Vector2.ZERO
	var safe_deadzone := clampf(deadzone, 0.0, 0.99)
	var normalized := offset / stick_radius
	var magnitude := normalized.length()
	if magnitude <= safe_deadzone:
		return Vector2.ZERO
	var direction := normalized / magnitude
	var output_magnitude := clampf((minf(magnitude, 1.0) - safe_deadzone) / (1.0 - safe_deadzone), 0.0, 1.0)
	return direction * output_magnitude

func _update(point: Vector2) -> void:
	if radius <= 0.0:
		_knob = _origin
		value = Vector2.ZERO
		sprint_latched = false
		queue_redraw()
		return
	var delta := point - _origin
	if delta.length() > radius:
		delta = delta.normalized() * radius
	_knob = _origin + delta
	var mag := delta.length() / radius
	value = analog_value_for_offset(delta, radius)
	# A small hysteresis band prevents the sprint latch flickering when a thumb rests at the rim.
	if sprint_latched:
		sprint_latched = mag > SPRINT_EXIT_MAG
	else:
		sprint_latched = mag >= SPRINT_ENTER_MAG
	queue_redraw()

func _reset() -> void:
	UiKit.release(_finger, self)
	_finger = -999
	value = Vector2.ZERO
	sprint_latched = false
	_active = false
	_floating = false
	queue_redraw()

## Cancel a held touch when a modal panel takes focus.
func cancel_touch() -> void:
	_reset()

## Keep touch ownership safe even if the controller is temporarily not processing (e.g. during a scene transition).
func _process(_delta: float) -> void:
	if UiKit.blocked and _finger != -999:
		_reset()


## Android may interrupt a held joystick without delivering its finger-up event.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_reset()

func _exit_tree() -> void:
	if _finger != -999: UiKit.release(_finger, self)

func _draw() -> void:
	var centre := _origin if (_active and _floating) else base_center()
	var knob := _knob if _active else centre
	draw_circle(centre, radius + 8.0, Color(0.05, 0.08, 0.1, 0.30))
	draw_arc(centre, radius + 8.0, 0.0, TAU, 48, Color(1, 1, 1, 0.38), 2.5, true)
	var a := radius + 18.0
	var t := 7.0
	for i in 4:
		var ang := float(i) * PI * 0.5 - PI * 0.5
		var dir := Vector2(cos(ang), sin(ang))
		var perp := Vector2(-dir.y, dir.x)
		var tip := centre + dir * (a - 4.0)
		draw_colored_polygon(PackedVector2Array([tip + dir * t, tip - dir * 2.0 + perp * t, tip - dir * 2.0 - perp * t]), Color(1, 1, 1, 0.55))
	draw_circle(knob, knob_radius + 3.0, Color(0, 0, 0, 0.25))
	draw_circle(knob, knob_radius, Color(0.94, 0.97, 1.0, 0.88 if _active else 0.72))

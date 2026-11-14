# STATUS: DONE
# PHASE: 1
# DEPENDS:
# SPEC: Optional debug overlay showing FPS, render counts and frame spikes; toggle with Ctrl+F10.
class_name PerfMonitor
extends Node

const SPIKE_SECONDS := 0.05
var enabled := false
var _label: Label
var _elapsed := 0.0
var _frames := 0

func _ready() -> void:
	_label = Label.new()
	_label.name = "PerformanceOverlay"
	_label.position = Vector2(12, 12)
	_label.add_theme_color_override("font_color", Color(0.7, 1.0, 0.75))
	_label.add_theme_color_override("font_shadow_color", Color.BLACK)
	_label.add_theme_constant_override("shadow_offset_x", 1)
	_label.add_theme_constant_override("shadow_offset_y", 1)
	_label.visible = false
	add_child(_label)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key := event as InputEventKey
		if key.keycode == KEY_F10 and key.ctrl_pressed:
			enabled = not enabled
			_label.visible = enabled
			get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if delta >= SPIKE_SECONDS:
		GameLog.warn("Frame spike: %.1f ms" % (delta * 1000.0))
	if not enabled:
		return
	_elapsed += delta
	_frames += 1
	if _elapsed >= 0.25:
		var fps := float(_frames) / _elapsed
		var objects := Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
		var draw_calls := Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		_label.text = "FPS %.0f | Objects %.0f | Draws %.0f" % [fps, objects, draw_calls]
		_elapsed = 0.0
		_frames = 0

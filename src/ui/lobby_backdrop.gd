# STATUS: DONE
# PHASE: 9
# DEPENDS: assets/ui/lobby_bg.jpg
# SPEC: Living 2D backdrop for the lobby and the loading screen: the owner's sunrise sky-island artwork with a slow
#   camera drift (zoom + pan like the original animated clip), warm sun glow, soft light rays, drifting golden motes
#   and a vignette so text stays readable. Cheap: one texture, a few polygons, one CPU particle system.
class_name LobbyBackdrop
extends Control

const TEXTURE_PATH := "res://assets/ui/lobby_bg.jpg"

var dim := 0.0              # extra darkening 0..1 (loading screen uses a little)
var _tex: TextureRect
var _fx: Control
var _motes: CPUParticles2D
var _t := 0.0

func _init(p_dim: float = 0.0) -> void:
	dim = p_dim

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	var base := ColorRect.new()
	base.color = Color("#2a5f9e")
	base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(base)
	_tex = TextureRect.new()
	_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_tex.stretch_mode = TextureRect.STRETCH_SCALE
	if ResourceLoader.exists(TEXTURE_PATH):
		_tex.texture = load(TEXTURE_PATH) as Texture2D
	add_child(_tex)
	_fx = Control.new()
	_fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx.draw.connect(_draw_fx)
	add_child(_fx)
	_motes = CPUParticles2D.new()
	_motes.amount = 38
	_motes.lifetime = 9.0
	_motes.preprocess = 9.0
	_motes.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_motes.direction = Vector2(0.4, -1.0)
	_motes.spread = 25.0
	_motes.gravity = Vector2.ZERO
	_motes.initial_velocity_min = 8.0
	_motes.initial_velocity_max = 22.0
	_motes.scale_amount_min = 1.2
	_motes.scale_amount_max = 3.4
	_motes.color = Color(1.0, 0.9, 0.55, 0.55)
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0.0))
	ramp.add_point(0.25, Color(1, 1, 1, 1.0))
	ramp.add_point(0.75, Color(1, 1, 1, 1.0))
	ramp.set_color(ramp.get_point_count() - 1, Color(1, 1, 1, 0.0))
	_motes.color_ramp = ramp
	add_child(_motes)
	_add_vignette(Vector2(0, 1), Vector2(0.0, 0.72), Vector2(0.0, 1.0), 0.0, 0.55)   # bottom, behind the buttons
	_add_vignette(Vector2(0, 0), Vector2(0.0, 0.0), Vector2(0.0, 0.18), 0.5, 0.0)    # top
	resized.connect(_on_resized)
	_on_resized()

func _add_vignette(_unused: Vector2, from: Vector2, to: Vector2, a0: float, a1: float) -> void:
	var g := Gradient.new()
	g.set_color(0, Color(0.02, 0.06, 0.16, a0))
	g.set_color(1, Color(0.02, 0.06, 0.16, a1))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill_from = Vector2(0.0, from.y)
	tex.fill_to = Vector2(0.0, to.y)
	tex.width = 4
	tex.height = 128
	var rect := TextureRect.new()
	rect.texture = tex
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rect)

func _on_resized() -> void:
	if _motes != null:
		_motes.position = size * 0.5
		_motes.emission_rect_extents = size * 0.5
	_layout_texture()

func _layout_texture() -> void:
	if _tex == null or _tex.texture == null:
		return
	var ts := _tex.texture.get_size()
	var cover := maxf(size.x / ts.x, size.y / ts.y)
	var zoom := cover * (1.06 + 0.035 * (0.5 + 0.5 * sin(_t * 0.11)))
	var sz := ts * zoom
	var drift := Vector2(sin(_t * 0.07) * 0.5, cos(_t * 0.05) * 0.3)
	var spare := (sz - size) * 0.5
	_tex.size = sz
	_tex.position = -spare + Vector2(drift.x * spare.x, drift.y * spare.y)

func _process(delta: float) -> void:
	_t += delta
	_layout_texture()
	_fx.queue_redraw()

func _draw_fx() -> void:
	var s := _fx.size
	# warm sun bloom near the artwork's sun (right of centre, slightly above the horizon)
	var sun := Vector2(s.x * 0.57, s.y * 0.27)
	var pulse := 0.85 + 0.15 * sin(_t * 0.9)
	for i in 6:
		var r := s.y * (0.1 + 0.075 * i) * pulse
		_fx.draw_circle(sun, r, Color(1.0, 0.85, 0.5, 0.05))
	# slow light rays fanning down from the sun
	for k in 5:
		var ang := 1.15 + float(k) * 0.28 + sin(_t * 0.18 + float(k)) * 0.04
		var dir := Vector2(cos(ang), sin(ang))
		var side := Vector2(-dir.y, dir.x)
		var len := s.length()
		var pts := PackedVector2Array([sun, sun + dir * len + side * 55.0, sun + dir * len - side * 55.0])
		var a := 0.045 + 0.025 * sin(_t * 0.6 + float(k) * 1.7)
		_fx.draw_colored_polygon(pts, Color(1.0, 0.92, 0.65, a))
	if dim > 0.0:
		_fx.draw_rect(Rect2(Vector2.ZERO, s), Color(0.02, 0.06, 0.16, dim))

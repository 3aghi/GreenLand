# STATUS: DONE
# SPEC: Flight visual of one shot (EVT_SHOT): an arrow / bolt / blast orb that leaves the bow after the draw, travels
#   along an arc (flatter and faster for bolts and sniper arrows, lobbed for explosive ones), spins when it is a blast,
#   drags a fading trail and ends in an impact burst. Presentation only; the hit itself was decided by the server.
class_name ProjectileView
extends Node3D

signal landed(at: Vector3, ammo_id: String)

var ammo_id := ""
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _t := 0.0
var _delay := 0.0
var _duration := 0.3
var _arc := 0.0
var _spin := false
var _body: Node3D
var _trail: Array[MeshInstance3D] = []
var _tint := Color("#C9B38A")

const TRAIL_PIECES := 7

## Flight profile per ammo family: m/s, arc height per metre of distance, draw delay before release.
static func profile_for(ammo: String) -> Dictionary:
	if ammo.contains("bolt"): return {"speed": 58.0, "arc": 0.012, "delay": 0.10}
	if ammo.contains("sniper"): return {"speed": 90.0, "arc": 0.004, "delay": 0.30}
	if ammo.contains("explosive") or ammo.contains("magma"): return {"speed": 24.0, "arc": 0.10, "delay": 0.22}
	return {"speed": 40.0, "arc": 0.035, "delay": 0.28}

static func tint_for(ammo: String) -> Color:
	if ammo.contains("magma") or ammo.contains("ember"): return Color("#FF7A2E")
	if ammo.contains("frost"): return Color("#9FE3FF")
	if ammo.contains("storm"): return Color("#FFE45C")
	if ammo.contains("explosive"): return Color("#FF9A3C")
	return ItemIcons.tier_color(ammo)

func setup(p_ammo: String, from: Vector3, to: Vector3) -> void:
	ammo_id = p_ammo
	_from = from
	_to = to
	var prof := profile_for(ammo_id)
	var distance := maxf(0.5, from.distance_to(to))
	_duration = clampf(distance / float(prof["speed"]), 0.06, 1.2)
	_arc = float(prof["arc"]) * distance
	_delay = float(prof["delay"])
	_spin = ammo_id.contains("explosive") or ammo_id.contains("magma")
	_tint = tint_for(ammo_id)
	_build()
	position = from
	visible = false

func _build() -> void:
	_body = Node3D.new()
	add_child(_body)
	var shaft := MeshInstance3D.new()
	if _spin:
		var orb := SphereMesh.new()
		orb.radius = 0.16
		orb.height = 0.32
		shaft.mesh = orb
	else:
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.018
		cyl.bottom_radius = 0.018
		cyl.height = 0.7
		shaft.mesh = cyl
		shaft.rotation_degrees = Vector3(90, 0, 0)         # lie along -Z so look_at points the tip at the target
	shaft.material_override = _glow(_tint if _spin else Color("#8A6848"), 0.8 if _spin else 0.15)
	_body.add_child(shaft)
	if not _spin:
		var tip := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 0.05
		cone.height = 0.16
		tip.mesh = cone
		tip.rotation_degrees = Vector3(-90, 0, 0)
		tip.position = Vector3(0, 0, -0.4)
		tip.material_override = _glow(_tint, 0.9)
		_body.add_child(tip)
	for i in TRAIL_PIECES:
		var piece := MeshInstance3D.new()
		var s := SphereMesh.new()
		var r := 0.05 * (1.0 - float(i) / float(TRAIL_PIECES))
		s.radius = maxf(0.012, r)
		s.height = s.radius * 2.0
		piece.mesh = s
		var m := _glow(_tint, 1.2)
		m.albedo_color.a = 0.55 * (1.0 - float(i) / float(TRAIL_PIECES))
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		piece.material_override = m
		piece.top_level = true
		add_child(piece)
		_trail.append(piece)

func _glow(color: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m

func point_at(progress: float) -> Vector3:
	var flat := _from.lerp(_to, progress)
	flat.y += sin(progress * PI) * _arc
	return flat

func _process(dt: float) -> void:
	_t += dt
	if _t < _delay: return
	visible = true
	var progress := clampf((_t - _delay) / _duration, 0.0, 1.0)
	var here := point_at(progress)
	var ahead := point_at(minf(1.0, progress + 0.03))
	global_position = here
	if ahead.distance_to(here) > 0.001 and not _spin: _body.look_at(ahead, Vector3.UP)
	if _spin: _body.rotate_y(dt * 9.0)
	for i in _trail.size():
		var back := point_at(maxf(0.0, progress - 0.025 * float(i + 1)))
		_trail[i].global_position = back
	if progress >= 1.0:
		landed.emit(_to, ammo_id)
		queue_free()

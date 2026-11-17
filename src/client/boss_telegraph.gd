# STATUS: DONE
# PHASE: 8
# DEPENDS: core/ids.gd
# SPEC: Ground warning for a boss slam: a red disc outline that fills up over `delay` seconds (so the player can read when it lands),
#   then a bright flash + shockwave ring and it removes itself. Purely visual; the host decides who is hit (BossPhasesSystem).
class_name BossTelegraph
extends Node3D

var radius := 4.0
var delay := 1.5
var _t := 0.0
var _landed := false
var _fade := 0.0
var _fill: MeshInstance3D
var _ring: MeshInstance3D
var _mat_fill := StandardMaterial3D.new()
var _mat_ring := StandardMaterial3D.new()

func setup(p_radius: float, p_delay: float) -> void:
	radius = p_radius
	delay = maxf(0.2, p_delay)
	for m in [_mat_fill, _mat_ring]:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.no_depth_test = false
	_mat_fill.albedo_color = Color(1.0, 0.15, 0.1, 0.25)
	_mat_ring.albedo_color = Color(1.0, 0.25, 0.15, 0.85)
	_fill = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = radius
	disc.bottom_radius = radius
	disc.height = 0.05
	disc.radial_segments = 40
	_fill.mesh = disc
	_fill.material_override = _mat_fill
	_fill.scale = Vector3(0.02, 1, 0.02)
	_fill.position.y = 0.12
	add_child(_fill)
	_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = radius - 0.12
	torus.outer_radius = radius
	torus.rings = 40
	_ring.mesh = torus
	_ring.material_override = _mat_ring
	_ring.scale = Vector3(1, 0.1, 1)
	_ring.position.y = 0.12
	add_child(_ring)

## 0 .. 1: how far the warning has filled.
func progress() -> float:
	return clampf(_t / delay, 0.0, 1.0)

func is_landed() -> bool:
	return _landed

func land() -> void:
	if _landed: return
	_landed = true
	_fade = 0.0
	_mat_fill.albedo_color = Color(1.0, 0.85, 0.5, 0.8)
	_fill.scale = Vector3(1, 1, 1)

func _process(delta: float) -> void:
	if not _landed:
		_t += delta
		var p := progress()
		_fill.scale = Vector3(maxf(0.02, p), 1, maxf(0.02, p))
		_mat_fill.albedo_color.a = 0.2 + 0.25 * p
		_mat_ring.albedo_color = Color(1.0, 0.25 + 0.5 * p, 0.15 + 0.3 * p, 0.6 + 0.4 * absf(sin(_t * (6.0 + 10.0 * p))))
		if _t > delay + 1.5: queue_free()          # the slam event never arrived (lost / boss died): do not leave a ring forever
		return
	_fade += delta
	var k := _fade / 0.45
	_ring.scale = Vector3(1.0 + 0.5 * k, 0.1, 1.0 + 0.5 * k)
	_mat_fill.albedo_color.a = maxf(0.0, 0.8 * (1.0 - k))
	_mat_ring.albedo_color.a = maxf(0.0, 1.0 - k)
	if k >= 1.0: queue_free()

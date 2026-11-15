# STATUS: QUILL EXPANSION
# SPEC: Small pooled ribbon trail driven by the existing player animation phase signal.
# No damage, hit detection or weapon timing is handled here.
class_name WeaponTrailDriver
extends Node3D

const HISTORY_LIMIT := 14
const MIN_POINT_DISTANCE := 0.035

var actor: Node3D
var weapon: Node3D
var active := false
var quality := "medium"
var _history: Array[Vector3] = []
var _life := 0.0
var _duration := 0.24
var _color := Color("#D8F2FF")
var _width := 0.09
var _mesh_instance: MeshInstance3D
var _immediate: ImmediateMesh
var _material: StandardMaterial3D
var _action := ""
var _swing_count := 0

func setup(p_actor: Node3D) -> void:
	actor = p_actor
	_immediate = ImmediateMesh.new()
	_material = StandardMaterial3D.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_material.vertex_color_use_as_albedo = true
	_material.emission_enabled = true
	_material.emission = Color.WHITE
	_material.emission_energy_multiplier = 0.8
	_mesh_instance = MeshInstance3D.new()
	_mesh_instance.name = "WeaponTrailRibbon"
	_mesh_instance.mesh = _immediate
	_mesh_instance.material_override = _material
	_mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh_instance.visible = false
	add_child(_mesh_instance)

func set_weapon(value: Node3D) -> void:
	weapon = value
	_history.clear()

func set_quality(value: String) -> void:
	quality = value if value in ["low", "medium", "high"] else "medium"
	match quality:
		"low": _width = 0.055; _duration = 0.16
		"medium": _width = 0.085; _duration = 0.22
		"high": _width = 0.11; _duration = 0.28

func start(action: String, style: String = "melee") -> void:
	if quality == "low" and action not in ["attack", "chop", "mine"]: return
	_action = action
	_swing_count += 1
	active = true
	_life = _duration
	_history.clear()
	match style:
		"heavy": _color = Color("#FFD18B")
		"magic": _color = Color("#B9A1FF")
		"bow": _color = Color("#9CE7FF")
		"spear": _color = Color("#F5E2B0")
		"dual": _color = Color("#FFB4D5")
		_: _color = Color("#D8F2FF")
	if action == "cast": _color = Color("#B9A1FF")

func stop() -> void:
	active = false
	_life = minf(_life, _duration * 0.58)

func clear() -> void:
	active = false
	_life = 0.0
	_history.clear()
	if _immediate != null: _immediate.clear_surfaces()
	if _mesh_instance != null: _mesh_instance.visible = false

func _weapon_tip_global() -> Vector3:
	if weapon != null and is_instance_valid(weapon):
		for candidate in weapon.find_children("*", "Node3D", true, false):
			var node := candidate as Node3D
			var key := node.name.to_lower()
			if "tip" in key or "blade_end" in key or "muzzle" in key:
				return node.global_position
		return weapon.global_transform * Vector3(0, 0.0, -0.78)
	if actor != null:
		return actor.global_transform * Vector3(0.45, 1.25, -0.65)
	return global_position

func _process(delta: float) -> void:
	if _life <= 0.0:
		if _mesh_instance != null: _mesh_instance.visible = false
		return
	_life = maxf(0.0, _life - delta)
	if active:
		var point := to_local(_weapon_tip_global())
		if _history.is_empty() or _history[-1].distance_to(point) >= MIN_POINT_DISTANCE:
			_history.append(point)
			while _history.size() > HISTORY_LIMIT:
				_history.pop_front()
	_build_ribbon()

func _build_ribbon() -> void:
	if _immediate == null or _history.size() < 2:
		_mesh_instance.visible = false
		return
	_immediate.clear_surfaces()
	_immediate.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _material)
	var camera := get_viewport().get_camera_3d()
	for i in range(_history.size() - 1):
		var a := _history[i]
		var b := _history[i + 1]
		var tangent := (b - a).normalized()
		var view_direction := camera.global_position - (global_transform * (a + b) * 0.5) if camera != null else Vector3.UP
		var side := tangent.cross(view_direction).normalized()
		if side.length_squared() < 0.001:
			side = tangent.cross(Vector3.UP).normalized()
		if side.length_squared() < 0.001:
			side = Vector3.RIGHT
		var progress := float(i) / float(maxi(1, _history.size() - 1))
		var width := _width * (0.25 + progress * 0.75)
		var alpha := clampf(_life / _duration, 0.0, 1.0) * (0.2 + progress * 0.8)
		var tint := Color(_color.r, _color.g, _color.b, alpha)
		var left_a := a + side * width
		var right_a := a - side * width
		var left_b := b + side * width * 0.72
		var right_b := b - side * width * 0.72
		_immediate.surface_set_color(tint)
		_immediate.surface_add_vertex(left_a)
		_immediate.surface_set_color(tint)
		_immediate.surface_add_vertex(right_a)
		_immediate.surface_set_color(tint)
		_immediate.surface_add_vertex(left_b)
		_immediate.surface_set_color(tint)
		_immediate.surface_add_vertex(left_b)
		_immediate.surface_set_color(tint)
		_immediate.surface_add_vertex(right_a)
		_immediate.surface_set_color(tint)
		_immediate.surface_add_vertex(right_b)
	_immediate.surface_end()
	_mesh_instance.visible = _life > 0.0

func diagnostics() -> Dictionary:
	return {"active": active, "life": _life, "points": _history.size(), "action": _action, "quality": quality, "swings": _swing_count}

func _exit_tree() -> void:
	clear()

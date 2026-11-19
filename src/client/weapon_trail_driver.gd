# STATUS: PARTIAL
## Quill code: compiles, not yet wired into the game.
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
var _spark_pool: Array[Dictionary] = []
var _spark_materials: Dictionary = {}
var _spark_mesh: SphereMesh
var _spark_cursor := 0
var _spark_events := 0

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
	_build_spark_pool()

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
	if active and _action == action:
		_life = _duration
		return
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
		"fire": _color = Color("#FF9A55")
		"ice": _color = Color("#A8E9FF")
		"poison": _color = Color("#9FE58A")
		"lightning": _color = Color("#E5D9FF")
		_: _color = Color("#D8F2FF")
	if action == "cast": _color = Color("#B9A1FF")

func stop() -> void:
	active = false
	_life = minf(_life, _duration * 0.58)

func _build_spark_pool() -> void:
	_spark_mesh = SphereMesh.new()
	_spark_mesh.radius = 0.025
	_spark_mesh.height = 0.05
	_spark_mesh.radial_segments = 6
	_spark_mesh.rings = 3
	for i in 14:
		var spark := MeshInstance3D.new()
		spark.name = "WeaponImpactSpark_%02d" % i
		spark.mesh = _spark_mesh
		spark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		spark.visible = false
		add_child(spark)
		_spark_pool.append({"node": spark, "velocity": Vector3.ZERO, "life": 0.0, "max_life": 0.28})

func _spark_material(tint: Color) -> StandardMaterial3D:
	var key := tint.to_html()
	if _spark_materials.has(key): return _spark_materials[key] as StandardMaterial3D
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.emission_enabled = true
	material.emission = tint
	material.emission_energy_multiplier = 1.8
	_spark_materials[key] = material
	return material

func trigger_spark(world_position: Vector3, tint: Color = Color("#FFE09A"), strength: float = 1.0) -> void:
	var local_position := to_local(world_position)
	var count := 6 if quality == "low" else (9 if quality == "medium" else 14)
	for i in count:
		var index := (_spark_cursor + i) % _spark_pool.size()
		var entry: Dictionary = _spark_pool[index]
		var node := entry["node"] as MeshInstance3D
		var angle := float(i) * TAU / float(count) + float(_spark_events % 7) * 0.31
		var velocity := Vector3(cos(angle), absf(sin(angle)) * 0.8 + 0.15, sin(angle * 1.37)) * (1.2 * strength)
		node.position = local_position
		node.material_override = _spark_material(tint)
		node.scale = Vector3.ONE * (0.75 + strength * 0.3)
		node.visible = true
		entry["velocity"] = velocity
		entry["life"] = 0.28
		entry["max_life"] = 0.28
		_spark_pool[index] = entry
	_spark_cursor = (_spark_cursor + count) % _spark_pool.size()
	_spark_events += 1

func trigger_impact(strength: float = 1.0) -> void:
	var tint := _color
	if _action == "cast": tint = Color("#B9A1FF")
	trigger_spark(_weapon_tip_global(), tint, strength)

func trigger_parry(world_position: Vector3, strength: float = 1.2) -> void:
	trigger_spark(world_position, Color("#8FE8FF"), strength)

func trigger_critical(world_position: Vector3, strength: float = 1.35) -> void:
	trigger_spark(world_position, Color("#FFD36A"), strength)

func trigger_elemental(world_position: Vector3, element: String, strength: float = 1.0) -> void:
	var tint := Color("#FF9A55")
	match element:
		"ice": tint = Color("#A8E9FF")
		"poison": tint = Color("#9FE58A")
		"lightning": tint = Color("#E5D9FF")
		"arcane": tint = Color("#B9A1FF")
	trigger_spark(world_position, tint, strength)

func _update_sparks(delta: float) -> void:
	for i in _spark_pool.size():
		var entry: Dictionary = _spark_pool[i]
		var node := entry["node"] as MeshInstance3D
		var life := float(entry["life"])
		if life <= 0.0:
			if node.visible: node.visible = false
			continue
		life = maxf(0.0, life - delta)
		var velocity: Vector3 = entry["velocity"]
		velocity.y -= delta * 3.4
		node.position += velocity * delta
		var ratio := life / float(entry["max_life"])
		node.scale = Vector3.ONE * maxf(0.05, ratio)
		node.visible = life > 0.0
		entry["life"] = life
		entry["velocity"] = velocity
		_spark_pool[i] = entry

func clear() -> void:
	active = false
	_life = 0.0
	_history.clear()
	if _immediate != null: _immediate.clear_surfaces()
	if _mesh_instance != null: _mesh_instance.visible = false
	for entry in _spark_pool:
		var spark := entry["node"] as MeshInstance3D
		spark.visible = false
		entry["life"] = 0.0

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
	_update_sparks(delta)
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
	var active_sparks := 0
	for entry in _spark_pool:
		if float(entry["life"]) > 0.0: active_sparks += 1
	return {"active": active, "life": _life, "points": _history.size(), "action": _action, "quality": quality, "swings": _swing_count, "active_sparks": active_sparks, "spark_events": _spark_events}

func _exit_tree() -> void:
	clear()

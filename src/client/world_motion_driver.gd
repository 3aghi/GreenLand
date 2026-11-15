# STATUS: QUILL EXPANSION
# SPEC: Low-cost procedural motion for world props, animated foliage, beacons and machinery.
# The driver owns only visual transforms; no collision, harvesting or building simulation.
class_name WorldMotionDriver
extends Node3D

const MAX_ANIMATED_PARTS := 96
const MAX_FOLIAGE_PARTS := 36
const TAU_RATE := 1.0

var target: Node3D
var content_id := ""
var mode := "prop"
var quality := "medium"
var _clock := 0.0
var _parts: Array[Dictionary] = []
var _lights: Array[Dictionary] = []
var _procedural: Array[Node3D] = []
var _base_materials: Dictionary = {}
var _enabled := true
var _profile: Dictionary = {}
var _interaction_time := -1.0
var _interaction_kind := ""
var _interaction_nodes: Dictionary = {}

func setup(p_target: Node3D, p_content_id: String, p_mode: String = "prop", p_quality: String = "medium") -> void:
	target = p_target
	content_id = p_content_id.to_lower()
	mode = p_mode
	quality = p_quality
	_profile = StructureMotionProfiles.get_profile(content_id) if mode == "prop" else {}
	_parts.clear()
	_lights.clear()
	_procedural.clear()
	if target == null: return
	_collect_named_parts()
	if mode == "prop":
		if str(_profile.get("effect", "")) == "foliage": _collect_foliage()
		_build_special_prop()
	elif mode == "foliage":
		_collect_foliage()
	set_quality(quality)

func set_quality(value: String) -> void:
	quality = value if value in ["low", "medium", "high"] else "medium"
	var limit := StructureMotionProfiles.quality_budget(content_id, quality) if mode == "prop" else (12 if quality == "low" else (24 if quality == "medium" else MAX_FOLIAGE_PARTS))
	for i in _parts.size():
		var entry := _parts[i]
		var node := entry["node"] as Node3D
		_parts[i]["active"] = i < limit
	_enabled = quality != "low" or mode != "foliage"

func set_motion_enabled(value: bool) -> void:
	_enabled = value

func _collect_named_parts() -> void:
	if target == null: return
	var nodes := target.find_children("*", "Node3D", true, false)
	for child in nodes:
		var node := child as Node3D
		if node == self or node == target: continue
		var name := node.name.to_lower()
		var kind := _classify(name)
		if kind.is_empty(): continue
		if _parts.size() >= MAX_ANIMATED_PARTS: break
		_parts.append({
			"node": node,
			"kind": kind,
			"position": node.position,
			"rotation": node.rotation,
			"scale": node.scale,
			"phase": float(hash(node.get_path()) % 1000) * 0.00628,
			"speed": float(_profile.get("speed", _speed_for(kind))),
			"amplitude": float(_profile.get("amplitude", _amplitude_for(kind))),
			"active": true,
		})
		if node is OmniLight3D or node is SpotLight3D:
			_lights.append({"node": node, "energy": node.light_energy, "phase": float(_lights.size()) * 0.91})

func _classify(name: String) -> String:
	if "rotor" in name or "propeller" in name or "fan" in name or "blade" in name: return "rotor"
	if "wheel" in name or "waterwheel" in name: return "wheel"
	if "flag" in name or "banner" in name or "cloth" in name or "sail" in name: return "cloth"
	if "pendulum" in name or "chain" in name: return "pendulum"
	if "flame" in name or "fire" in name or "torch" in name: return "flame"
	if "lantern" in name or "beacon" in name or "orb" in name or "crystal" in name: return "glow"
	if "bubble" in name or "water" in name or "fountain" in name: return "water"
	if "fish" in name or "fin" in name: return "fish"
	if "leaf" in name or "foliage" in name or "branch" in name: return "foliage"
	if "windmill" in name or "mill_sail" in name: return "rotor"
	return ""

func _speed_for(kind: String) -> float:
	match kind:
		"rotor": return 1.1
		"wheel": return 0.8
		"pendulum": return 1.7
		"fish": return 2.6
		"water": return 1.4
		_: return 1.0

func _amplitude_for(kind: String) -> float:
	match kind:
		"cloth": return 0.18
		"pendulum": return 0.28
		"foliage": return 0.06
		"fish": return 0.22
		"water": return 0.08
		_: return 0.12

func _collect_foliage() -> void:
	if target == null: return
	var candidates := target.find_children("*", "MeshInstance3D", true, false)
	var count := 0
	for candidate in candidates:
		var mesh_node := candidate as MeshInstance3D
		if mesh_node == null or mesh_node.mesh == null: continue
		if not mesh_node.mesh is ArrayMesh: continue
		var bounds := mesh_node.get_aabb()
		if bounds.size.y < 0.08 or bounds.size.y > 2.8: continue
		if bounds.size.x > 1.2 or bounds.size.z > 1.2: continue
		_parts.append({
			"node": mesh_node,
			"kind": "foliage",
			"position": mesh_node.position,
			"rotation": mesh_node.rotation,
			"scale": mesh_node.scale,
			"phase": float(hash(mesh_node.get_path()) % 1000) * 0.00628,
			"speed": 0.7 + float(count % 7) * 0.08,
			"amplitude": 0.045 + float(count % 4) * 0.008,
			"active": count < MAX_FOLIAGE_PARTS,
		})
		count += 1
		if count >= MAX_FOLIAGE_PARTS: break

func _build_special_prop() -> void:
	if target == null: return
	var effect := str(_profile.get("effect", "none"))
	match effect:
		"windmill":
			if not _has_kind("rotor"): _add_windmill_rotor()
		"waterwheel":
			if not _has_kind("wheel"): _add_waterwheel()
		"beacon", "portal":
			if not _has_kind("glow"): _add_beacon()
		"fire", "furnace":
			if not _has_kind("flame"): _add_fire()
		"banner":
			if not _has_kind("cloth"): _add_banner()
		"lantern":
			if not _has_kind("glow"): _add_lantern()
		"fountain":
			if not _has_kind("water"): _add_fountain()
		"well": _add_well()
		"chest": _add_chest()
		"workbench": _add_workbench()
		"forge": _add_forge()
		"alchemy": _add_alchemy()
		"altar": _add_altar()
		"dungeon": _add_dungeon()
		"dock": _add_dock()
		"basket": _add_basket()
		"door": _add_door()

func _has_kind(kind: String) -> bool:
	for entry in _parts:
		if str(entry.get("kind", "")) == kind: return true
	return false

func _material(color: Color, emission: float = 0.0, metallic: float = 0.0) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f" % [color.to_html(), emission, metallic]
	if _base_materials.has(key): return _base_materials[key] as StandardMaterial3D
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.58
	material.metallic = metallic
	if emission > 0.0:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = emission
	_base_materials[key] = material
	return material

func _mesh(parent: Node3D, mesh: Mesh, color: Color, pos: Vector3, scale: Vector3 = Vector3.ONE, rot: Vector3 = Vector3.ZERO, emission: float = 0.0) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = _material(color, emission, 0.12)
	instance.position = pos
	instance.scale = scale
	instance.rotation = rot
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance

func _add_windmill_rotor() -> void:
	var pivot := Node3D.new()
	pivot.name = "Quill_WindmillRotor"
	pivot.position = Vector3(0, 2.8, -0.42)
	target.add_child(pivot)
	_mesh(pivot, _cylinder(0.12, 0.12, 0.22), Color("#6B5037"), Vector3.ZERO, Vector3.ONE, Vector3(PI * 0.5, 0, 0))
	for i in 4:
		var angle := float(i) * PI * 0.5
		var blade := _mesh(pivot, _box(Vector3(0.13, 1.0, 0.045)), Color("#D7C6A1"), Vector3(0, 0.62, 0), Vector3.ONE, Vector3(0, 0, angle))
		blade.position = Vector3(cos(angle) * 0.45, sin(angle) * 0.45, 0)
		blade.rotation.z = angle
	_parts.append({"node": pivot, "kind": "rotor", "position": pivot.position, "rotation": pivot.rotation, "scale": pivot.scale, "phase": 0.0, "speed": 1.25, "amplitude": 1.0, "active": true})
	_procedural.append(pivot)

func _add_waterwheel() -> void:
	var pivot := Node3D.new()
	pivot.name = "Quill_Waterwheel"
	pivot.position = Vector3(0, 1.2, 0.45)
	target.add_child(pivot)
	var wheel := TorusMesh.new()
	wheel.inner_radius = 0.46
	wheel.outer_radius = 0.55
	wheel.rings = 12
	wheel.ring_segments = 8
	_mesh(pivot, wheel, Color("#8A6747"), Vector3.ZERO, Vector3.ONE, Vector3(PI * 0.5, 0, 0))
	for i in 8:
		var angle := float(i) * TAU / 8.0
		_mesh(pivot, _box(Vector3(0.09, 1.0, 0.08)), Color("#A27A50"), Vector3(cos(angle) * 0.48, sin(angle) * 0.48, 0), Vector3.ONE, Vector3(0, 0, angle))
	_parts.append({"node": pivot, "kind": "wheel", "position": pivot.position, "rotation": pivot.rotation, "scale": pivot.scale, "phase": 0.0, "speed": 0.82, "amplitude": 1.0, "active": true})
	_procedural.append(pivot)

func _add_beacon() -> void:
	var crystal := _mesh(target, _prism(0.32, 0.9), Color("#77DFF5"), Vector3(0, 2.6, 0), Vector3.ONE, Vector3.ZERO, 1.5)
	crystal.name = "Quill_BeaconCrystal"
	var ring_pivot := Node3D.new()
	ring_pivot.name = "Quill_BeaconRing"
	ring_pivot.position = Vector3(0, 2.15, 0)
	target.add_child(ring_pivot)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.52
	ring.outer_radius = 0.58
	ring.rings = 8
	ring.ring_segments = 32
	_mesh(ring_pivot, ring, Color("#A4F1FF"), Vector3.ZERO, Vector3.ONE, Vector3.ZERO, 0.8)
	_parts.append({"node": crystal, "kind": "glow", "position": crystal.position, "rotation": crystal.rotation, "scale": crystal.scale, "phase": 0.0, "speed": 1.8, "amplitude": 0.16, "active": true})
	_parts.append({"node": ring_pivot, "kind": "rotor", "position": ring_pivot.position, "rotation": ring_pivot.rotation, "scale": ring_pivot.scale, "phase": 0.4, "speed": 0.45, "amplitude": 1.0, "active": true})
	_procedural.append(crystal)
	_procedural.append(ring_pivot)

func _add_fire() -> void:
	for i in 3:
		var flame := _mesh(target, _prism(0.16 - float(i) * 0.025, 0.52 + float(i % 2) * 0.16), Color("#FF8A35").lerp(Color("#FFE17A"), float(i) * 0.18), Vector3((float(i) - 1.0) * 0.12, 0.48, 0), Vector3.ONE, Vector3(0, float(i) * 1.9, 0), 1.3)
		flame.name = "Quill_Flame_%d" % i
		_parts.append({"node": flame, "kind": "flame", "position": flame.position, "rotation": flame.rotation, "scale": flame.scale, "phase": float(i) * 1.8, "speed": 5.0 + float(i), "amplitude": 0.12, "active": true})
		_procedural.append(flame)
	var light := OmniLight3D.new()
	light.name = "Quill_FireGlow"
	light.position = Vector3(0, 0.8, 0)
	light.light_color = Color("#FF9B54")
	light.light_energy = 1.0
	light.omni_range = 5.0
	target.add_child(light)
	_lights.append({"node": light, "energy": 1.0, "phase": 0.5})

func _add_banner() -> void:
	var pole := _mesh(target, _cylinder(0.035, 0.05, 2.2), Color("#805A38"), Vector3(0, 1.1, 0))
	pole.name = "Quill_BannerPole"
	var cloth := _mesh(target, _box(Vector3(0.78, 0.9, 0.035)), Color("#A84E45"), Vector3(0.38, 1.68, 0), Vector3.ONE, Vector3.ZERO)
	cloth.name = "Quill_BannerCloth"
	_parts.append({"node": cloth, "kind": "cloth", "position": cloth.position, "rotation": cloth.rotation, "scale": cloth.scale, "phase": 0.0, "speed": 1.7, "amplitude": 0.2, "active": true})
	_procedural.append(pole)
	_procedural.append(cloth)

func _add_lantern() -> void:
	var glow := _mesh(target, _sphere(0.13), Color("#FFD37B"), Vector3(0, 1.7, 0), Vector3.ONE, Vector3.ZERO, 1.7)
	glow.name = "Quill_LanternGlow"
	var light := OmniLight3D.new()
	light.name = "Quill_LanternLight"
	light.position = glow.position
	light.light_color = Color("#FFD18A")
	light.light_energy = 0.8
	light.omni_range = 4.0
	target.add_child(light)
	_parts.append({"node": glow, "kind": "glow", "position": glow.position, "rotation": glow.rotation, "scale": glow.scale, "phase": 0.2, "speed": 1.2, "amplitude": 0.06, "active": true})
	_lights.append({"node": light, "energy": 0.8, "phase": 1.2})
	_procedural.append(glow)

func _add_fountain() -> void:
	for i in 6:
		var a := float(i) * TAU / 6.0
		var drop := _mesh(target, _sphere(0.055), Color("#9BE8F8"), Vector3(cos(a) * 0.48, 1.15 + float(i % 3) * 0.16, sin(a) * 0.48), Vector3.ONE, Vector3.ZERO, 0.45)
		drop.name = "Quill_WaterDrop_%d" % i
		_parts.append({"node": drop, "kind": "water", "position": drop.position, "rotation": drop.rotation, "scale": drop.scale, "phase": float(i) * 0.8, "speed": 1.8, "amplitude": 0.18, "active": true})
		_procedural.append(drop)

func _track_interaction(key: String, node: Node3D) -> void:
	if node == null: return
	_interaction_nodes[key] = {"node": node, "position": node.position, "rotation": node.rotation, "scale": node.scale, "visible": node.visible}

func trigger_interaction(action: String = "interact") -> void:
	_interaction_kind = action
	_interaction_time = 0.0
	var effect := str(_profile.get("effect", ""))
	if effect == "door":
		var door_info: Dictionary = _interaction_nodes.get("door", {})
		var door := door_info.get("node") as Node3D
		if is_instance_valid(door):
			var open := bool(_interaction_nodes.get("door_open", false))
			var amount := smoothstep(0.0, 0.35, progress) if open else 1.0 - smoothstep(0.0, 0.35, progress)
			door.rotation = door_info["rotation"] + Vector3(0, -1.18 * amount, 0)
	elif effect == "chest":
		if action == "open": _interaction_nodes["chest_open"] = true
		elif action == "close": _interaction_nodes["chest_open"] = false
		else: _interaction_nodes["chest_open"] = not bool(_interaction_nodes.get("chest_open", false))
	elif effect == "door":
		if action == "open": _interaction_nodes["door_open"] = true
		elif action == "close": _interaction_nodes["door_open"] = false
		else: _interaction_nodes["door_open"] = not bool(_interaction_nodes.get("door_open", false))

func _add_door() -> void:
	var pivot: Node3D = null
	for candidate in target.find_children("*", "Node3D", true, false):
		var node := candidate as Node3D
		var key := node.name.to_lower()
		if "door_panel" in key or "door_leaf" in key or key == "door":
			pivot = node
			break
	if pivot == null:
		pivot = Node3D.new()
		pivot.name = "Quill_DoorHinge"
		pivot.position = Vector3(-0.42, 0.95, -0.12)
		target.add_child(pivot)
		_mesh(pivot, _box(Vector3(0.84, 1.82, 0.12)), Color("#8C603E"), Vector3(0.42, 0, 0))
		_mesh(pivot, _box(Vector3(0.66, 0.035, 0.025)), Color("#C99A5C"), Vector3(0.42, 0.48, -0.075))
		_mesh(pivot, _box(Vector3(0.66, 0.035, 0.025)), Color("#C99A5C"), Vector3(0.42, -0.48, -0.075))
		_mesh(pivot, _sphere(0.045), Color("#E4C67D"), Vector3(0.72, -0.02, -0.1))
		_procedural.append(pivot)
	_track_interaction("door", pivot)
	_interaction_nodes["door_open"] = false

func _add_well() -> void:
	_mesh(target, _box(Vector3(0.92, 0.16, 0.92)), Color("#8C795F"), Vector3(0, 0.08, 0))
	for side in [-1.0, 1.0]:
		_mesh(target, _box(Vector3(0.1, 1.0, 0.1)), Color("#8A6847"), Vector3(side * 0.36, 0.58, -0.28))
	var axle := Node3D.new()
	axle.name = "Quill_WellPulley"
	axle.position = Vector3(0, 1.05, -0.28)
	target.add_child(axle)
	_mesh(axle, _cylinder(0.1, 0.1, 0.68), Color("#6A4D35"), Vector3.ZERO, Vector3.ONE, Vector3(0, 0, PI * 0.5))
	_mesh(axle, _cylinder(0.05, 0.05, 0.05), Color("#D3B26E"), Vector3(0.38, 0, 0), Vector3.ONE, Vector3(0, 0, PI * 0.5))
	var bucket := _mesh(target, _cylinder(0.16, 0.2, 0.24), Color("#9B714B"), Vector3(0, 0.45, -0.28))
	bucket.name = "Quill_WellBucket"
	_parts.append({"node": axle, "kind": "pendulum", "position": axle.position, "rotation": axle.rotation, "scale": axle.scale, "phase": 0.0, "speed": 0.7, "amplitude": 0.12, "active": true})
	_track_interaction("bucket", bucket)
	_track_interaction("pulley", axle)
	_procedural.append(axle)
	_procedural.append(bucket)

func _add_chest() -> void:
	# Prefer the supplied GLB's own lid; create only a lid pivot fallback when no named lid exists.
	var lid: Node3D = null
	for candidate in target.find_children("*", "Node3D", true, false):
		var node := candidate as Node3D
		var key := node.name.to_lower()
		if "lid" in key or "chest_top" in key or "cover" in key:
			lid = node
			break
	if lid == null:
		lid = Node3D.new()
		lid.name = "Quill_ChestLidPivot"
		lid.position = Vector3(0, 0.52, 0.28)
		target.add_child(lid)
		_mesh(lid, _box(Vector3(0.92, 0.2, 0.66)), Color("#9B6A43"), Vector3(0, 0.04, -0.3))
		_mesh(lid, _box(Vector3(0.16, 0.08, 0.05)), Color("#E2C078"), Vector3(0, -0.08, -0.62))
		_procedural.append(lid)
	_track_interaction("lid", lid)
	_interaction_nodes["chest_open"] = false

func _add_workbench() -> void:
	_mesh(target, _box(Vector3(1.15, 0.14, 0.72)), Color("#9A714B"), Vector3(0, 0.86, 0))
	for x in [-0.46, 0.46]:
		for z in [-0.25, 0.25]:
			_mesh(target, _box(Vector3(0.09, 0.82, 0.09)), Color("#6C4B33"), Vector3(x, 0.4, z))
	var gear := Node3D.new()
	gear.name = "Quill_WorkbenchGear"
	gear.position = Vector3(0.32, 1.08, -0.24)
	target.add_child(gear)
	var torus := TorusMesh.new()
	torus.inner_radius = 0.11
	torus.outer_radius = 0.16
	torus.rings = 8
	torus.ring_segments = 12
	_mesh(gear, torus, Color("#C69D5B"), Vector3.ZERO, Vector3.ONE, Vector3(PI * 0.5, 0, 0))
	var hammer := Node3D.new()
	hammer.name = "Quill_WorkbenchHammer"
	hammer.position = Vector3(-0.24, 1.16, -0.22)
	target.add_child(hammer)
	_mesh(hammer, _box(Vector3(0.1, 0.28, 0.1)), Color("#805C3C"), Vector3(0, -0.1, 0))
	_mesh(hammer, _box(Vector3(0.32, 0.12, 0.14)), Color("#AAB5C0"), Vector3(0, 0.08, 0), Vector3.ONE, Vector3.ZERO, 0.1)
	_parts.append({"node": gear, "kind": "rotor", "position": gear.position, "rotation": gear.rotation, "scale": gear.scale, "phase": 0.2, "speed": 0.35, "amplitude": 1.0, "active": true})
	_track_interaction("hammer", hammer)
	_procedural.append(gear)
	_procedural.append(hammer)

func _add_forge() -> void:
	_mesh(target, _box(Vector3(0.9, 0.32, 0.7)), Color("#626A73"), Vector3(0, 0.35, 0), Vector3.ONE, Vector3.ZERO, 0.0)
	_mesh(target, _box(Vector3(0.52, 0.16, 0.42)), Color("#AAB4BE"), Vector3(0, 0.58, -0.02), Vector3.ONE, Vector3.ZERO, 0.0)
	var hammer := Node3D.new()
	hammer.name = "Quill_ForgeHammer"
	hammer.position = Vector3(0.42, 0.98, 0.05)
	target.add_child(hammer)
	_mesh(hammer, _box(Vector3(0.09, 0.36, 0.09)), Color("#805638"), Vector3.ZERO)
	_mesh(hammer, _box(Vector3(0.3, 0.13, 0.15)), Color("#AAB5C0"), Vector3(0, 0.18, 0), Vector3.ONE, Vector3.ZERO, 0.1)
	var sparks := Node3D.new()
	sparks.name = "Quill_ForgeSparks"
	sparks.position = Vector3(0, 0.76, -0.25)
	target.add_child(sparks)
	for i in 7:
		var spark := _mesh(sparks, _sphere(0.025), Color("#FFD36A"), Vector3((float(i) - 3.0) * 0.06, 0, 0), Vector3.ONE, Vector3.ZERO, 1.5)
		spark.visible = false
		_interaction_nodes["spark_%d" % i] = {"node": spark, "position": spark.position, "rotation": spark.rotation, "scale": spark.scale, "visible": false}
	_track_interaction("hammer", hammer)
	_procedural.append(hammer)
	_procedural.append(sparks)

func _add_alchemy() -> void:
	_mesh(target, _cylinder(0.4, 0.48, 0.22), Color("#5A4A54"), Vector3(0, 0.46, 0))
	_mesh(target, _cylinder(0.25, 0.31, 0.34), Color("#A4D8DB"), Vector3(0, 0.72, 0), Vector3.ONE, Vector3.ZERO, 0.35)
	var orbit := Node3D.new()
	orbit.name = "Quill_AlchemyOrbit"
	orbit.position = Vector3(0, 1.05, 0)
	target.add_child(orbit)
	for i in 3:
		var angle := float(i) * TAU / 3.0
		var orb := _mesh(orbit, _sphere(0.08), [Color("#9EE8D5"), Color("#C4A4F5"), Color("#E9C77A")][i], Vector3(cos(angle) * 0.48, sin(angle) * 0.16, sin(angle) * 0.48), Vector3.ONE, Vector3.ZERO, 1.2)
		orb.name = "AlchemyOrb_%d" % i
	_parts.append({"node": orbit, "kind": "rotor", "position": orbit.position, "rotation": orbit.rotation, "scale": orbit.scale, "phase": 0.0, "speed": 0.22, "amplitude": 1.0, "active": true})
	_procedural.append(orbit)

func _add_altar() -> void:
	var ring_pivot := Node3D.new()
	ring_pivot.name = "Quill_AltarRing"
	ring_pivot.position = Vector3(0, 0.18, 0)
	target.add_child(ring_pivot)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.72
	ring.outer_radius = 0.8
	ring.rings = 12
	ring.ring_segments = 32
	_mesh(ring_pivot, ring, Color("#B58BEF"), Vector3.ZERO, Vector3.ONE, Vector3.ZERO, 0.7)
	for i in 4:
		var a := float(i) * TAU / 4.0
		var pos := Vector3(cos(a) * 0.65, 0.62, sin(a) * 0.65)
		var rune := _mesh(target, _prism(0.12, 0.58), Color("#B58BEF"), pos, Vector3.ONE, Vector3.ZERO, 0.8)
		rune.name = "Quill_AltarRune_%d" % i
		_parts.append({"node": rune, "kind": "glow", "position": pos, "rotation": rune.rotation, "scale": rune.scale, "phase": float(i) * 0.8, "speed": 1.0, "amplitude": 0.12, "active": true})
	_parts.append({"node": ring_pivot, "kind": "rotor", "position": ring_pivot.position, "rotation": ring_pivot.rotation, "scale": ring_pivot.scale, "phase": 0.0, "speed": 0.35, "amplitude": 1.0, "active": true})
	_procedural.append(ring_pivot)

func _add_dungeon() -> void:
	_add_beacon()
	for side in [-1.0, 1.0]:
		var flame := _mesh(target, _prism(0.09, 0.42), Color("#A78BE0"), Vector3(side * 1.0, 0.58, 0.0), Vector3.ONE, Vector3.ZERO, 1.0)
		flame.name = "Quill_DungeonFlame"
		_parts.append({"node": flame, "kind": "flame", "position": flame.position, "rotation": flame.rotation, "scale": flame.scale, "phase": side * 0.8, "speed": 4.0, "amplitude": 0.12, "active": true})
		_procedural.append(flame)

func _add_dock() -> void:
	var boat := Node3D.new()
	boat.name = "Quill_DockBoat"
	boat.position = Vector3(0.0, 0.3, 0.65)
	target.add_child(boat)
	_mesh(boat, _box(Vector3(0.88, 0.12, 0.42)), Color("#8A603C"), Vector3.ZERO)
	_mesh(boat, _box(Vector3(0.12, 0.08, 0.55)), Color("#B98A56"), Vector3(0, 0.08, 0))
	_parts.append({"node": boat, "kind": "water", "position": boat.position, "rotation": boat.rotation, "scale": boat.scale, "phase": 0.0, "speed": 0.8, "amplitude": 0.07, "active": true})
	_procedural.append(boat)

func _add_basket() -> void:
	_mesh(target, _cylinder(0.34, 0.42, 0.32), Color("#A47A4D"), Vector3(0, 0.22, 0))
	_mesh(target, _cylinder(0.38, 0.38, 0.05), Color("#D4B17A"), Vector3(0, 0.42, 0))
	for i in 5:
		var angle := float(i) * TAU / 5.0
		var fruit := _mesh(target, _sphere(0.09), [Color("#D96D50"), Color("#D7A64E"), Color("#9FC66A")][i % 3], Vector3(cos(angle) * 0.2, 0.52, sin(angle) * 0.2))
		fruit.name = "BasketFruit_%d" % i
		_parts.append({"node": fruit, "kind": "glow", "position": fruit.position, "rotation": fruit.rotation, "scale": fruit.scale, "phase": float(i), "speed": 0.4, "amplitude": 0.025, "active": true})

func _box(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh

func _cylinder(top: float, bottom: float, height: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 10
	return mesh

func _sphere(radius: float) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 12
	mesh.rings = 6
	return mesh

func _prism(radius: float, height: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.0
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 6
	mesh.rings = 1
	return mesh

func _process(delta: float) -> void:
	if not _enabled or delta <= 0.0: return
	_clock += delta
	for entry in _parts:
		if not bool(entry.get("active", true)): continue
		var node := entry["node"] as Node3D
		if not is_instance_valid(node): continue
		var phase := _clock * float(entry["speed"]) + float(entry["phase"])
		var amp := float(entry["amplitude"])
		var base_pos: Vector3 = entry["position"]
		var base_rot: Vector3 = entry["rotation"]
		var base_scale: Vector3 = entry["scale"]
		match str(entry["kind"]):
			"rotor", "wheel":
				node.rotation = base_rot + Vector3(0, 0, phase * TAU_RATE)
			"cloth":
				node.rotation = base_rot + Vector3(sin(phase) * amp, 0, sin(phase * 0.7) * amp * 0.65)
				node.position = base_pos + Vector3(0, sin(phase * 1.4) * 0.025, 0)
			"pendulum":
				node.rotation = base_rot + Vector3(0, 0, sin(phase) * amp)
			"flame":
				node.scale = base_scale * Vector3(1.0 + sin(phase) * amp, 1.0 + absf(cos(phase)) * amp, 1.0 + sin(phase * 0.8) * amp)
				node.rotation = base_rot + Vector3(0, sin(phase * 0.6) * 0.08, 0)
			"glow":
				var pulse := 1.0 + sin(phase) * amp
				node.scale = base_scale * pulse
				node.position = base_pos + Vector3(0, sin(phase * 0.7) * amp * 0.25, 0)
			"water", "fish":
				node.position = base_pos + Vector3(0, sin(phase) * amp, cos(phase * 0.7) * amp * 0.3)
				node.rotation = base_rot + Vector3(0, sin(phase * 0.6) * 0.12, 0)
			"foliage":
				node.rotation = base_rot + Vector3(sin(phase) * amp * 0.45, 0, sin(phase * 0.82) * amp)
	for entry in _lights:
		var light := entry["node"] as Light3D
		if not is_instance_valid(light): continue
		var phase := _clock * 7.0 + float(entry["phase"])
		light.light_energy = float(entry["energy"]) * (0.88 + absf(sin(phase)) * 0.22)
	_animate_interaction(delta)

func _animate_interaction(delta: float) -> void:
	if _interaction_time < 0.0: return
	_interaction_time += delta
	var duration := 0.72
	var progress := clampf(_interaction_time / duration, 0.0, 1.0)
	var effect := str(_profile.get("effect", ""))
	if effect == "chest":
		var lid_info: Dictionary = _interaction_nodes.get("lid", {})
		var lid := lid_info.get("node") as Node3D
		if is_instance_valid(lid):
			var open := bool(_interaction_nodes.get("chest_open", false))
			var amount := smoothstep(0.0, 0.38, progress) if open else 1.0 - smoothstep(0.0, 0.38, progress)
			lid.rotation = lid_info["rotation"] + Vector3(-1.15 * amount, 0, 0)
	elif effect in ["workbench", "forge"]:
		var hammer_info: Dictionary = _interaction_nodes.get("hammer", {})
		var hammer := hammer_info.get("node") as Node3D
		if is_instance_valid(hammer):
			hammer.rotation = hammer_info["rotation"] + Vector3(0, 0, sin(progress * PI) * 1.65)
		for key in _interaction_nodes:
			if not str(key).begins_with("spark_"): continue
			var spark_info: Dictionary = _interaction_nodes[key]
			var spark := spark_info.get("node") as Node3D
			if is_instance_valid(spark):
				var active := progress > 0.32 and progress < 0.68
				spark.visible = active
				spark.position = spark_info["position"] + Vector3(0, (progress - 0.32) * 0.6, 0)
	elif effect == "well":
		var bucket_info: Dictionary = _interaction_nodes.get("bucket", {})
		var bucket := bucket_info.get("node") as Node3D
		if is_instance_valid(bucket):
			bucket.position = bucket_info["position"] + Vector3(0, sin(progress * PI) * 0.28, 0)
	elif effect in ["portal", "beacon", "altar", "alchemy"]:
		for entry in _parts:
			if str(entry.get("kind", "")) != "glow": continue
			var node := entry["node"] as Node3D
			if is_instance_valid(node):
				var pulse := 1.0 + sin(progress * PI) * 0.24
				node.scale = (entry["scale"] as Vector3) * pulse
	elif effect == "foliage" or _interaction_kind in ["hit", "deplete", "respawn"]:
		for entry in _parts:
			if str(entry.get("kind", "")) != "foliage": continue
			var node := entry["node"] as Node3D
			if is_instance_valid(node):
				var rest: Vector3 = entry["rotation"]
				var shake := sin(progress * PI * 5.0) * (1.0 - progress) * 0.3
				node.rotation = rest + Vector3(shake, 0, -shake * 0.7)
	if progress >= 1.0:
		for key in _interaction_nodes:
			var info: Variant = _interaction_nodes[key]
			if info is Dictionary and info.has("node"):
				var node := info["node"] as Node3D
				if is_instance_valid(node) and str(key).begins_with("spark_"):
					node.visible = false
		_interaction_time = -1.0

func interaction_status() -> Dictionary:
	return {"active": _interaction_time >= 0.0, "action": _interaction_kind, "time": _interaction_time, "effect": str(_profile.get("effect", ""))}

func motion_status() -> Dictionary:
	var active := 0
	for entry in _parts:
		if bool(entry.get("active", true)) and is_instance_valid(entry["node"]): active += 1
	return {"id": content_id, "mode": mode, "quality": quality, "active_parts": active, "total_parts": _parts.size(), "lights": _lights.size()}

func _exit_tree() -> void:
	for node in _procedural:
		if is_instance_valid(node) and node.get_parent() != null:
			node.queue_free()

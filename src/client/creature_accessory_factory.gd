# STATUS: PARTIAL
## Quill code: compiles, not yet wired into the game.
# STATUS: QUILL EXPANSION
# SPEC: Original low-poly creature accessories layered onto the existing species-specific rigs.
# Adds readable saddles, antlers, horns, tusks, shells, crests, manes, dorsal spines and rune accents.
# Visual only: taming, mount ownership, creature stats and combat remain simulation-authoritative.
class_name CreatureAccessoryFactory
extends RefCounted

static var _materials: Dictionary = {}
static var _meshes: Dictionary = {}

static func apply(avatar: Node3D, creature_id: String, definition: Dictionary) -> Dictionary:
	var result := {"applied": [], "skipped": false}
	if avatar == null or avatar.has_meta("anim_player"):
		result["skipped"] = true
		return result
	var parts := PlaceholderFactory.parts_of(avatar)
	if parts.size() < 3:
		result["skipped"] = true
		return result
	var body := parts.get("body") as Node3D
	var head := parts.get("head") as Node3D
	if body == null: return result
	var id := creature_id.to_lower()
	if bool(definition.get("rideable", false)):
		_saddle(body, id)
		result["applied"].append("saddle")
	if id.contains("stag") or id.contains("deer") or id.contains("moose"):
		if head != null: _antlers(head, id)
		result["applied"].append("antlers")
	elif id.contains("bull") or id.contains("goat"):
		if head != null: _horn_pair(head, Color("#D8C7A0"), 0.32, 0.22)
		result["applied"].append("horns")
	elif id.contains("boar") or id.contains("pig"):
		if head != null: _tusks(head)
		result["applied"].append("tusks")
	if id.contains("drake") or id.contains("wyrm") or id.contains("dragon"):
		_dorsal_spines(body, Color("#E57C48") if "ember" in id else Color("#8BD9F0"))
		if head != null: _horn_pair(head, Color("#643E32") if "ember" in id else Color("#6C9BB8"), 0.36, 0.18)
		_rune_scales(body, Color("#FF9A48") if "ember" in id else Color("#9CEBFF"))
		result["applied"].append_array(["dorsal_spines", "dragon_runes"])
	elif id.contains("turtle"):
		_shell_rim(body)
		result["applied"].append("shell_rim")
	elif id.contains("hawk") or id.contains("owl") or id.contains("chicken") or id.contains("swan"):
		if head != null: _feather_crest(head)
		result["applied"].append("feather_crest")
	elif id.contains("golem"):
		_crystal_growths(body)
		result["applied"].append("crystal_growths")
	elif id.contains("wolf") or id.contains("lynx") or id.contains("bear"):
		_mane(body, Color("#D5D7DA") if "frost" in id else Color("#5C4538"))
		result["applied"].append("mane")
	if id.contains("fox"):
		_fox_tail(body)
		result["applied"].append("fox_tail")
	if id.contains("scorpion"):
		_scorpion_tail(body)
		result["applied"].append("scorpion_stinger")
	if id.contains("slime"):
		_slime_core(body)
		result["applied"].append("slime_core")
	if id.contains("imp"):
		if head != null: _horn_pair(head, Color("#8E5C9E"), 0.22, 0.12)
		_imp_winglets(body)
		result["applied"].append("imp_horns_wings")
	if id.contains("skeleton"):
		_skeleton_ribs(body)
		result["applied"].append("rib_armor")
	elif id.contains("ray") or bool(definition.get("underwater", false)):
		_aquatic_fins(body)
		result["applied"].append("fins")
	if bool(definition.get("tameable", false)) and not id.contains("dragon"):
		_collar(body, Color("#C9A65D"))
		result["applied"].append("companion_collar")
	return result

static func _material(color: Color, metal: float = 0.0, glow: float = 0.0) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f" % [color.to_html(), metal, glow]
	if _materials.has(key): return _materials[key] as StandardMaterial3D
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metal
	material.roughness = 0.62
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	if glow > 0.0:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = glow
	_materials[key] = material
	return material

static func _sphere_mesh() -> SphereMesh:
	if _meshes.has("sphere"): return _meshes["sphere"] as SphereMesh
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 12
	mesh.rings = 6
	_meshes["sphere"] = mesh
	return mesh

static func _cylinder_mesh(top: float, bottom: float, height: float, segments: int = 7) -> CylinderMesh:
	var key := "cyl|%.3f|%.3f|%.3f|%d" % [top, bottom, height, segments]
	if _meshes.has(key): return _meshes[key] as CylinderMesh
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = segments
	_meshes[key] = mesh
	return mesh

static func _box_mesh(size: Vector3) -> BoxMesh:
	var key := "box|%.3f|%.3f|%.3f" % [size.x, size.y, size.z]
	if _meshes.has(key): return _meshes[key] as BoxMesh
	var mesh := BoxMesh.new()
	mesh.size = size
	_meshes[key] = mesh
	return mesh

static func _part(parent: Node3D, mesh: Mesh, color: Color, pos: Vector3, scale: Vector3 = Vector3.ONE, rot: Vector3 = Vector3.ZERO, glow: float = 0.0, metal: float = 0.0, part_name: String = "Accessory") -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = part_name
	instance.mesh = mesh
	instance.material_override = _material(color, metal, glow)
	instance.position = pos
	instance.scale = scale
	instance.rotation = rot
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance

static func _ell(parent: Node3D, radii: Vector3, color: Color, pos: Vector3, rot: Vector3 = Vector3.ZERO, glow: float = 0.0, name: String = "Accessory") -> MeshInstance3D:
	return _part(parent, _sphere_mesh(), color, pos, radii * 2.0, rot, glow, 0.0, name)

static func _cone(parent: Node3D, height: float, radius: float, color: Color, pos: Vector3, rot: Vector3 = Vector3.ZERO, name: String = "Horn") -> MeshInstance3D:
	return _part(parent, _cylinder_mesh(0.0, radius, height), color, pos, Vector3.ONE, rot, 0.0, 0.08, name)

static func _plate(parent: Node3D, size: Vector3, color: Color, pos: Vector3, rot: Vector3 = Vector3.ZERO, name: String = "Plate") -> MeshInstance3D:
	return _part(parent, _box_mesh(size), color, pos, Vector3.ONE, rot, 0.0, 0.1, name)

static func _saddle(body: Node3D, id: String) -> void:
	var leather := Color("#80543A")
	var trim := Color("#D8B56B")
	if "drake" in id or "wyrm" in id: leather = Color("#4A3330"); trim = Color("#E2A75E")
	_ell(body, Vector3(0.23, 0.075, 0.31), leather, Vector3(0, 0.34, 0.08), Vector3.ZERO, 0.0, "SaddleSeat")
	_plate(body, Vector3(0.43, 0.035, 0.18), trim, Vector3(0, 0.29, 0.06), Vector3.ZERO, "SaddleTrim")
	for side in [-1.0, 1.0]:
		_plate(body, Vector3(0.045, 0.38, 0.035), leather, Vector3(side * 0.22, 0.14, 0.04), Vector3(0, 0, side * -0.16), "SaddleStrap")
		_ell(body, Vector3(0.035, 0.035, 0.035), trim, Vector3(side * 0.24, 0.12, 0.0), Vector3.ZERO, 0.0, "SaddleBuckle")
	_ell(body, Vector3(0.09, 0.035, 0.08), trim, Vector3(0, 0.4, -0.1), Vector3.ZERO, 0.0, "SaddlePommel")
	if "horse" in id or "stag" in id:
		for side in [-1.0, 1.0]:
			_plate(body, Vector3(0.035, 0.22, 0.03), trim, Vector3(side * 0.19, 0.08, -0.3), Vector3(0, 0, side * 0.18), "Stirrup")

static func _antlers(head: Node3D, id: String) -> void:
	var color := Color("#8A6846") if "moose" in id else Color("#B69A70")
	for side in [-1.0, 1.0]:
		var root := Vector3(side * 0.12, 0.22, 0.0)
		_cone(head, 0.34, 0.055, color, root + Vector3(side * 0.05, 0.16, 0), Vector3(0, 0, side * -0.24), "AntlerMain")
		_cone(head, 0.24, 0.032, color.lightened(0.12), root + Vector3(side * 0.17, 0.28, 0.0), Vector3(0, 0, side * -0.55), "AntlerBranch")
		_cone(head, 0.18, 0.026, color, root + Vector3(side * 0.01, 0.37, 0.0), Vector3(0, 0, side * -0.12), "AntlerTip")
		if "moose" in id:
			_ell(head, Vector3(0.12, 0.035, 0.08), color, root + Vector3(side * 0.18, 0.18, 0.0), Vector3(0, 0, side * -0.25), 0.0, "AntlerPalm")

static func _horn_pair(head: Node3D, color: Color, height: float, spread: float) -> void:
	for side in [-1.0, 1.0]:
		_cone(head, height, 0.07, color, Vector3(side * 0.17, 0.19, 0.0), Vector3(0, 0, side * -0.55), "Horn")
		_cone(head, height * 0.38, 0.035, color.lightened(0.22), Vector3(side * (0.17 + spread), 0.28, -0.01), Vector3(0, 0, side * -0.9), "HornTip")

static func _tusks(head: Node3D) -> void:
	for side in [-1.0, 1.0]:
		_cone(head, 0.18, 0.045, Color("#F0E5CE"), Vector3(side * 0.14, -0.12, -0.28), Vector3(0, 0, side * 0.3), "Tusk")
		_ell(head, Vector3(0.06, 0.04, 0.05), Color("#E5CBB0"), Vector3(side * 0.14, -0.12, -0.24), Vector3.ZERO, 0.0, "TuskRoot")

static func _dorsal_spines(body: Node3D, color: Color) -> void:
	for i in 7:
		var z := -0.42 + float(i) * 0.15
		var h := 0.18 + float(i % 3) * 0.055
		_cone(body, h, 0.075, color.darkened(float(i % 2) * 0.1), Vector3(0, 0.34, z), Vector3(0, 0, 0.12 if i % 2 == 0 else -0.12), "DorsalSpine")
		_ell(body, Vector3(0.045, 0.03, 0.05), color.lightened(0.2), Vector3(0, 0.24, z), Vector3.ZERO, 0.3, "SpineSocket")

static func _rune_scales(body: Node3D, color: Color) -> void:
	for row in 2:
		for i in 5:
			var z := -0.36 + float(i) * 0.18
			var x := -0.22 if row == 0 else 0.22
			_ell(body, Vector3(0.045, 0.035, 0.07), color, Vector3(x, 0.05 + float(row) * 0.12, z), Vector3(0, 0, x * 0.3), 0.55, "RuneScale")

static func _shell_rim(body: Node3D) -> void:
	for i in 8:
		var angle := float(i) * TAU / 8.0
		var pos := Vector3(cos(angle) * 0.46, 0.28, sin(angle) * 0.5)
		_ell(body, Vector3(0.12, 0.055, 0.12), Color("#A0B77A"), pos, Vector3(0, angle, 0), 0.0, "ShellRimPlate")
		_ell(body, Vector3(0.04, 0.018, 0.04), Color("#D3C69A"), pos + Vector3(0, 0.045, 0), Vector3.ZERO, 0.0, "ShellHighlight")

static func _feather_crest(head: Node3D) -> void:
	for i in 5:
		var side := float(i) - 2.0
		var color := Color("#D7A94B") if i % 2 == 0 else Color("#B94C39")
		_ell(head, Vector3(0.035, 0.16, 0.025), color, Vector3(side * 0.045, 0.3 + absf(side) * 0.02, 0.015), Vector3(0, 0, -side * 0.18), 0.0, "CrestFeather")
		_cone(head, 0.08, 0.018, color.lightened(0.18), Vector3(side * 0.045, 0.43, 0.015), Vector3(0, 0, -side * 0.18), "FeatherTip")

static func _crystal_growths(body: Node3D) -> void:
	var colors := [Color("#75D9E8"), Color("#9E8AE8"), Color("#C2F5F3")]
	for i in 6:
		var side := -1.0 if i % 2 == 0 else 1.0
		var pos := Vector3(side * (0.2 + float(i % 3) * 0.025), 0.24 + float(i % 2) * 0.13, -0.35 + float(i) * 0.13)
		_cone(body, 0.2 + float(i % 3) * 0.08, 0.075, colors[i % colors.size()], pos, Vector3(0, 0, side * -0.18), "CrystalGrowth")
		_ell(body, Vector3(0.055, 0.035, 0.055), colors[i % colors.size()].lightened(0.22), pos - Vector3(0, 0.1, 0), Vector3.ZERO, 0.45, "CrystalSocket")

static func _mane(body: Node3D, color: Color) -> void:
	for i in 9:
		var x := (float(i % 3) - 1.0) * 0.12
		var z := -0.42 + float(i / 3) * 0.15
		_ell(body, Vector3(0.09, 0.13, 0.12), color, Vector3(x, 0.08, z), Vector3(0.18, 0, x * 0.6), 0.0, "ManeTuft")

static func _aquatic_fins(body: Node3D) -> void:
	for side in [-1.0, 1.0]:
		_plate(body, Vector3(0.04, 0.25, 0.38), Color("#63B7C9"), Vector3(side * 0.32, 0.04, -0.08), Vector3(0, 0, side * 0.18), "SideFin")
		_plate(body, Vector3(0.035, 0.16, 0.25), Color("#A1E4E8"), Vector3(side * 0.35, 0.05, -0.08), Vector3(0, 0, side * 0.18), "FinRib")

static func _collar(body: Node3D, color: Color) -> void:
	var ring := TorusMesh.new()
	ring.inner_radius = 0.18
	ring.outer_radius = 0.22
	ring.rings = 8
	ring.ring_segments = 16
	_part(body, ring, color, Vector3(0, 0.16, -0.37), Vector3.ONE, Vector3(PI * 0.5, 0, 0), 0.0, 0.25, "CompanionCollar")
	_ell(body, Vector3(0.045, 0.06, 0.035), Color("#E9CF79"), Vector3(0, 0.11, -0.58), Vector3.ZERO, 0.15, "CollarBell")

static func _fox_tail(body: Node3D) -> void:
	var plume := Node3D.new()
	plume.name = "FoxTailPlume"
	plume.position = Vector3(0, 0.06, 0.46)
	body.add_child(plume)
	for i in 5:
		var side := (float(i) - 2.0) * 0.045
		_ell(plume, Vector3(0.065, 0.08, 0.2), Color("#C77D43") if i % 2 == 0 else Color("#E8D7BD"), Vector3(side, 0.04, float(i) * 0.08), Vector3(0.28, 0, side * 2.0), 0.0, "FoxTailTuft")
	_ell(plume, Vector3(0.07, 0.08, 0.12), Color("#F2E8D6"), Vector3(0, 0.04, 0.42), Vector3.ZERO, 0.0, "FoxTailTip")

static func _scorpion_tail(body: Node3D) -> void:
	var tail := Node3D.new()
	tail.name = "ScorpionTailRig"
	tail.position = Vector3(0, 0.2, 0.42)
	body.add_child(tail)
	for i in 5:
		var t := float(i)
		_ell(tail, Vector3(0.075 - t * 0.007, 0.07 - t * 0.004, 0.09), Color("#5E4C68").lerp(Color("#B88B5A"), t * 0.12), Vector3(0, t * 0.1, t * 0.1), Vector3(0.0, 0, 0.12))
	_cone(tail, 0.2, 0.075, Color("#B78B58"), Vector3(0, 0.56, 0.54), Vector3(PI * 0.55, 0, 0), "ScorpionStinger")
	_ell(tail, Vector3(0.055, 0.055, 0.055), Color("#E6B45F"), Vector3(0, 0.49, 0.5), Vector3.ZERO, 0.25, "StingerGlow")

static func _slime_core(body: Node3D) -> void:
	_ell(body, Vector3(0.16, 0.16, 0.12), Color("#B5F4D6"), Vector3(0, 0.08, -0.04), Vector3.ZERO, 1.1, "SlimeCore")
	_ell(body, Vector3(0.07, 0.07, 0.05), Color("#F2FFD8"), Vector3(0, 0.1, -0.14), Vector3.ZERO, 1.6, "SlimeCoreHighlight")
	var ring := TorusMesh.new()
	ring.inner_radius = 0.18
	ring.outer_radius = 0.2
	ring.rings = 8
	ring.ring_segments = 20
	_part(body, ring, Color("#8EEBC8"), Vector3(0, -0.02, 0), Vector3.ONE, Vector3(PI * 0.5, 0, 0), 0.65, 0.0, "SlimeAura")

static func _imp_winglets(body: Node3D) -> void:
	for side in [-1.0, 1.0]:
		_plate(body, Vector3(0.04, 0.24, 0.28), Color("#704C83"), Vector3(side * 0.3, 0.22, 0.12), Vector3(0, 0, side * 0.35), "ImpWing")
		_ell(body, Vector3(0.035, 0.08, 0.035), Color("#B58AC6"), Vector3(side * 0.38, 0.28, 0.0), Vector3.ZERO, 0.0, "ImpWingJoint")

static func _skeleton_ribs(body: Node3D) -> void:
	for i in 4:
		var y := 0.12 + float(i) * 0.11
		for side in [-1.0, 1.0]:
			_part(body, _cylinder_mesh(0.025, 0.025, 0.28), Color("#E3D9C6"), Vector3(side * 0.16, y, -0.02), Vector3.ONE, Vector3(0, 0, side * -0.2), 0.0, 0.0, "RibBone")
		_ell(body, Vector3(0.035, 0.03, 0.03), Color("#F0E7D6"), Vector3(0, y, -0.04), Vector3.ZERO, 0.0, "Sternum")
	_plate(body, Vector3(0.12, 0.055, 0.06), Color("#C8BDAA"), Vector3(0, 0.62, -0.04), Vector3.ZERO, "BoneCollar")

static func cache_status() -> Dictionary:
	return {"materials": _materials.size(), "meshes": _meshes.size()}

# STATUS: PARTIAL
## Quill code: compiles, not yet wired into the game.
# STATUS: QUILL EXPANSION
# SPEC: Optional modular avatar appearance layers for hair, ears, jewellery, cape and travel gear.
# Empty appearance dictionaries leave the existing CharacterBuilder output unchanged.
class_name AvatarCustomizationFactory
extends RefCounted

static var _materials: Dictionary = {}
static var _spheres: Dictionary = {}
static var _boxes: Dictionary = {}

static func apply(avatar: Node3D, appearance: Dictionary) -> Dictionary:
	var report := {"applied": [], "skipped": false}
	if avatar == null or appearance.is_empty():
		report["skipped"] = true
		return report
	var parts := PlaceholderFactory.parts_of(avatar)
	var head := parts.get("head") as Node3D
	var body := parts.get("body") as Node3D
	if head == null or body == null:
		report["skipped"] = true
		return report
	_clear_custom(head)
	_clear_custom(body)
	var hair_anchor := parts.get("hair") as Node3D
	if hair_anchor == null: hair_anchor = head
	_clear_custom(hair_anchor)
	var hair_style := str(appearance.get("hair_style", "none")).to_lower()
	var hair_color := _read_color(appearance.get("hair_color", "#49352D"), Color("#49352D"))
	if hair_style != "none":
		_build_hair(hair_anchor, hair_style, hair_color)
		report["applied"].append("hair_" + hair_style)
	var ear_style := str(appearance.get("ear_style", "none")).to_lower()
	if ear_style in ["elf", "bunny", "cat"]:
		_build_ears(head, ear_style, _read_color(appearance.get("ear_color", hair_color), hair_color))
		report["applied"].append(ear_style + "_ears")
	if bool(appearance.get("earrings", false)):
		_build_earrings(head, _read_color(appearance.get("metal_color", "#D9B86E"), Color("#D9B86E")))
		report["applied"].append("earrings")
	if bool(appearance.get("glasses", false)):
		_build_glasses(head, _read_color(appearance.get("metal_color", "#454B54"), Color("#454B54")))
		report["applied"].append("glasses")
	if bool(appearance.get("eyepatch", false)):
		_build_eyepatch(head, _read_color(appearance.get("eyepatch_color", "#332D38"), Color("#332D38")))
		report["applied"].append("eyepatch")
	var beard_style := str(appearance.get("beard_style", "none")).to_lower()
	if beard_style != "none":
		_build_beard(head, beard_style, _read_color(appearance.get("beard_color", hair_color), hair_color))
		report["applied"].append("beard_" + beard_style)
	var face_mark := str(appearance.get("face_mark", ""))
	if not face_mark.is_empty():
		_build_face_mark(head, face_mark)
		report["applied"].append("face_mark_" + face_mark)
	if bool(appearance.get("necklace", false)):
		_build_necklace(body, _read_color(appearance.get("gem_color", "#8FE6DF"), Color("#8FE6DF")))
		report["applied"].append("necklace")
	if bool(appearance.get("cape", false)):
		_build_cape(body, _read_color(appearance.get("cape_color", "#456A88"), Color("#456A88")))
		report["applied"].append("cape")
	if bool(appearance.get("shoulder_armor", false)):
		_build_shoulders(body, _read_color(appearance.get("metal_color", "#AAB5C0"), Color("#AAB5C0")))
		report["applied"].append("shoulder_armor")
	if bool(appearance.get("backpack", false)):
		_build_backpack(body, _read_color(appearance.get("pack_color", "#9A704A"), Color("#9A704A")))
		report["applied"].append("backpack")
	if bool(appearance.get("belt_pouch", false)):
		_build_belt(body, _read_color(appearance.get("leather_color", "#765039"), Color("#765039")))
		report["applied"].append("belt_pouch")
	return report

static func _clear_custom(anchor: Node3D) -> void:
	for child in anchor.get_children():
		if str(child.name).begins_with("CustomAppearance"):
			child.queue_free()

static func _read_color(value: Variant, fallback: Color) -> Color:
	if value is Color: return value
	var text := str(value)
	if text.begins_with("#") and text.length() in [7, 9]:
		return Color.from_string(text, fallback)
	return fallback

static func _mat(color: Color, metal: float = 0.0, rough: float = 0.65, glow: float = 0.0) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f|%.2f" % [color.to_html(), metal, rough, glow]
	if _materials.has(key): return _materials[key] as StandardMaterial3D
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metal
	material.roughness = rough
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	if glow > 0.0:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = glow
	_materials[key] = material
	return material

static func _sphere_mesh() -> SphereMesh:
	if _spheres.has("unit"): return _spheres["unit"] as SphereMesh
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 12
	mesh.rings = 8
	_spheres["unit"] = mesh
	return mesh

static func _box_mesh(size: Vector3) -> BoxMesh:
	var key := "%s|%s|%s" % [size.x, size.y, size.z]
	if _boxes.has(key): return _boxes[key] as BoxMesh
	var mesh := BoxMesh.new()
	mesh.size = size
	_boxes[key] = mesh
	return mesh

static func _ell(parent: Node3D, name: String, radii: Vector3, color: Color, pos: Vector3, rot: Vector3 = Vector3.ZERO, glow: float = 0.0) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.name = name
	mesh.mesh = _sphere_mesh()
	mesh.scale = radii * 2.0
	mesh.material_override = _mat(color, 0.0, 0.58, glow)
	mesh.position = pos
	mesh.rotation = rot
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mesh)
	return mesh

static func _box(parent: Node3D, name: String, size: Vector3, color: Color, pos: Vector3, rot: Vector3 = Vector3.ZERO, metal: float = 0.0, glow: float = 0.0) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.name = name
	mesh.mesh = _box_mesh(size)
	mesh.material_override = _mat(color, metal, 0.52, glow)
	mesh.position = pos
	mesh.rotation = rot
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mesh)
	return mesh

static func _cone(parent: Node3D, name: String, height: float, radius: float, color: Color, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = 0.0
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 7
	var mesh := MeshInstance3D.new()
	mesh.name = name
	mesh.mesh = cm
	mesh.material_override = _mat(color, 0.0, 0.65)
	mesh.position = pos
	mesh.rotation = rot
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mesh)
	return mesh

static func _build_hair(anchor: Node3D, style: String, color: Color) -> void:
	var root := Node3D.new()
	root.name = "CustomAppearanceHair"
	anchor.add_child(root)
	var dark := color.darkened(0.2)
	var highlight := color.lightened(0.16)
	_ell(root, "HairCap", Vector3(0.18, 0.12, 0.17), color, Vector3(0, 0.08, 0.02))
	match style:
		"ponytail":
			var pony := Node3D.new()
			pony.name = "HairPonytail"
			pony.position = Vector3(0, 0.02, 0.12)
			root.add_child(pony)
			_ell(pony, "PonyRoot", Vector3(0.08, 0.11, 0.08), dark, Vector3(0, -0.04, 0.04))
			for i in 4:
				_ell(pony, "PonySegment_%d" % i, Vector3(0.055 - float(i) * 0.007, 0.1, 0.055), color.lerp(dark, float(i) * 0.12), Vector3(0, -0.14 - float(i) * 0.12, 0.06 + float(i) * 0.04), Vector3(0.12 + float(i) * 0.08, 0, 0))
			_ell(root, "HairTie", Vector3(0.065, 0.025, 0.065), Color("#D6B86C"), Vector3(0, 0.02, 0.14), Vector3.ZERO, 0.1)
		"braid":
			var braid := Node3D.new()
			braid.name = "HairBraid"
			braid.position = Vector3(0.11, 0.0, 0.11)
			root.add_child(braid)
			for i in 7:
				var offset := Vector3(sin(float(i) * 1.1) * 0.025, -0.09 - float(i) * 0.075, cos(float(i) * 1.1) * 0.025)
				_ell(braid, "Braid_%d" % i, Vector3(0.045, 0.06, 0.045), color if i % 2 == 0 else highlight, offset, Vector3(0, 0, float(i % 2) * 0.28))
		"bun":
			_ell(root, "HairBun", Vector3(0.105, 0.1, 0.105), dark, Vector3(0, 0.03, 0.16))
			_ell(root, "BunHighlight", Vector3(0.07, 0.05, 0.07), highlight, Vector3(0, 0.08, 0.16))
		"mohawk":
			for i in 6:
				var x := (float(i) - 2.5) * 0.045
				_cone(root, "MohawkSpike_%d" % i, 0.18 + float(i % 2) * 0.035, 0.055, highlight if i % 2 == 0 else color, Vector3(x, 0.19, 0.015), Vector3(0, 0, -x * 1.4))
		"long":
			for side in [-1.0, 1.0]:
				_ell(root, "LongHair_%s" % str(side), Vector3(0.07, 0.24, 0.075), color, Vector3(side * 0.15, -0.12, 0.07), Vector3(0, 0, side * -0.08))
				_ell(root, "LongHairTip_%s" % str(side), Vector3(0.055, 0.13, 0.06), dark, Vector3(side * 0.16, -0.42, 0.1), Vector3(0, 0, side * -0.12))
		"short":
			for side in [-1.0, 1.0]:
				_ell(root, "SideLock_%s" % str(side), Vector3(0.06, 0.12, 0.06), dark, Vector3(side * 0.16, -0.06, 0.02))
		"twin_tails":
			for side in [-1.0, 1.0]:
				var tail := Node3D.new()
				tail.name = "HairTwinTail_%s" % str(side)
				tail.position = Vector3(side * 0.16, -0.02, 0.12)
				root.add_child(tail)
				for i in 4:
					_ell(tail, "TwinTail_%d" % i, Vector3(0.045, 0.1, 0.05), color if i % 2 == 0 else highlight, Vector3(0, -0.12 - float(i) * 0.11, float(i) * 0.025), Vector3(0.1, 0, side * 0.12))
		"topknot":
			_ell(root, "TopknotBase", Vector3(0.09, 0.09, 0.09), dark, Vector3(0, 0.18, 0.08))
			_ell(root, "TopknotWrap", Vector3(0.07, 0.06, 0.07), highlight, Vector3(0, 0.24, 0.08))
			_ell(root, "TopknotTail", Vector3(0.045, 0.14, 0.045), color, Vector3(0, 0.1, 0.18), Vector3(0.25, 0, 0))
		"curly":
			for i in 11:
				var angle := float(i) * TAU / 11.0
				var pos := Vector3(cos(angle) * 0.15, 0.06 + sin(angle * 2.0) * 0.025, sin(angle) * 0.12)
				_ell(root, "Curl_%02d" % i, Vector3(0.065, 0.065, 0.065), color if i % 2 == 0 else highlight, pos)
		"side_swept":
			for i in 5:
				_ell(root, "SideSweep_%d" % i, Vector3(0.07, 0.045, 0.1), color if i % 2 == 0 else highlight, Vector3(0.1 - float(i) * 0.035, 0.11 - float(i) * 0.035, -0.1), Vector3(0, 0, -0.2 - float(i) * 0.04))
		_:
			_ell(root, "HairBack", Vector3(0.16, 0.13, 0.1), dark, Vector3(0, -0.06, 0.12))

static func _build_glasses(head: Node3D, color: Color) -> void:
	for side in [-1.0, 1.0]:
		_ell(head, "GlassesFrame_%s" % str(side), Vector3(0.085, 0.065, 0.018), color, Vector3(side * 0.095, 0.025, -0.17), Vector3.ZERO, 0.0)
		_box(head, "GlassesTemple_%s" % str(side), Vector3(0.14, 0.018, 0.018), color, Vector3(side * 0.2, 0.025, -0.02), Vector3(0, 0, side * 0.08), 0.45)
	_box(head, "GlassesBridge", Vector3(0.07, 0.018, 0.018), color, Vector3(0, 0.035, -0.18), Vector3.ZERO, 0.45)

static func _build_eyepatch(head: Node3D, color: Color) -> void:
	_ell(head, "Eyepatch", Vector3(0.075, 0.075, 0.025), color, Vector3(-0.095, 0.025, -0.18))
	_box(head, "EyepatchStrap", Vector3(0.34, 0.025, 0.018), color.darkened(0.15), Vector3(0, 0.08, 0.015), Vector3(0, 0, 0.04))

static func _build_beard(head: Node3D, style: String, color: Color) -> void:
	match style:
		"mustache":
			for side in [-1.0, 1.0]:
				_ell(head, "Mustache_%s" % str(side), Vector3(0.07, 0.035, 0.04), color, Vector3(side * 0.055, -0.085, -0.17), Vector3(0, 0, side * -0.12))
		"goatee":
			_ell(head, "Goatee", Vector3(0.055, 0.1, 0.055), color, Vector3(0, -0.18, -0.1))
			_ell(head, "GoateeTip", Vector3(0.035, 0.055, 0.04), color.darkened(0.12), Vector3(0, -0.28, -0.08))
		"full":
			_ell(head, "FullBeard", Vector3(0.14, 0.14, 0.09), color, Vector3(0, -0.16, -0.04))
			for side in [-1.0, 1.0]:
				_ell(head, "BeardSide_%s" % str(side), Vector3(0.065, 0.11, 0.07), color.darkened(0.08), Vector3(side * 0.11, -0.1, -0.02))
		_:
			_ell(head, "ShortBeard", Vector3(0.12, 0.07, 0.06), color, Vector3(0, -0.14, -0.08))
			for side in [-1.0, 1.0]:
				_ell(head, "BeardStubble_%s" % str(side), Vector3(0.05, 0.045, 0.04), color.darkened(0.12), Vector3(side * 0.11, -0.09, -0.04))

static func _build_face_mark(head: Node3D, mark: String) -> void:
	var tint := Color("#9A4F49")
	if mark == "freckles":
		for i in 6:
			var x := (float(i % 3) - 1.0) * 0.055
			var y := -0.015 + float(i / 3) * 0.035
			_ell(head, "Freckle_%d" % i, Vector3(0.012, 0.012, 0.008), Color("#A66D53"), Vector3(x, y, -0.184))
	elif mark == "scar":
		_box(head, "FaceScar", Vector3(0.018, 0.16, 0.012), tint, Vector3(0.1, 0.02, -0.184), Vector3(0, 0, -0.3))
	elif mark == "warpaint":
		_box(head, "WarpaintLeft", Vector3(0.025, 0.18, 0.012), Color("#A94D42"), Vector3(-0.13, 0.02, -0.184), Vector3(0, 0, 0.22))
		_box(head, "WarpaintRight", Vector3(0.025, 0.18, 0.012), Color("#A94D42"), Vector3(0.13, 0.02, -0.184), Vector3(0, 0, -0.22))

static func _build_ears(head: Node3D, style: String, color: Color) -> void:
	var root := Node3D.new()
	root.name = "CustomAppearanceEars"
	head.add_child(root)
	for side in [-1.0, 1.0]:
		if style == "bunny":
			_ell(root, "BunnyEar_%s" % str(side), Vector3(0.045, 0.23, 0.055), color, Vector3(side * 0.12, 0.3, 0.0), Vector3(0, 0, side * -0.14))
			_ell(root, "BunnyEarInner_%s" % str(side), Vector3(0.018, 0.15, 0.012), Color("#E99DAF"), Vector3(side * 0.12, 0.31, -0.045), Vector3(0, 0, side * -0.14))
		elif style == "elf":
			_cone(root, "ElfEar_%s" % str(side), 0.22, 0.075, color, Vector3(side * 0.2, 0.02, 0.0), Vector3(0, 0, side * -PI * 0.5))
		else:
			_ell(root, "CatEar_%s" % str(side), Vector3(0.075, 0.1, 0.055), color, Vector3(side * 0.14, 0.2, 0.0), Vector3(0, 0, side * -0.3))

static func _build_earrings(head: Node3D, metal_color: Color) -> void:
	for side in [-1.0, 1.0]:
		_ell(head, "CustomAppearanceEarring_%s" % str(side), Vector3(0.025, 0.035, 0.025), metal_color, Vector3(side * 0.19, -0.05, -0.05), Vector3.ZERO, 0.08)
		_ell(head, "EarringGem_%s" % str(side), Vector3(0.018, 0.018, 0.018), Color("#8FE6DF"), Vector3(side * 0.19, -0.1, -0.05), Vector3.ZERO, 0.35)

static func _build_necklace(body: Node3D, gem_color: Color) -> void:
	var ring := TorusMesh.new()
	ring.inner_radius = 0.12
	ring.outer_radius = 0.135
	ring.rings = 8
	ring.ring_segments = 16
	var mesh := MeshInstance3D.new()
	mesh.name = "CustomAppearanceNecklace"
	mesh.mesh = ring
	mesh.material_override = _mat(Color("#D9B86E"), 0.65, 0.28)
	mesh.position = Vector3(0, 0.62, -0.06)
	mesh.rotation.x = PI * 0.5
	body.add_child(mesh)
	_ell(body, "NecklaceGem", Vector3(0.035, 0.045, 0.025), gem_color, Vector3(0, 0.52, -0.17), Vector3.ZERO, 0.8)

static func _build_cape(body: Node3D, color: Color) -> void:
	var root := Node3D.new()
	root.name = "CustomAppearanceCape"
	root.position = Vector3(0, 0.58, 0.14)
	body.add_child(root)
	for side in [-1.0, 1.0]:
		_box(root, "CapePanel_%s" % str(side), Vector3(0.19, 0.68, 0.035), color, Vector3(side * 0.1, -0.34, 0.0), Vector3(0, 0, side * 0.06))
		_box(root, "CapeTrim_%s" % str(side), Vector3(0.025, 0.68, 0.045), color.lightened(0.22), Vector3(side * 0.19, -0.34, -0.01))
	_ell(root, "CapeClasp", Vector3(0.045, 0.04, 0.025), Color("#D9B86E"), Vector3(0, 0.0, -0.02), Vector3.ZERO, 0.15)

static func _build_shoulders(body: Node3D, color: Color) -> void:
	for side in [-1.0, 1.0]:
		_ell(body, "CustomAppearanceShoulder_%s" % str(side), Vector3(0.12, 0.08, 0.12), color, Vector3(side * 0.22, 0.58, 0), Vector3(0, 0, side * -0.2), 0.0)
		_cone(body, "ShoulderSpike_%s" % str(side), 0.13, 0.04, color.lightened(0.16), Vector3(side * 0.25, 0.69, 0), Vector3(0, 0, side * -0.25))

static func _build_backpack(body: Node3D, color: Color) -> void:
	var root := Node3D.new()
	root.name = "CustomAppearanceBackpack"
	root.position = Vector3(0, 0.35, 0.18)
	body.add_child(root)
	_box(root, "PackBody", Vector3(0.28, 0.36, 0.15), color, Vector3.ZERO)
	_box(root, "PackFlap", Vector3(0.3, 0.07, 0.17), color.lightened(0.15), Vector3(0, 0.18, -0.01))
	_box(root, "PackPocket", Vector3(0.14, 0.13, 0.025), color.darkened(0.18), Vector3(0, -0.06, -0.09))
	for side in [-1.0, 1.0]:
		_box(root, "PackStrap_%s" % str(side), Vector3(0.035, 0.4, 0.035), Color("#6A4A33"), Vector3(side * 0.11, 0, -0.04), Vector3(0, 0, side * -0.08))

static func _build_belt(body: Node3D, color: Color) -> void:
	_box(body, "CustomAppearanceBelt", Vector3(0.42, 0.06, 0.24), color, Vector3(0, 0.04, -0.01))
	_box(body, "BeltBuckle", Vector3(0.07, 0.07, 0.025), Color("#D9B86E"), Vector3(0, 0.04, -0.14), Vector3.ZERO, 0.65)
	_box(body, "BeltPouch", Vector3(0.12, 0.13, 0.08), color.darkened(0.18), Vector3(0.22, -0.02, 0.02), Vector3(0, 0, -0.08))

static func cache_status() -> Dictionary:
	return {"materials": _materials.size(), "sphere_meshes": _spheres.size(), "box_meshes": _boxes.size()}

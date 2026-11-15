# STATUS: QUILL EXPANSION
# SPEC: Cached low-poly equipment silhouettes for the existing item catalogue.
# Visual-only: item stats, slots, durability and inventory ownership remain in GameData/simulation.
class_name EquipmentModelFactory
extends RefCounted

static var _materials: Dictionary = {}
static var _boxes: Dictionary = {}
static var _spheres: Dictionary = {}
static var _cylinders: Dictionary = {}

static func supports_slot(slot: String) -> bool:
	return slot in ["head", "chest", "legs", "feet", "back", "shield", "offhand", "gloves", "hands", "neck", "waist", "ring", "accessory"]

static func slot_for(item_id: String, definition: Dictionary, fallback: String = "") -> String:
	var slot := str(definition.get("slot", fallback)).to_lower()
	if slot.is_empty():
		var id := item_id.to_lower()
		if "helmet" in id or "helm" in id or "cap" in id: slot = "head"
		elif "boot" in id or "sabatons" in id: slot = "feet"
		elif "greaves" in id or "pants" in id: slot = "legs"
		elif "shield" in id: slot = "shield"
		elif "vest" in id or "cuirass" in id or "plate" in id or "tunic" in id: slot = "chest"
	return slot

static func build(item_id: String, definition: Dictionary, slot: String, side: String = "") -> Node3D:
	var resolved := slot_for(item_id, definition, slot)
	if not supports_slot(resolved): return null
	var root := Node3D.new()
	root.name = "Equipment_" + item_id + "_" + resolved
	var palette := _palette(item_id, definition)
	match resolved:
		"head": _helmet(root, item_id, palette)
		"chest": _chest(root, item_id, palette)
		"legs": _legs(root, item_id, palette)
		"feet": _boots(root, item_id, palette)
		"back": _back(root, item_id, palette)
		"shield", "offhand": _shield(root, item_id, palette)
		"gloves", "hands": _gloves(root, item_id, palette, side)
		"neck": _neck(root, item_id, palette)
		"waist": _waist(root, item_id, palette)
		"ring": _ring(root, item_id, palette)
		"accessory": _accessory(root, item_id, palette)
	_decorate(root, item_id, palette, resolved)
	return root

static func _palette(item_id: String, definition: Dictionary) -> Dictionary:
	var id := item_id.to_lower()
	var primary := Color("#AEB8C5")
	var dark := Color("#657180")
	var trim := Color("#D7B86A")
	var glow := Color("#7EDBFF")
	var leather := Color("#765039")
	var metal := 0.48
	if "wood" in id or "hide" in id or "leather" in id:
		primary = Color("#9A704A"); dark = Color("#593B2A"); trim = Color("#D1A46C"); metal = 0.05
	elif "copper" in id:
		primary = Color("#C77A4C"); dark = Color("#78452F"); trim = Color("#F0B06A")
	elif "iron" in id:
		primary = Color("#AAB4C0"); dark = Color("#596473"); trim = Color("#D5DEE8")
	elif "steel" in id or "dawn" in id:
		primary = Color("#D6E0EB"); dark = Color("#77879A"); trim = Color("#F4D58B")
	elif "silver" in id:
		primary = Color("#E7EDF5"); dark = Color("#9DAABC"); trim = Color("#A9A0E6")
	elif "mythril" in id or "tide" in id:
		primary = Color("#82DAD4"); dark = Color("#327F83"); trim = Color("#C6FFF5"); glow = Color("#58F2E3")
	elif "storm" in id:
		primary = Color("#8DBBFA"); dark = Color("#3C5B93"); trim = Color("#E3F0FF"); glow = Color("#70B8FF")
	elif "titan" in id or "legend" in id:
		primary = Color("#E5BD59"); dark = Color("#65502A"); trim = Color("#FFF0B0"); glow = Color("#FFC95A")
	var rarity := str(definition.get("rarity", "common")).to_lower()
	var rare_glow := rarity in ["epic", "legendary", "mythic"] or "storm" in id or "titan" in id or "mythril" in id
	return {"primary": primary, "dark": dark, "trim": trim, "glow": glow, "leather": leather, "metal": metal, "emissive": rare_glow}

static func _mat(color: Color, metal: float = 0.0, rough: float = 0.55, glow: float = 0.0) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f|%.2f" % [color.to_html(), metal, rough, glow]
	if _materials.has(key): return _materials[key] as StandardMaterial3D
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metal
	material.roughness = rough
	material.metallic_specular = 0.55
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	if glow > 0.0:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = glow
	_materials[key] = material
	return material

static func _mesh(parent: Node3D, mesh: Mesh, material: Material, pos: Vector3, scale: Vector3 = Vector3.ONE, rot: Vector3 = Vector3.ZERO, mesh_name: String = "Part") -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = mesh_name
	instance.mesh = mesh
	instance.material_override = material
	instance.position = pos
	instance.scale = scale
	instance.rotation = rot
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance

static func _box_mesh(size: Vector3) -> BoxMesh:
	var key := "%s|%s|%s" % [size.x, size.y, size.z]
	if _boxes.has(key): return _boxes[key] as BoxMesh
	var mesh := BoxMesh.new()
	mesh.size = size
	_boxes[key] = mesh
	return mesh

static func _sphere_mesh() -> SphereMesh:
	if _spheres.has("unit"): return _spheres["unit"] as SphereMesh
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 14
	mesh.rings = 8
	_spheres["unit"] = mesh
	return mesh

static func _cylinder_mesh(radius_top: float, radius_bottom: float, height: float, segments: int = 10) -> CylinderMesh:
	var key := "%.3f|%.3f|%.3f|%d" % [radius_top, radius_bottom, height, segments]
	if _cylinders.has(key): return _cylinders[key] as CylinderMesh
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius_top
	mesh.bottom_radius = radius_bottom
	mesh.height = height
	mesh.radial_segments = segments
	mesh.rings = 1
	_cylinders[key] = mesh
	return mesh

static func _box(parent: Node3D, size: Vector3, color: Color, pos: Vector3, rot: Vector3 = Vector3.ZERO, metal: float = 0.0, glow: float = 0.0, name: String = "Plate") -> MeshInstance3D:
	return _mesh(parent, _box_mesh(size), _mat(color, metal, 0.48, glow), pos, Vector3.ONE, rot, name)

static func _ell(parent: Node3D, radii: Vector3, color: Color, pos: Vector3, rot: Vector3 = Vector3.ZERO, metal: float = 0.0, glow: float = 0.0, name: String = "Trim") -> MeshInstance3D:
	return _mesh(parent, _sphere_mesh(), _mat(color, metal, 0.4, glow), pos, radii * 2.0, rot, name)

static func _cyl(parent: Node3D, radius_top: float, radius_bottom: float, height: float, color: Color, pos: Vector3, rot: Vector3 = Vector3.ZERO, metal: float = 0.0, glow: float = 0.0, name: String = "Band") -> MeshInstance3D:
	return _mesh(parent, _cylinder_mesh(radius_top, radius_bottom, height), _mat(color, metal, 0.42, glow), pos, Vector3.ONE, rot, name)

static func _gem(parent: Node3D, palette: Dictionary, pos: Vector3, size: float = 0.075) -> void:
	var gem_color: Color = palette["glow"]
	_cyl(parent, 0.0, size, size * 1.8, gem_color, pos, Vector3.ZERO, 0.35, 1.5 if palette["emissive"] else 0.15, "Gem")
	_ell(parent, Vector3(size * 0.38, size * 0.38, size * 0.38), Color.WHITE, pos + Vector3(0, size * 0.35, -size * 0.28), Vector3.ZERO, 0.15, 0.6, "GemHighlight")

static func _rim(parent: Node3D, palette: Dictionary, y: float, width: float, z: float = 0.0) -> void:
	_box(parent, Vector3(width, 0.035, 0.035), palette["trim"], Vector3(0, y, z), Vector3.ZERO, 0.55, 0.0, "Rim")

static func _helmet(root: Node3D, item_id: String, p: Dictionary) -> void:
	var primary: Color = p["primary"]
	var dark: Color = p["dark"]
	var trim: Color = p["trim"]
	var glow := 0.8 if p["emissive"] else 0.0
	_ell(root, Vector3(0.17, 0.15, 0.16), primary, Vector3(0, 0.19, 0), Vector3.ZERO, p["metal"], glow, "HelmetShell")
	_ell(root, Vector3(0.176, 0.045, 0.164), dark, Vector3(0, 0.105, 0.015), Vector3.ZERO, p["metal"], 0.0, "NeckGuard")
	_box(root, Vector3(0.31, 0.055, 0.06), trim, Vector3(0, 0.12, -0.115), Vector3.ZERO, p["metal"], 0.0, "BrowRim")
	_box(root, Vector3(0.24, 0.025, 0.018), p["glow"], Vector3(0, 0.09, -0.15), Vector3.ZERO, 0.2, glow, "Visor")
	for side in [-1.0, 1.0]:
		_box(root, Vector3(0.055, 0.14, 0.12), dark, Vector3(side * 0.145, 0.02, 0.015), Vector3(0, 0, side * -0.08), p["metal"], 0.0, "CheekGuard")
		_cyl(root, 0.025, 0.025, 0.05, trim, Vector3(side * 0.15, 0.12, -0.03), Vector3(0, 0, PI * 0.5), p["metal"], 0.0, "Rivet")
	if "copper" in item_id or "horn" in item_id or "drake" in item_id:
		for side in [-1.0, 1.0]:
			_cyl(root, 0.0, 0.035, 0.22, trim, Vector3(side * 0.115, 0.31, 0.02), Vector3(0, 0, side * -0.45), p["metal"], glow, "Horn")
	if "crown" in item_id or "royal" in item_id:
		for i in 5:
			var x := (float(i) - 2.0) * 0.065
			_cyl(root, 0.0, 0.018, 0.13 + float(2 - abs(i - 2)) * 0.035, trim, Vector3(x, 0.33, 0), Vector3.ZERO, p["metal"], glow, "CrownSpike")
	_gem(root, p, Vector3(0, 0.22, -0.155), 0.045)

static func _chest(root: Node3D, item_id: String, p: Dictionary) -> void:
	var primary: Color = p["primary"]
	var dark: Color = p["dark"]
	var trim: Color = p["trim"]
	var glow := 0.7 if p["emissive"] else 0.0
	_ell(root, Vector3(0.205, 0.245, 0.145), primary, Vector3(0, 0.39, -0.015), Vector3.ZERO, p["metal"], glow, "Breastplate")
	_box(root, Vector3(0.08, 0.28, 0.025), dark, Vector3(0, 0.39, -0.15), Vector3.ZERO, p["metal"], 0.0, "Spine")
	_box(root, Vector3(0.27, 0.045, 0.025), trim, Vector3(0, 0.58, -0.125), Vector3.ZERO, p["metal"], 0.0, "Collar")
	for side in [-1.0, 1.0]:
		_ell(root, Vector3(0.105, 0.075, 0.115), primary.lightened(0.08), Vector3(side * 0.21, 0.56, 0), Vector3(0, 0, side * -0.22), p["metal"], glow, "Shoulder")
		_box(root, Vector3(0.055, 0.19, 0.035), trim, Vector3(side * 0.105, 0.39, -0.145), Vector3(0, 0, side * 0.08), p["metal"], 0.0, "RibTrim")
		_cyl(root, 0.018, 0.018, 0.035, trim, Vector3(side * 0.14, 0.34, -0.16), Vector3(PI * 0.5, 0, 0), p["metal"], 0.0, "Rivet")
	_gem(root, p, Vector3(0, 0.43, -0.17), 0.065)
	if "dawn" in item_id or "titan" in item_id or "legend" in item_id:
		for row in 3:
			_box(root, Vector3(0.3 - float(row) * 0.035, 0.025, 0.02), trim, Vector3(0, 0.2 + float(row) * 0.07, -0.15), Vector3.ZERO, p["metal"], glow * 0.3, "Segment")

static func _legs(root: Node3D, item_id: String, p: Dictionary) -> void:
	for side in [-1.0, 1.0]:
		var x := side * 0.11
		_ell(root, Vector3(0.105, 0.16, 0.12), p["primary"], Vector3(x, 0.67, 0), Vector3(0, 0, side * -0.05), p["metal"], 0.0, "ThighPlate")
		_ell(root, Vector3(0.072, 0.075, 0.095), p["trim"], Vector3(x, 0.47, -0.04), Vector3.ZERO, p["metal"], 0.0, "KneeGuard")
		_box(root, Vector3(0.105, 0.08, 0.04), p["dark"], Vector3(x, 0.32, -0.045), Vector3.ZERO, p["metal"], 0.0, "ShinPlate")
		_box(root, Vector3(0.085, 0.025, 0.045), p["trim"], Vector3(x, 0.36, -0.07), Vector3.ZERO, p["metal"], 0.0, "ShinRim")

static func _boots(root: Node3D, item_id: String, p: Dictionary) -> void:
	for side in [-1.0, 1.0]:
		var x := side * 0.11
		_ell(root, Vector3(0.075, 0.075, 0.13), p["dark"], Vector3(x, 0.16, -0.045), Vector3.ZERO, p["metal"], 0.0, "BootToe")
		_box(root, Vector3(0.11, 0.12, 0.15), p["primary"], Vector3(x, 0.22, 0.005), Vector3.ZERO, p["metal"], 0.0, "BootCuff")
		_box(root, Vector3(0.12, 0.025, 0.18), p["trim"], Vector3(x, 0.28, 0.0), Vector3.ZERO, p["metal"], 0.0, "BootStrap")
		_cyl(root, 0.012, 0.012, 0.04, p["glow"], Vector3(x, 0.22, -0.08), Vector3(PI * 0.5, 0, 0), 0.15, 0.25 if p["emissive"] else 0.0, "BootRune")

static func _back(root: Node3D, item_id: String, p: Dictionary) -> void:
	if "quiver" in item_id or "bow" in item_id:
		_cyl(root, 0.055, 0.075, 0.48, p["leather"], Vector3(0.07, 0.36, 0.16), Vector3(0, 0, -0.32), 0.05, 0.0, "Quiver")
		for i in 5:
			var x := 0.035 + float(i % 2) * 0.055
			_cyl(root, 0.004, 0.004, 0.26, p["trim"], Vector3(x, 0.62, 0.14 + float(i / 2) * 0.025), Vector3.ZERO, 0.1, 0.0, "ArrowShaft")
			_cyl(root, 0.015, 0.0, 0.05, Color("#C85A52"), Vector3(x, 0.77, 0.14 + float(i / 2) * 0.025), Vector3.ZERO, 0.0, 0.0, "Fletching")
	else:
		_box(root, Vector3(0.31, 0.39, 0.14), p["primary"], Vector3(0, 0.38, 0.16), Vector3.ZERO, p["metal"], 0.0, "PackBody")
		_box(root, Vector3(0.23, 0.045, 0.025), p["trim"], Vector3(0, 0.48, 0.235), Vector3.ZERO, p["metal"], 0.0, "PackFlap")
		_box(root, Vector3(0.12, 0.09, 0.025), p["dark"], Vector3(0, 0.22, 0.235), Vector3.ZERO, p["metal"], 0.0, "PackPocket")
		for side in [-1.0, 1.0]:
			_box(root, Vector3(0.035, 0.42, 0.025), p["leather"], Vector3(side * 0.105, 0.38, 0.08), Vector3(0, 0, side * -0.12), 0.0, 0.0, "Strap")
	if "cape" in item_id or "mantle" in item_id:
		for side in [-1.0, 1.0]:
			_box(root, Vector3(0.18, 0.68, 0.035), p["primary"], Vector3(side * 0.09, 0.0, 0.22), Vector3(side * 0.05, 0, 0), 0.0, 0.0, "CapePanel")
		_box(root, Vector3(0.26, 0.04, 0.04), p["trim"], Vector3(0, 0.34, 0.2), Vector3.ZERO, p["metal"], 0.0, "CapeClasp")

static func _shield(root: Node3D, item_id: String, p: Dictionary) -> void:
	var primary: Color = p["primary"]
	var trim: Color = p["trim"]
	_ell(root, Vector3(0.24, 0.31, 0.055), p["dark"], Vector3(0, -0.24, -0.14), Vector3.ZERO, p["metal"], 0.0, "ShieldBacking")
	_ell(root, Vector3(0.215, 0.285, 0.04), primary, Vector3(0, -0.23, -0.18), Vector3.ZERO, p["metal"], 0.0, "ShieldFace")
	_box(root, Vector3(0.045, 0.48, 0.025), trim, Vector3(0, -0.23, -0.22), Vector3.ZERO, p["metal"], 0.0, "ShieldSpine")
	_box(root, Vector3(0.34, 0.035, 0.03), trim, Vector3(0, -0.23, -0.22), Vector3.ZERO, p["metal"], 0.0, "ShieldCrossbar")
	_gem(root, p, Vector3(0, -0.23, -0.24), 0.07)
	for side in [-1.0, 1.0]:
		_cyl(root, 0.02, 0.02, 0.04, trim, Vector3(side * 0.18, -0.23, -0.21), Vector3(PI * 0.5, 0, 0), p["metal"], 0.0, "ShieldRivet")

static func _gloves(root: Node3D, item_id: String, p: Dictionary, side: String) -> void:
	_ell(root, Vector3(0.065, 0.075, 0.07), p["primary"], Vector3(0, -0.57, -0.02), Vector3.ZERO, p["metal"], 0.0, "Gauntlet")
	_box(root, Vector3(0.13, 0.06, 0.1), p["dark"], Vector3(0, -0.48, 0), Vector3.ZERO, p["metal"], 0.0, "WristGuard")
	_box(root, Vector3(0.09, 0.025, 0.02), p["trim"], Vector3(0, -0.51, -0.065), Vector3.ZERO, p["metal"], 0.0, "WristRim")
	for finger in 4:
		var x := (float(finger) - 1.5) * 0.026
		_box(root, Vector3(0.018, 0.055, 0.022), p["primary"], Vector3(x, -0.62, -0.04), Vector3.ZERO, p["metal"], 0.0, "FingerPlate")

static func _neck(root: Node3D, item_id: String, p: Dictionary) -> void:
	_cyl(root, 0.078, 0.078, 0.07, p["primary"], Vector3(0, 0.65, 0), Vector3.ZERO, p["metal"], 0.0, "Collar")
	_cyl(root, 0.025, 0.025, 0.08, p["trim"], Vector3(0, 0.57, -0.02), Vector3(0, 0, 0.4), p["metal"], 0.0, "PendantChain")
	_gem(root, p, Vector3(0, 0.48, -0.11), 0.045)

static func _waist(root: Node3D, item_id: String, p: Dictionary) -> void:
	_cyl(root, 0.17, 0.17, 0.07, p["leather"], Vector3(0, 0.04, 0), Vector3.ZERO, 0.05, 0.0, "Belt")
	_box(root, Vector3(0.07, 0.07, 0.025), p["trim"], Vector3(0, 0.04, -0.17), Vector3.ZERO, p["metal"], 0.0, "Buckle")
	for side in [-1.0, 1.0]:
		_box(root, Vector3(0.09, 0.11, 0.08), p["primary"], Vector3(side * 0.18, -0.015, 0.015), Vector3(0, 0, side * -0.12), p["metal"], 0.0, "Pouch")

static func _ring(root: Node3D, item_id: String, p: Dictionary) -> void:
	_cyl(root, 0.025, 0.025, 0.018, p["trim"], Vector3(0, 0, 0), Vector3.ZERO, 0.72, 0.0, "RingBand")
	_gem(root, p, Vector3(0, 0.018, -0.015), 0.022)

static func _accessory(root: Node3D, item_id: String, p: Dictionary) -> void:
	if "wing" in item_id:
		for side in [-1.0, 1.0]:
			_ell(root, Vector3(0.08, 0.22, 0.045), p["primary"], Vector3(side * 0.22, 0.38, 0.14), Vector3(0, 0, side * -0.45), p["metal"], 0.0, "WingRoot")
			for feather in 3:
				_box(root, Vector3(0.055, 0.24, 0.025), p["trim"], Vector3(side * (0.2 + float(feather) * 0.07), 0.2 - float(feather) * 0.06, 0.12), Vector3(0, 0, side * -0.55), p["metal"], 0.0, "WingFeather")
	else:
		_gem(root, p, Vector3(0, 0.35, -0.16), 0.08)
		_cyl(root, 0.06, 0.06, 0.025, p["trim"], Vector3(0, 0.27, -0.12), Vector3.ZERO, p["metal"], 0.0, "Brooch")
		for side in [-1.0, 1.0]:
			_box(root, Vector3(0.035, 0.16, 0.025), p["primary"], Vector3(side * 0.12, 0.18, 0.1), Vector3(0, 0, side * 0.4), p["metal"], 0.0, "AccessoryRibbon")

## Shared tier motifs keep related armour sets visually coherent without duplicating full models.
static func _decorate(root: Node3D, item_id: String, p: Dictionary, slot: String) -> void:
	var id := item_id.to_lower()
	var trim: Color = p["trim"]
	var glow: Color = p["glow"]
	var energy := 0.8 if p["emissive"] else 0.0
	if "dragon" in id or "drake" in id or "wyrm" in id:
		_scale_pattern(root, trim, slot)
	if "storm" in id:
		_lightning_etch(root, glow, slot, energy)
	elif "tide" in id or "tidecaller" in id:
		_wave_etch(root, glow, slot, energy)
	elif "frost" in id or "glacial" in id:
		_ice_crystals(root, glow, slot, energy)
	elif "titan" in id or "legend" in id:
		_spike_row(root, trim, slot)
	if p["emissive"]:
		_rune_mark(root, glow, slot, energy)
	if "royal" in id or "crown" in id:
		_crown_jewels(root, trim, slot)

static func _rune_mark(root: Node3D, color: Color, slot: String, energy: float) -> void:
	var z := -0.19 if slot in ["chest", "shield", "accessory"] else -0.17
	var y := 0.42 if slot == "chest" else (0.18 if slot == "head" else 0.0)
	for i in 3:
		var width := 0.035 if i != 1 else 0.065
		_box(root, Vector3(width, 0.018, 0.012), color, Vector3(0, y + (float(i) - 1.0) * 0.055, z), Vector3(0, 0, 0.28 if i % 2 == 0 else -0.28), 0.1, energy * 0.5, "RuneEtching")

static func _scale_pattern(root: Node3D, color: Color, slot: String) -> void:
	if slot == "chest":
		for row in 3:
			for side in [-1.0, 1.0]:
				_ell(root, Vector3(0.045, 0.035, 0.018), color, Vector3(side * (0.12 - float(row) * 0.018), 0.28 + float(row) * 0.075, -0.157), Vector3(0, 0, side * 0.25), 0.1, 0.0, "DragonScale")
	elif slot == "head":
		for side in [-1.0, 1.0]:
			_cyl(root, 0.0, 0.025, 0.12, color, Vector3(side * 0.12, 0.28, -0.02), Vector3(0, 0, side * -0.4), 0.6, 0.0, "ScaleHorn")
	elif slot == "shield":
		for i in 5:
			_ell(root, Vector3(0.045, 0.045, 0.012), color, Vector3((float(i) - 2.0) * 0.075, -0.23 + absf(float(i) - 2.0) * 0.045, -0.245), Vector3.ZERO, 0.0, 0.0, "ScalePlate")

static func _lightning_etch(root: Node3D, color: Color, slot: String, energy: float) -> void:
	if slot in ["chest", "shield"]:
		for side in [-1.0, 1.0]:
			_box(root, Vector3(0.025, 0.16, 0.014), color, Vector3(side * 0.09, 0.42, -0.18), Vector3(0, 0, side * 0.28), 0.0, energy, "LightningEtch")
			_box(root, Vector3(0.02, 0.12, 0.014), color.lightened(0.15), Vector3(side * 0.14, 0.35, -0.18), Vector3(0, 0, -side * 0.3), 0.0, energy, "LightningFork")
	elif slot == "head":
		_cylinder(root, 0.0, 0.025, 0.16, color, Vector3(0, 0.34, -0.04), Vector3(0, 0, PI), 0.6, energy, "StormCrest")

static func _wave_etch(root: Node3D, color: Color, slot: String, energy: float) -> void:
	var z := -0.18 if slot in ["chest", "shield", "accessory"] else -0.12
	var y := 0.36 if slot == "chest" else -0.2
	for row in 2:
		for i in 4:
			var x := (float(i) - 1.5) * 0.075
			_box(root, Vector3(0.035, 0.014, 0.012), color, Vector3(x, y + float(row) * 0.07 + sin(float(i) * 1.1) * 0.025, z), Vector3(0, 0, 0.2 if i % 2 == 0 else -0.2), 0.0, energy, "TideEtch")

static func _ice_crystals(root: Node3D, color: Color, slot: String, energy: float) -> void:
	if slot in ["head", "chest", "shield"]:
		for side in [-1.0, 1.0]:
			_cylinder(root, 0.0, 0.028, 0.18, color, Vector3(side * 0.16, 0.48, -0.1), Vector3(0, 0, side * -0.35), 0.6, energy, "IceShard")
			_ell(root, Vector3(0.035, 0.035, 0.035), color.lightened(0.3), Vector3(side * 0.13, 0.4, -0.17), Vector3.ZERO, energy, "FrostSocket")

static func _spike_row(root: Node3D, color: Color, slot: String) -> void:
	if slot == "chest":
		for side in [-1.0, 1.0]:
			for i in 2:
				_cylinder(root, 0.0, 0.035, 0.16, color, Vector3(side * (0.22 + float(i) * 0.04), 0.58, -0.02), Vector3(0, 0, side * -0.5), 0.6, 0.0, "TitanShoulderSpike")
	elif slot == "shield":
		for i in 3:
			_cylinder(root, 0.0, 0.025, 0.12, color, Vector3((float(i) - 1.0) * 0.14, 0.15, -0.22), Vector3(0, 0, 0), 0.6, 0.0, "ShieldSpike")

static func _crown_jewels(root: Node3D, color: Color, slot: String) -> void:
	if slot == "head":
		for side in [-1.0, 1.0]:
			_ell(root, Vector3(0.025, 0.035, 0.025), color, Vector3(side * 0.14, 0.26, -0.14), Vector3.ZERO, 0.25, 0.0, "RoyalGem")
	elif slot == "chest":
		_ell(root, Vector3(0.035, 0.045, 0.02), color, Vector3(0, 0.62, -0.16), Vector3.ZERO, 0.2, 0.0, "RoyalEmblem")

## Cache stats for debug overlays and mobile allocation checks.
static func cache_status() -> Dictionary:
	return {"materials": _materials.size(), "boxes": _boxes.size(), "spheres": _spheres.size(), "cylinders": _cylinders.size()}

static func clear_unused_cache() -> void:
	# Resource references held by existing MeshInstances remain valid after cache clear.
	_materials.clear()
	_boxes.clear()
	_spheres.clear()
	_cylinders.clear()

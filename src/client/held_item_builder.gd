# STATUS: DONE
# PHASE: 7
# DEPENDS: data/items.json
# SPEC: Procedural 3D models of equipped tools/weapons in the character's right hand.
#   Grip at origin, working end along +Y. Layered parts and better materials for clearer silhouette.
class_name HeldItemBuilder
extends RefCounted

static func _mat(col: Color, metal: bool = false, rough: float = -1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = (0.32 if metal else 0.82) if rough < 0.0 else rough
	m.metallic = 0.72 if metal else 0.0
	m.metallic_specular = 0.55 if metal else 0.25
	return m

static func _box(parent: Node3D, size: Vector3, mat: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

static func _cyl(parent: Node3D, r_top: float, r_bot: float, h: float, mat: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO, segs: int = 10) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = segs
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

static func _sphere(parent: Node3D, r: float, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 12
	sm.rings = 8
	mi.mesh = sm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi

static func metal_color(item_id: String) -> Color:
	if item_id.begins_with("copper"): return Color("#C8773B")
	if item_id.begins_with("iron"): return Color("#A9B0BC")
	if item_id.begins_with("steel") or item_id.begins_with("war") or item_id.begins_with("hunter"): return Color("#D8E4F0")
	if item_id.begins_with("stone") or item_id.begins_with("wooden"): return Color("#8D9098")
	if item_id.begins_with("gold"): return Color("#E8C04A")
	return Color("#B0B4BA")

static func build(item_id: String, def: Dictionary) -> Node3D:
	if item_id.is_empty() or def.is_empty():
		return null
	var dedicated := WeaponModels.make(item_id, def)
	if dedicated != null:
		return dedicated
	var root := Node3D.new()
	root.name = "Held_" + item_id
	var wood := _mat(Color("#8A5A32"), false, 0.78)
	var dark := _mat(Color("#5E3C20"), false, 0.85)
	var metal := _mat(metal_color(item_id), true)
	var metal_hi := _mat(metal_color(item_id).lightened(0.22), true, 0.25)
	var leather := _mat(Color("#4A3426"), false, 0.7)
	var is_ranged := bool(def.get("ranged", false))
	var tool_kind := str(def.get("tool", ""))

	if item_id == "torch":
		_cyl(root, 0.028, 0.034, 0.52, wood, Vector3(0, 0.2, 0), Vector3.ZERO, 8)
		_cyl(root, 0.04, 0.04, 0.06, dark, Vector3(0, 0.48, 0), Vector3.ZERO, 8)
		var flame := _mat(Color("#FF8A1F"), false, 0.4)
		flame.emission_enabled = true
		flame.emission = Color("#FF7A10")
		flame.emission_energy_multiplier = 2.2
		_cyl(root, 0.0, 0.09, 0.28, flame, Vector3(0, 0.62, 0), Vector3.ZERO, 8)
		var core := _mat(Color("#FFE080"), false, 0.3)
		core.emission_enabled = true
		core.emission = Color("#FFEEAA")
		core.emission_energy_multiplier = 2.5
		_sphere(root, 0.07, core, Vector3(0, 0.72, 0))
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.55, 0.2)
		light.omni_range = 8.0
		light.position = Vector3(0, 0.7, 0)
		root.add_child(light)

	elif is_ranged or "crossbow" in item_id or "bow" in item_id:
		if "crossbow" in item_id:
			_box(root, Vector3(0.07, 0.58, 0.09), wood, Vector3(0, 0.18, 0))
			_box(root, Vector3(0.055, 0.12, 0.07), leather, Vector3(0, -0.08, 0))
			_box(root, Vector3(0.62, 0.045, 0.05), dark, Vector3(0, 0.44, 0.0))
			_box(root, Vector3(0.14, 0.055, 0.065), metal, Vector3(0, 0.44, 0.0))
			_box(root, Vector3(0.04, 0.05, 0.04), metal, Vector3(0.30, 0.44, 0.0))
			_box(root, Vector3(0.04, 0.05, 0.04), metal, Vector3(-0.30, 0.44, 0.0))
			_box(root, Vector3(0.52, 0.008, 0.008), _mat(Color("#E8E0D0"), false, 0.5), Vector3(0, 0.44, 0.12))
			_box(root, Vector3(0.045, 0.09, 0.05), leather, Vector3(0, 0.06, -0.03))
			_box(root, Vector3(0.08, 0.02, 0.04), metal, Vector3(0, -0.14, 0.0))
		else:
			for s in [-1.0, 1.0]:
				_box(root, Vector3(0.032, 0.40, 0.038), wood, Vector3(0, 0.20 * s, 0.02), Vector3(0.38 * s, 0, 0))
				_box(root, Vector3(0.028, 0.18, 0.032), dark, Vector3(0, 0.38 * s, 0.04), Vector3(0.55 * s, 0, 0))
			_box(root, Vector3(0.05, 0.14, 0.06), leather, Vector3(0, 0, 0))
			_box(root, Vector3(0.008, 0.78, 0.008), _mat(Color("#EEE8D0"), false, 0.45), Vector3(0, 0, 0.12))
		root.rotation = Vector3.ZERO

	elif tool_kind == "axe" or item_id.ends_with("axe"):
		_cyl(root, 0.02, 0.026, 0.82, wood, Vector3(0, 0.24, 0), Vector3.ZERO, 10)
		_cyl(root, 0.032, 0.032, 0.09, dark, Vector3(0, -0.14, 0), Vector3.ZERO, 10)
		_box(root, Vector3(0.065, 0.24, 0.34), metal, Vector3(0, 0.55, -0.12))
		_box(root, Vector3(0.045, 0.14, 0.09), metal_hi, Vector3(0, 0.60, -0.30))
		if item_id == "war_axe" or "war" in item_id:
			_box(root, Vector3(0.065, 0.24, 0.30), metal, Vector3(0, 0.55, 0.12))
			_box(root, Vector3(0.04, 0.12, 0.08), metal_hi, Vector3(0, 0.60, 0.28))
		_box(root, Vector3(0.075, 0.075, 0.075), dark, Vector3(0, 0.55, 0.0))

	elif tool_kind == "pickaxe" or item_id.ends_with("pickaxe"):
		_cyl(root, 0.022, 0.028, 0.82, wood, Vector3(0, 0.22, 0), Vector3.ZERO, 10)
		_cyl(root, 0.03, 0.03, 0.08, dark, Vector3(0, -0.14, 0), Vector3.ZERO, 8)
		_box(root, Vector3(0.055, 0.08, 0.62), metal, Vector3(0, 0.58, 0))
		_box(root, Vector3(0.045, 0.055, 0.16), metal, Vector3(0, 0.58, 0.38), Vector3(0.55, 0, 0))
		_box(root, Vector3(0.045, 0.055, 0.16), metal, Vector3(0, 0.58, -0.38), Vector3(-0.55, 0, 0))
		_box(root, Vector3(0.03, 0.04, 0.06), metal_hi, Vector3(0, 0.58, 0.48), Vector3(0.7, 0, 0))
		_box(root, Vector3(0.03, 0.04, 0.06), metal_hi, Vector3(0, 0.58, -0.48), Vector3(-0.7, 0, 0))

	elif tool_kind == "sickle" or item_id.ends_with("sickle"):
		_cyl(root, 0.022, 0.028, 0.42, wood, Vector3(0, 0.12, 0), Vector3.ZERO, 8)
		_box(root, Vector3(0.028, 0.05, 0.32), metal, Vector3(0, 0.36, -0.12), Vector3(-0.55, 0, 0))
		_box(root, Vector3(0.025, 0.045, 0.22), metal_hi, Vector3(0, 0.48, -0.28), Vector3(-1.15, 0, 0))

	elif item_id.ends_with("spear"):
		_cyl(root, 0.02, 0.024, 1.55, wood, Vector3(0, 0.48, 0), Vector3.ZERO, 10)
		_cyl(root, 0.0, 0.06, 0.32, metal, Vector3(0, 1.35, 0), Vector3.ZERO, 8)
		_cyl(root, 0.03, 0.03, 0.06, dark, Vector3(0, 1.12, 0), Vector3.ZERO, 8)
		_cyl(root, 0.028, 0.028, 0.05, leather, Vector3(0, 0.05, 0), Vector3.ZERO, 8)

	elif item_id.ends_with("club"):
		_cyl(root, 0.028, 0.024, 0.42, wood, Vector3(0, 0.12, 0), Vector3.ZERO, 8)
		_cyl(root, 0.11, 0.07, 0.38, _mat(Color("#7C7F86"), false, 0.75), Vector3(0, 0.48, 0), Vector3.ZERO, 10)
		_sphere(root, 0.09, _mat(Color("#6A6D74"), false, 0.7), Vector3(0, 0.70, 0))

	elif item_id.ends_with("sword"):
		_cyl(root, 0.016, 0.02, 0.24, leather, Vector3(0, 0.0, 0), Vector3.ZERO, 10)
		_box(root, Vector3(0.065, 0.04, 0.30), dark, Vector3(0, 0.14, 0))
		_box(root, Vector3(0.035, 0.035, 0.09), metal, Vector3(0, 0.14, 0.17))
		_box(root, Vector3(0.035, 0.035, 0.09), metal, Vector3(0, 0.14, -0.17))
		_box(root, Vector3(0.016, 0.78, 0.07), metal, Vector3(0, 0.55, 0))
		_box(root, Vector3(0.008, 0.70, 0.022), metal_hi, Vector3(0, 0.53, -0.028))
		_cyl(root, 0.0, 0.035, 0.14, metal, Vector3(0, 0.98, 0), Vector3.ZERO, 8)
		_cyl(root, 0.03, 0.022, 0.07, metal, Vector3(0, -0.14, 0), Vector3.ZERO, 10)
		_sphere(root, 0.028, metal_hi, Vector3(0, -0.18, 0))

	elif str(def.get("category", "")) == "weapon":
		_cyl(root, 0.022, 0.028, 0.62, wood, Vector3(0, 0.2, 0), Vector3.ZERO, 8)
		_box(root, Vector3(0.09, 0.14, 0.09), metal, Vector3(0, 0.58, 0))
	else:
		root.queue_free()
		return null
	return root

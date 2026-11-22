# STATUS: DONE
# PHASE: 6
# DEPENDS: client/held_item_builder.gd (fallback)
# SPEC: Detailed procedural models for held weapons and tools. Blades, axe heads, spear leaves and sickles are real
#   bevelled slab meshes (flat faces with sharpened edges) instead of boxes; bows have curved limbs, string and
#   wrapped grips; high-tier weapons (mythril, storm, titan, legend) carry glow and ornament.
# CONVENTION: grip at the origin, working end along +Y, blade faces +-X, cutting edge toward -Z (bow string toward +Z).
# API:
#   static func make(item_id: String, def: Dictionary) -> Node3D   # null when the item has no dedicated model
class_name WeaponModels
extends RefCounted

static var _mats: Dictionary = {}

# ---------------------------------------------------------------------------
# Materials & primitives
# ---------------------------------------------------------------------------

static func _m(col: Color, metal: float = 0.0, rough: float = 0.8, glow: float = 0.0, glow_col: Color = Color(0, 0, 0, 0)) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f|%.2f|%s" % [col.to_html(), metal, rough, glow, glow_col.to_html()]
	if _mats.has(key): return _mats[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = metal
	m.metallic_specular = 0.6
	m.roughness = rough
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = glow_col if glow_col.a > 0.0 else col
		m.emission_energy_multiplier = glow
	_mats[key] = m
	return m

static func _cyl(parent: Node3D, r_top: float, r_bot: float, h: float, mat: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO, segs: int = 10) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = segs
	cm.rings = 1
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

static func _ell(parent: Node3D, radii: Vector3, mat: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	sm.radial_segments = 14
	sm.rings = 7
	var mi := MeshInstance3D.new()
	mi.mesh = sm
	mi.scale = radii * 2.0
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

static func _box(parent: Node3D, size: Vector3, mat: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

## Flat bevelled slab. poly is in (u, v) -> (Z, Y); thickness along X. The outer outline sits at x=0 (the edge) and a
## shrunk copy sits at x=+-thick, which gives a sharpened edge on every side.
static func _slab(poly: PackedVector2Array, thick: float, bevel: float = 0.55) -> ArrayMesh:
	var c := Vector2.ZERO
	for p in poly: c += p
	c /= float(poly.size())
	var inner := PackedVector2Array()
	for p in poly: inner.append(c + (p - c) * bevel)
	var tris := Geometry2D.triangulate_polygon(inner)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for sgn in [1.0, -1.0]:
		var x: float = thick * float(sgn)
		for k in range(0, tris.size(), 3):
			var idx: Array = [tris[k], tris[k + 1], tris[k + 2]]
			if sgn < 0.0: idx = [tris[k], tris[k + 2], tris[k + 1]]
			for i in idx: st.add_vertex(Vector3(x, inner[i].y, inner[i].x))
		var n := poly.size()
		for i in n:
			var j := (i + 1) % n
			var a := Vector3(0, poly[i].y, poly[i].x); var b := Vector3(0, poly[j].y, poly[j].x)
			var ia := Vector3(x, inner[i].y, inner[i].x); var ib := Vector3(x, inner[j].y, inner[j].x)
			if sgn > 0.0:
				for v in [a, b, ib, a, ib, ia]: st.add_vertex(v)
			else:
				for v in [a, ib, b, a, ia, ib]: st.add_vertex(v)
	st.generate_normals()
	return st.commit()

static func _slab_node(parent: Node3D, poly: PackedVector2Array, thick: float, mat: Material, pos: Vector3 = Vector3.ZERO, rot: Vector3 = Vector3.ZERO, bevel: float = 0.55) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _slab(poly, thick, bevel)
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

## Blade outline from y=0 to y=L. Optional sideways curve (saber) and tip shape.
static func _blade_poly(L: float, w: float, taper_from: float = 0.72, curve: float = 0.0, tip_w: float = 0.08, flare: float = 0.0) -> PackedVector2Array:
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	var steps := 10
	for i in range(steps + 1):
		var t := float(i) / float(steps)
		var y := L * t
		var width := w
		if t > taper_from: width = lerpf(w, w * tip_w, pow((t - taper_from) / (1.0 - taper_from), 1.4))
		width += flare * sin(t * PI)
		var off := curve * t * t * L
		left.append(Vector2(off - width, y))
		right.append(Vector2(off + width, y))
	var poly := PackedVector2Array()
	for p in left: poly.append(p)
	var tip_off := curve * L
	poly.append(Vector2(tip_off, L * 1.04))
	for i in range(right.size() - 1, -1, -1): poly.append(right[i])
	return poly

# ---------------------------------------------------------------------------
# Tier styling
# ---------------------------------------------------------------------------

static func _tier(id: String) -> Dictionary:
	var t := {"metal": Color("#A9B0BC"), "dark": Color("#6F7480"), "rough": 0.3, "glow": 0.0, "glow_col": Color(0, 0, 0, 0), "trim": Color("#8A6A3A"), "wood": Color("#8A5A32")}
	if id.begins_with("stone") or id.begins_with("wooden"):
		t["metal"] = Color("#8D9098"); t["dark"] = Color("#5E6066"); t["rough"] = 0.85
	elif id.begins_with("copper"):
		t["metal"] = Color("#C8773B"); t["dark"] = Color("#8B4F27"); t["rough"] = 0.35; t["trim"] = Color("#5E3C20")
	elif id.begins_with("iron"):
		t["metal"] = Color("#AEB5C1"); t["dark"] = Color("#737986")
	elif id.begins_with("steel") or id.begins_with("war") or id.begins_with("hunter") or id.begins_with("heavy"):
		t["metal"] = Color("#DCE6F2"); t["dark"] = Color("#8795A6"); t["rough"] = 0.2; t["trim"] = Color("#3E4C60")
	elif id.begins_with("silver"):
		t["metal"] = Color("#F0F4F8"); t["dark"] = Color("#A8B2BE"); t["rough"] = 0.15; t["trim"] = Color("#6C4FA8")
	elif id.begins_with("mythril"):
		t["metal"] = Color("#8FEFE6"); t["dark"] = Color("#3E9C98"); t["rough"] = 0.18; t["glow"] = 0.5; t["glow_col"] = Color("#43E6D6"); t["trim"] = Color("#E8F8F6")
	elif id.begins_with("titan"):
		t["metal"] = Color("#E8C04A"); t["dark"] = Color("#3B3F4A"); t["rough"] = 0.2; t["glow"] = 0.35; t["glow_col"] = Color("#FFB347"); t["trim"] = Color("#2B2E36")
	elif id.begins_with("storm") or id.begins_with("tidecaller") or id.begins_with("legend") or id.begins_with("tempest"):
		t["metal"] = Color("#9EC4FF"); t["dark"] = Color("#3B5C9C"); t["rough"] = 0.18; t["glow"] = 0.7; t["glow_col"] = Color("#6FB4FF"); t["trim"] = Color("#E8F2FF")
		if id.begins_with("tidecaller"): t["metal"] = Color("#7FE0D0"); t["dark"] = Color("#2E8F86"); t["glow_col"] = Color("#43E6D6"); t["wood"] = Color("#3A8C86")
		if id.begins_with("legend"): t["metal"] = Color("#FFE08A"); t["dark"] = Color("#C28A2E"); t["glow_col"] = Color("#FFC95A"); t["wood"] = Color("#C28A2E")
	return t

static func has_model(item_id: String, def: Dictionary) -> bool:
	return _kind(item_id, def) != ""

static func _kind(id: String, def: Dictionary) -> String:
	if id == "torch" or id == "lantern": return "torch"
	if id == "treasure_compass": return "compass"
	if id == "tempest_cutlass": return "cutlass"
	if id == "reaper_scythe": return "scythe"
	if id == "stormcaller_trident": return "trident"
	if id == "harpoon": return "harpoon"
	if "crossbow" in id: return "crossbow"
	if bool(def.get("ranged", false)) or id.ends_with("bow"): return "bow"
	if id == "steel_knife": return "knife"
	if id == "silver_saber": return "saber"
	if id.ends_with("spear"): return "spear"
	if id == "war_axe": return "waraxe"
	if str(def.get("tool", "")) == "pickaxe" or id.ends_with("pickaxe"): return "pickaxe"
	if str(def.get("tool", "")) == "axe" or id.ends_with("axe"): return "axe"
	if str(def.get("tool", "")) == "sickle" or id.ends_with("sickle"): return "sickle"
	if id.ends_with("club"): return "club"
	if id == "titan_blade": return "greatsword"
	if id.ends_with("sword") or id == "storm_blade": return "sword"
	if id == "fishing_rod" or id == "iron_fishing_rod": return "rod"
	return ""

static func make(item_id: String, def: Dictionary) -> Node3D:
	var kind := _kind(item_id, def)
	if kind == "": return null
	var t := _tier(item_id)
	var root := Node3D.new()
	root.name = "Held_" + item_id
	match kind:
		"sword": _sword(root, item_id, t, false)
		"greatsword": _sword(root, item_id, t, true)
		"saber": _saber(root, t)
		"knife": _knife(root, t)
		"spear": _spear(root, item_id, t)
		"axe": _axe(root, item_id, t, false)
		"waraxe": _axe(root, item_id, t, true)
		"pickaxe": _pickaxe(root, item_id, t)
		"sickle": _sickle(root, item_id, t)
		"club": _club(root, item_id, t)
		"bow": _bow(root, item_id, t)
		"crossbow": _crossbow(root, item_id, t)
		"rod": _rod(root, t)
		"torch": _torch(root)
		"compass": _compass(root)
		"cutlass": _cutlass(root, t)
		"scythe": _scythe(root)
		"trident": _trident(root, t)
		"harpoon": _harpoon(root, t)
	return root

# ---------------------------------------------------------------------------
# Shared parts
# ---------------------------------------------------------------------------

static func _grip(root: Node3D, length: float, t: Dictionary, y0: float = -0.02) -> void:
	var leather := _m(Color("#3F2C20"), 0.0, 0.8)
	var wrap := _m(Color("#6B4A2E"), 0.0, 0.85)
	_cyl(root, 0.021, 0.024, length, leather, Vector3(0, y0 + length * 0.5 - length * 0.5, 0), Vector3.ZERO, 10)
	for i in 5:
		_cyl(root, 0.026, 0.026, 0.012, wrap, Vector3(0, y0 - length * 0.4 + float(i) * length * 0.2, 0), Vector3.ZERO, 10)

static func _pommel(root: Node3D, t: Dictionary, y: float, big: bool = false) -> void:
	var mm := _m(t["dark"] as Color, 0.8, 0.3)
	_ell(root, Vector3(0.036, 0.034, 0.036) * (1.3 if big else 1.0), mm, Vector3(0, y, 0))
	if float(t["glow"]) > 0.0:
		_ell(root, Vector3(0.016, 0.016, 0.016), _m(t["glow_col"] as Color, 0.0, 0.2, 2.2), Vector3(0, y, -0.03))

static func _guard(root: Node3D, id: String, t: Dictionary, y: float, wide: float) -> void:
	var gm := _m(t["dark"] as Color, 0.8, 0.28)
	var tm := _m(t["trim"] as Color, 0.6, 0.35)
	if id.begins_with("titan"):
		# winged guard
		for s in [-1.0, 1.0]:
			var w := PackedVector2Array([Vector2(0, 0.03), Vector2(float(s) * 0.14, 0.12), Vector2(float(s) * 0.26, 0.06), Vector2(float(s) * 0.22, -0.02), Vector2(float(s) * 0.12, -0.03), Vector2(0, -0.03)])
			if s < 0.0: w.reverse()
			_slab_node(root, w, 0.012, gm, Vector3(0, y, 0), Vector3.ZERO, 0.6).rotation = Vector3(0, 0, 0)
		_box(root, Vector3(0.07, 0.07, 0.1), tm, Vector3(0, y, 0))
		return
	if id.begins_with("storm") or id.begins_with("mythril"):
		# curved quillons sweeping toward the blade
		_box(root, Vector3(0.045, 0.045, 0.08), gm, Vector3(0, y, 0))
		for s in [-1.0, 1.0]:
			_cyl(root, 0.0, 0.022, wide * 0.55, gm, Vector3(0, y + 0.015, float(s) * wide * 0.4), Vector3(float(s) * -PI * 0.5, 0, 0), 6)
			_cyl(root, 0.0, 0.017, wide * 0.3, tm, Vector3(0, y + 0.07, float(s) * wide * 0.78), Vector3(float(s) * -0.5, 0, 0), 5)
		return
	# classic cross-guard with end caps
	_box(root, Vector3(0.04, 0.036, wide * 2.0), gm, Vector3(0, y, 0))
	for s in [-1.0, 1.0]:
		_ell(root, Vector3(0.026, 0.026, 0.026), tm, Vector3(0, y, float(s) * wide))
	_box(root, Vector3(0.05, 0.05, 0.06), tm, Vector3(0, y, 0))

# ---------------------------------------------------------------------------
# Melee weapons
# ---------------------------------------------------------------------------

static func _sword(root: Node3D, id: String, t: Dictionary, great: bool) -> void:
	var L := 1.18 if great else (0.82 if id.begins_with("steel") or id.begins_with("mythril") or id == "storm_blade" else 0.74)
	var w := 0.06 if great else 0.04
	var metal := _m(t["metal"] as Color, 0.45, float(t["rough"]), float(t["glow"]) * 0.35, t["glow_col"] as Color)
	_grip(root, 0.2, t, 0.0)
	_pommel(root, t, -0.14, great)
	var gy := 0.12
	_guard(root, id, t, gy, 0.12 if not great else 0.16)
	var flare := 0.012 if id.begins_with("storm") else 0.0
	_slab_node(root, _blade_poly(L, w, 0.74, 0.0, 0.06, flare), 0.018 if great else 0.012, metal, Vector3(0, gy + 0.02, 0), Vector3.ZERO, 0.5)
	# fuller groove
	var inlay_col := t["dark"] as Color
	var inlay := _m(inlay_col.darkened(0.2), 0.8, 0.35, float(t["glow"]) * 1.4, t["glow_col"] as Color)
	_box(root, Vector3(0.026, L * 0.62, 0.012), inlay, Vector3(0, gy + 0.02 + L * 0.4, 0))
	if id == "storm_blade" or id.begins_with("storm"):
		for i in 4:   # lightning notches along the blade
			var y := gy + 0.2 + float(i) * 0.15
			_box(root, Vector3(0.03, 0.05, 0.012), _m(Color("#BFE0FF"), 0.0, 0.2, 2.5), Vector3(0, y, 0.0), Vector3(0, 0, 0.5 if i % 2 == 0 else -0.5))
	if id.begins_with("mythril"):
		_ell(root, Vector3(0.02, 0.05, 0.02), _m(Color("#E8FFFC"), 0.0, 0.2, 2.5), Vector3(0, gy + 0.08, 0))
	if great:
		for s in [-1.0, 1.0]:
			_ell(root, Vector3(0.014, 0.03, 0.02), _m(t["trim"] as Color, 0.7, 0.3, 1.0, t["glow_col"] as Color), Vector3(0, gy + 0.3 + 0.2 * (float(s) + 1.0), float(s) * 0.02))

static func _saber(root: Node3D, t: Dictionary) -> void:
	var metal := _m(t["metal"] as Color, 0.5, 0.2)
	_grip(root, 0.2, t, 0.0)
	_pommel(root, t, -0.14)
	var gm := _m(t["dark"] as Color, 0.8, 0.28)
	# basket hilt: knuckle bow and disc guard
	_cyl(root, 0.075, 0.075, 0.02, gm, Vector3(0, 0.12, 0), Vector3.ZERO, 14)
	for i in 4:
		var a := float(i) / 3.0 * PI
		_cyl(root, 0.007, 0.007, 0.2, gm, Vector3(0, 0.0, -0.045 - sin(a) * 0.045 + 0.0), Vector3.ZERO, 5).position = Vector3(0, 0.0 + 0.02, -0.05 - sin(a) * 0.04)
	_slab_node(root, _blade_poly(0.9, 0.045, 0.78, -0.11, 0.05, 0.012), 0.011, metal, Vector3(0, 0.14, 0), Vector3.ZERO, 0.45)
	_ell(root, Vector3(0.02, 0.025, 0.02), _m(t["trim"] as Color, 0.0, 0.3, 1.2, Color("#8F6CFF")), Vector3(0, 0.1, 0.0))

static func _knife(root: Node3D, t: Dictionary) -> void:
	var metal := _m(t["metal"] as Color, 0.5, 0.22)
	_grip(root, 0.15, t, 0.0)
	_pommel(root, t, -0.1)
	_box(root, Vector3(0.036, 0.03, 0.09), _m(t["dark"] as Color, 0.8, 0.3), Vector3(0, 0.08, 0))
	_slab_node(root, _blade_poly(0.36, 0.04, 0.5, 0.0, 0.1, 0.012), 0.009, metal, Vector3(0, 0.09, 0), Vector3.ZERO, 0.5)

static func _spear(root: Node3D, id: String, t: Dictionary) -> void:
	var wood := _m(t["wood"] as Color, 0.0, 0.8)
	var dark := _m(Color("#4A3022"), 0.0, 0.85)
	var is_wood := id.begins_with("wooden")
	_cyl(root, 0.02, 0.024, 1.6, wood, Vector3(0, 0.5, 0), Vector3.ZERO, 10)
	for i in 3: _cyl(root, 0.027, 0.027, 0.04, dark, Vector3(0, 0.0 + float(i) * 0.12, 0), Vector3.ZERO, 8)
	_cyl(root, 0.026, 0.02, 0.06, _m(t["dark"] as Color, 0.7, 0.35), Vector3(0, -0.28, 0), Vector3.ZERO, 8)   # butt cap
	if is_wood:
		_cyl(root, 0.0, 0.034, 0.3, wood, Vector3(0, 1.45, 0), Vector3.ZERO, 8)   # fire-hardened point
		_cyl(root, 0.03, 0.03, 0.04, dark, Vector3(0, 1.28, 0), Vector3.ZERO, 8)
		return
	var metal := _m(t["metal"] as Color, 0.45, float(t["rough"]), float(t["glow"]) * 0.4, t["glow_col"] as Color)
	_cyl(root, 0.03, 0.026, 0.14, _m(t["dark"] as Color, 0.8, 0.3), Vector3(0, 1.28, 0), Vector3.ZERO, 8)   # socket
	var leaf := PackedVector2Array([Vector2(-0.015, 0), Vector2(-0.07, 0.1), Vector2(-0.075, 0.22), Vector2(-0.04, 0.34), Vector2(0, 0.46), Vector2(0.04, 0.34), Vector2(0.075, 0.22), Vector2(0.07, 0.1), Vector2(0.015, 0)])
	_slab_node(root, leaf, 0.016, metal, Vector3(0, 1.33, 0), Vector3.ZERO, 0.4)
	if id.begins_with("mythril"):
		for s in [-1.0, 1.0]:
			_cyl(root, 0.0, 0.015, 0.16, _m(t["trim"] as Color, 0.0, 0.3, 1.0, t["glow_col"] as Color), Vector3(0, 1.36, float(s) * 0.09), Vector3(float(s) * -0.5, 0, 0), 5)
		_cyl(root, 0.0, 0.03, 0.2, _m(Color("#43E6D6"), 0.0, 0.6, 0.6), Vector3(0, 1.1, 0.03), Vector3.ZERO, 5)   # pennant
	elif id.begins_with("steel"):
		_cyl(root, 0.0, 0.03, 0.18, _m(Color("#B63B3B"), 0.0, 0.7), Vector3(0, 1.12, 0.04), Vector3(0.2, 0, 0), 5)   # red tassel

static func _axe(root: Node3D, id: String, t: Dictionary, war: bool) -> void:
	var wood := _m(t["wood"] as Color, 0.0, 0.8)
	var metal := _m(t["metal"] as Color, 0.45, float(t["rough"]), float(t["glow"]) * 0.4, t["glow_col"] as Color)
	var dark := _m(t["dark"] as Color, 0.8, 0.3)
	var stone := id.begins_with("stone")
	var len := 1.05 if war else 0.86
	_cyl(root, 0.02, 0.026, len, wood, Vector3(0, len * 0.5 - 0.2, 0), Vector3.ZERO, 10)
	for i in 3: _cyl(root, 0.03, 0.03, 0.03, _m(Color("#3F2C20"), 0.0, 0.85), Vector3(0, -0.12 + float(i) * 0.06, 0), Vector3.ZERO, 8)
	_ell(root, Vector3(0.03, 0.03, 0.03), wood, Vector3(0, -0.2, 0))
	var head_y := len - 0.3
	var poly := PackedVector2Array([Vector2(0, 0.1), Vector2(-0.12, 0.14), Vector2(-0.27, 0.23), Vector2(-0.33, 0.06), Vector2(-0.31, -0.1), Vector2(-0.26, -0.2), Vector2(-0.12, -0.1), Vector2(0, -0.1)])
	var scale := 1.2 if war else 1.0
	for i in poly.size(): poly[i] *= scale
	_slab_node(root, poly, 0.03 if not stone else 0.04, metal if not stone else _m(Color("#8D9098"), 0.0, 0.85), Vector3(0, head_y, 0), Vector3.ZERO, 0.5)
	_box(root, Vector3(0.08, 0.2, 0.08), dark, Vector3(0, head_y, 0))   # eye / socket
	if war:
		var back := PackedVector2Array([Vector2(0, 0.1), Vector2(0.12, 0.14), Vector2(0.27, 0.23), Vector2(0.33, 0.06), Vector2(0.31, -0.1), Vector2(0.26, -0.2), Vector2(0.12, -0.1), Vector2(0, -0.1)])
		for i in back.size(): back[i] *= scale
		back.reverse()
		_slab_node(root, back, 0.03, metal, Vector3(0, head_y, 0), Vector3.ZERO, 0.5)
		_cyl(root, 0.0, 0.03, 0.2, dark, Vector3(0, head_y + 0.3, 0), Vector3.ZERO, 6)   # top spike
	if stone:
		for i in 3: _cyl(root, 0.012, 0.012, 0.3, _m(Color("#6B4A2E"), 0.0, 0.9), Vector3(0.0, head_y + 0.05 - float(i) * 0.05, 0.0), Vector3(0, 0, PI * 0.5), 6)   # lashings

static func _pickaxe(root: Node3D, id: String, t: Dictionary) -> void:
	var wood := _m(t["wood"] as Color, 0.0, 0.8)
	var metal := _m(t["metal"] as Color, 0.45, float(t["rough"]), float(t["glow"]) * 0.4, t["glow_col"] as Color)
	var dark := _m(t["dark"] as Color, 0.8, 0.3)
	_cyl(root, 0.02, 0.026, 0.88, wood, Vector3(0, 0.24, 0), Vector3.ZERO, 10)
	for i in 3: _cyl(root, 0.03, 0.03, 0.03, _m(Color("#3F2C20"), 0.0, 0.85), Vector3(0, -0.12 + float(i) * 0.06, 0), Vector3.ZERO, 8)
	var y := 0.64
	_box(root, Vector3(0.07, 0.1, 0.1), dark, Vector3(0, y, 0))
	# curved pick: tapered segments along an arc, tips dropping down
	for s in [-1.0, 1.0]:
		var prev := Vector3(0, y, float(s) * 0.04)
		for i in 6:
			var tt := float(i + 1) / 6.0
			var nxt := Vector3(0, y - 0.18 * tt * tt, float(s) * (0.04 + 0.5 * tt))
			var mid := (prev + nxt) * 0.5
			var d := nxt - prev
			var ang := atan2(d.z, d.y)
			_cyl(root, 0.006 + 0.03 * (1.0 - tt), 0.012 + 0.032 * (1.0 - tt) * 1.0, d.length() * 1.05, metal, mid, Vector3(ang, 0, 0), 6)
			prev = nxt
		_cyl(root, 0.0, 0.016, 0.05, metal, Vector3(0, y - 0.19, float(s) * 0.55), Vector3(float(s) * -(PI * 0.5) + float(s) * 0.0 + (-0.5 * float(s)), 0, 0), 5)

static func _torch(root: Node3D) -> void:
	var wood := _m(Color("#6B4426"), 0.0, 0.9)
	_cyl(root, 0.025, 0.032, 0.5, wood, Vector3(0, 0.12, 0), Vector3.ZERO, 8)
	_cyl(root, 0.045, 0.03, 0.12, _m(Color("#2B2420"), 0.0, 0.95), Vector3(0, 0.4, 0), Vector3.ZERO, 8)             # charred head wrapped in pitch rags
	_ell(root, Vector3(0.06, 0.11, 0.06), _m(Color("#FF8A2A"), 0.0, 0.5, 2.2, Color("#FF7A1E")), Vector3(0, 0.55, 0))
	_ell(root, Vector3(0.035, 0.09, 0.035), _m(Color("#FFE27A"), 0.0, 0.5, 3.0, Color("#FFD34A")), Vector3(0, 0.55, 0))

static func _compass(root: Node3D) -> void:
	var brass := _m(Color("#C99A3C"), 0.8, 0.28)
	_cyl(root, 0.012, 0.012, 0.1, brass, Vector3(0, 0.05, 0), Vector3.ZERO, 6)
	_cyl(root, 0.1, 0.1, 0.03, brass, Vector3(0, 0.17, 0), Vector3(PI * 0.5, 0, 0), 20)
	_cyl(root, 0.085, 0.085, 0.034, _m(Color("#1D3B3A"), 0.3, 0.2), Vector3(0, 0.17, 0), Vector3(PI * 0.5, 0, 0), 20)
	_box(root, Vector3(0.012, 0.15, 0.012), _m(Color("#FF4A3A"), 0.0, 0.4, 1.0), Vector3(0, 0.17, 0.02), Vector3(0, 0, 0.5))
	_ell(root, Vector3(0.02, 0.02, 0.02), _m(Color("#FFF2B0"), 0.0, 0.3, 1.5), Vector3(0, 0.17, 0.02))

static func _cutlass(root: Node3D, t: Dictionary) -> void:
	_saber(root, t)
	var glow := _m(t["trim"] as Color, 0.0, 0.3, 1.4, t["glow_col"] as Color)
	for i in 3:
		_ell(root, Vector3(0.012, 0.03, 0.006), glow, Vector3(0.0, 0.34 + float(i) * 0.22, 0.0))

static func _scythe(root: Node3D) -> void:
	var wood := _m(Color("#3E2B22"), 0.0, 0.8)
	var dark := _m(Color("#2A2D36"), 0.7, 0.3)
	var steel := _m(Color("#B8C0D0"), 0.6, 0.22, 0.5, Color("#9A6CFF"))
	_cyl(root, 0.022, 0.026, 1.7, wood, Vector3(0, 0.55, 0), Vector3.ZERO, 10)
	_cyl(root, 0.034, 0.034, 0.06, dark, Vector3(0, 1.38, 0), Vector3.ZERO, 8)
	_cyl(root, 0.03, 0.03, 0.04, dark, Vector3(0, 0.1, 0), Vector3.ZERO, 8)
	var outer := PackedVector2Array(); var inner := PackedVector2Array()
	for i in 13:
		var a := -0.1 + float(i) / 12.0 * 1.9
		var r := 0.62 - float(i) * 0.018
		outer.append(Vector2(-sin(a) * r, cos(a) * r * 0.55)); inner.append(Vector2(-sin(a) * (r - 0.07 * (1.0 - float(i) / 14.0)), cos(a) * (r - 0.07) * 0.55))
	var pts := PackedVector2Array()
	for q in outer: pts.append(q)
	for i in range(inner.size() - 1, -1, -1): pts.append(inner[i])
	var big := PackedVector2Array()
	for q in pts: big.append(q * 1.7)
	_slab_node(root, big, 0.016, steel, Vector3(0, 1.36, 0), Vector3.ZERO, 0.4)

static func _trident(root: Node3D, t: Dictionary) -> void:
	var wood := _m(t["wood"] as Color, 0.0, 0.8)
	var metal := _m(t["metal"] as Color, 0.55, 0.2, float(t["glow"]) * 0.5, t["glow_col"] as Color)
	var dark := _m(t["dark"] as Color, 0.8, 0.3)
	_cyl(root, 0.02, 0.024, 1.6, wood, Vector3(0, 0.5, 0), Vector3.ZERO, 10)
	_cyl(root, 0.034, 0.03, 0.12, dark, Vector3(0, 1.3, 0), Vector3.ZERO, 8)
	_cyl(root, 0.012, 0.012, 0.3, metal, Vector3(0, 1.45, 0), Vector3.ZERO, 6)
	for sx in [-1.0, 1.0]:
		_cyl(root, 0.01, 0.01, 0.2, metal, Vector3(0, 1.36, float(sx) * 0.1), Vector3(float(sx) * -0.0, 0, 0), 6)
		_cyl(root, 0.012, 0.012, 0.3, metal, Vector3(0, 1.52, float(sx) * 0.12), Vector3.ZERO, 6)
		_cyl(root, 0.0, 0.016, 0.1, metal, Vector3(0, 1.72, float(sx) * 0.12), Vector3.ZERO, 6)
	_cyl(root, 0.0, 0.02, 0.14, metal, Vector3(0, 1.67, 0), Vector3.ZERO, 6)
	_box(root, Vector3(0.02, 0.025, 0.26), metal, Vector3(0, 1.36, 0))

static func _harpoon(root: Node3D, t: Dictionary) -> void:
	var wood := _m(Color("#7A5232"), 0.0, 0.8)
	var metal := _m(Color("#B9C2CF"), 0.6, 0.25)
	_cyl(root, 0.02, 0.024, 1.4, wood, Vector3(0, 0.4, 0), Vector3.ZERO, 10)
	_cyl(root, 0.03, 0.026, 0.12, _m(Color("#555B66"), 0.8, 0.3), Vector3(0, 1.1, 0), Vector3.ZERO, 8)
	_cyl(root, 0.0, 0.022, 0.32, metal, Vector3(0, 1.32, 0), Vector3.ZERO, 6)
	for sx in [-1.0, 1.0]:                                                                  # backswept barbs
		_cyl(root, 0.0, 0.012, 0.14, metal, Vector3(0, 1.2, float(sx) * 0.035), Vector3(float(sx) * -0.55, 0, 0), 5)
	_cyl(root, 0.004, 0.004, 0.9, _m(Color("#D8CBA8"), 0.0, 0.9), Vector3(0.03, 0.2, 0.0), Vector3.ZERO, 4)    # line

static func _sickle(root: Node3D, id: String, t: Dictionary) -> void:
	var wood := _m(t["wood"] as Color, 0.0, 0.8)
	var metal := _m(t["metal"] as Color, 0.45, float(t["rough"]), float(t["glow"]) * 0.4, t["glow_col"] as Color)
	_cyl(root, 0.022, 0.028, 0.44, wood, Vector3(0, 0.1, 0), Vector3.ZERO, 10)
	_cyl(root, 0.03, 0.03, 0.04, _m(t["dark"] as Color, 0.8, 0.3), Vector3(0, 0.33, 0), Vector3.ZERO, 8)
	# crescent blade swept forward (-Z)
	var pts := PackedVector2Array()
	var outer := PackedVector2Array(); var inner := PackedVector2Array()
	for i in 11:
		var a := -0.2 + float(i) / 10.0 * 2.1
		outer.append(Vector2(-sin(a) * 0.34, 0.0 + cos(a) * 0.34 - 0.0))
		inner.append(Vector2(-sin(a) * 0.25, cos(a) * 0.25))
	for p in outer: pts.append(p)
	for i in range(inner.size() - 1, -1, -1): pts.append(inner[i])
	_slab_node(root, pts, 0.012, metal, Vector3(0, 0.34 - 0.12, 0.0), Vector3.ZERO, 0.4)

static func _club(root: Node3D, id: String, t: Dictionary) -> void:
	var wood := _m(t["wood"] as Color, 0.0, 0.88)
	var darkw := _m(Color("#5E3C20"), 0.0, 0.9)
	if id.begins_with("stone"):
		_cyl(root, 0.025, 0.03, 0.5, wood, Vector3(0, 0.12, 0), Vector3.ZERO, 10)
		var rock := _m(Color("#7C7F86"), 0.0, 0.9)
		_ell(root, Vector3(0.12, 0.2, 0.11), rock, Vector3(0, 0.52, 0), Vector3(0, 0.4, 0.1))
		_ell(root, Vector3(0.08, 0.1, 0.08), _m(Color("#6A6D74"), 0.0, 0.9), Vector3(0.05, 0.68, 0.04))
		for i in 3: _cyl(root, 0.138, 0.138, 0.018, _m(Color("#6B4A2E"), 0.0, 0.9), Vector3(0, 0.4 + float(i) * 0.06, 0), Vector3.ZERO, 10)
		return
	_cyl(root, 0.03, 0.026, 0.44, wood, Vector3(0, 0.1, 0), Vector3.ZERO, 10)
	_cyl(root, 0.075, 0.032, 0.34, wood, Vector3(0, 0.45, 0), Vector3.ZERO, 12)
	_ell(root, Vector3(0.082, 0.08, 0.082), wood, Vector3(0, 0.64, 0))
	for k in 3: _ell(root, Vector3(0.018, 0.018, 0.018), darkw, Vector3(0.07, 0.5 + float(k) * 0.07, float(k % 2) * 0.04 - 0.02))

# ---------------------------------------------------------------------------
# Ranged
# ---------------------------------------------------------------------------

static func _bow(root: Node3D, id: String, t: Dictionary) -> void:
	var big := id == "storm_greatbow" or id == "legend_bow"
	var L := 0.72 if big else (0.5 if id == "short_bow" else 0.6)
	var k := 0.2 if big else 0.16   # how far the tips bend toward the string (+Z)
	var wood := _m(t["wood"] as Color, 0.0, 0.7, float(t["glow"]) * 0.15 if id != "short_bow" else 0.0, t["glow_col"] as Color)
	var accent := _m(t["metal"] as Color, 0.7, 0.3, float(t["glow"]), t["glow_col"] as Color)
	var steps := 9
	for s in [-1.0, 1.0]:
		var prev := Vector3.ZERO
		for i in range(1, steps + 1):
			var tt := float(i) / float(steps)
			var p := Vector3(0, float(s) * L * tt, k * tt * tt - 0.0)
			var d := p - prev
			var ang := atan2(d.z, d.y * float(s))
			_cyl(root, 0.012 + 0.012 * (1.0 - tt), 0.014 + 0.013 * (1.0 - tt), d.length() * 1.08, wood, (prev + p) * 0.5, Vector3(float(s) * -ang * 1.0, 0, 0) if s > 0 else Vector3(ang * 1.0 + PI, 0, 0), 7)
			prev = p
		# tip cap with a nock
		_ell(root, Vector3(0.016, 0.022, 0.016), accent, Vector3(0, float(s) * L, k))
	# riser / grip
	_cyl(root, 0.026, 0.026, 0.24, _m(Color("#3F2C20"), 0.0, 0.8), Vector3(0, 0, -0.01), Vector3.ZERO, 10)
	for i in 4: _cyl(root, 0.03, 0.03, 0.012, _m(Color("#6B4A2E"), 0.0, 0.85), Vector3(0, -0.07 + float(i) * 0.046, -0.01), Vector3.ZERO, 8)
	_box(root, Vector3(0.05, 0.1, 0.06), accent, Vector3(0, 0.15, -0.01))
	_box(root, Vector3(0.05, 0.1, 0.06), accent, Vector3(0, -0.15, -0.01))
	# bowstring
	_box(root, Vector3(0.006, L * 2.0, 0.006), _m(Color("#EDE6D2"), 0.0, 0.5), Vector3(0, 0, k))
	if big:
		for i in 3:   # ornament along each limb
			for s in [-1.0, 1.0]:
				var tt := (float(i) + 1.0) * 0.22
				_ell(root, Vector3(0.02, 0.02, 0.02), accent, Vector3(0, float(s) * L * tt, k * tt * tt - 0.02))
	if id.begins_with("tidecaller"):
		for s in [-1.0, 1.0]: _cyl(root, 0.0, 0.025, 0.14, _m(Color("#FF8A7A"), 0.0, 0.5, 0.6), Vector3(0, float(s) * L * 0.75, k * 0.56 - 0.03), Vector3(float(s) * -0.5, 0, 0), 5)   # coral fins
	# nocked arrow
	var ar := _m(Color("#C9B38A"), 0.0, 0.7)
	_cyl(root, 0.007, 0.007, 0.7, ar, Vector3(0, 0.0, k * 0.5 + 0.0), Vector3(PI * 0.5, 0, 0), 5).position = Vector3(0.0, 0.0, -0.18)
	_cyl(root, 0.0, 0.017, 0.07, accent, Vector3(0, 0, -0.55), Vector3(-PI * 0.5, 0, 0), 5)
	for i in 3: _box(root, Vector3(0.003, 0.03, 0.06), _m(Color("#B63B3B") if i != 1 else Color("#EDE6D2"), 0.0, 0.6), Vector3(0.0, 0.0, 0.14 + float(i) * 0.0), Vector3(0, 0, float(i) * 2.094))

static func _crossbow(root: Node3D, id: String, t: Dictionary) -> void:
	var wood := _m(t["wood"] as Color, 0.0, 0.75)
	var steel := _m(t["metal"] as Color, 0.85, 0.22)
	var dark := _m(t["dark"] as Color, 0.8, 0.3)
	var leather := _m(Color("#3F2C20"), 0.0, 0.8)
	# stock: tapered with butt, rail on top, trigger block
	_box(root, Vector3(0.07, 0.62, 0.1), wood, Vector3(0, 0.2, 0))
	_box(root, Vector3(0.06, 0.16, 0.12), leather, Vector3(0, -0.14, 0.015))
	_box(root, Vector3(0.04, 0.5, 0.045), dark, Vector3(0, 0.26, -0.065))   # rail
	_cyl(root, 0.0, 0.03, 0.08, dark, Vector3(0, 0.06, 0.07), Vector3(PI, 0, 0), 5)   # trigger
	# stirrup
	_box(root, Vector3(0.14, 0.012, 0.012), steel, Vector3(0, 0.55, -0.06))
	for s in [-1.0, 1.0]: _box(root, Vector3(0.012, 0.1, 0.012), steel, Vector3(float(s) * 0.07, 0.5, -0.06))
	# prod: heavy steel bow across X at the front
	var py := 0.5
	for s in [-1.0, 1.0]:
		var prev := Vector3(0, py, 0)
		for i in range(1, 8):
			var tt := float(i) / 7.0
			var p := Vector3(float(s) * 0.36 * tt, py, 0.14 * tt * tt)
			var d := p - prev
			var ang := atan2(d.z, d.x * float(s))
			_cyl(root, 0.012 + 0.014 * (1.0 - tt), 0.012 + 0.016 * (1.0 - tt), d.length() * 1.08, steel, (prev + p) * 0.5, Vector3(PI * 0.5, 0, 0) if false else Vector3(0, -float(s) * ang, PI * 0.5), 6)
			prev = p
	_box(root, Vector3(0.74, 0.007, 0.007), _m(Color("#EDE6D2"), 0.0, 0.5), Vector3(0, py, 0.14 + 0.0))
	_box(root, Vector3(0.14, 0.07, 0.12), dark, Vector3(0, py, 0.0))
	# loaded bolt
	_cyl(root, 0.008, 0.008, 0.42, _m(Color("#C9B38A"), 0.0, 0.7), Vector3(0, 0.38, -0.1), Vector3.ZERO, 5)
	_cyl(root, 0.0, 0.02, 0.08, steel, Vector3(0, 0.62, -0.1), Vector3.ZERO, 5)
	if float(t["glow"]) > 0.0:
		_ell(root, Vector3(0.03, 0.03, 0.03), _m(t["glow_col"] as Color, 0.0, 0.2, 2.0), Vector3(0, py, -0.07))

static func _rod(root: Node3D, t: Dictionary) -> void:
	var wood := _m(Color("#7C5A34"), 0.0, 0.6)
	_cyl(root, 0.01, 0.026, 1.5, wood, Vector3(0, 0.6, 0), Vector3.ZERO, 8)
	_cyl(root, 0.03, 0.03, 0.24, _m(Color("#3F2C20"), 0.0, 0.8), Vector3(0, -0.02, 0), Vector3.ZERO, 8)
	_cyl(root, 0.045, 0.045, 0.03, _m(Color("#8D9098"), 0.8, 0.3), Vector3(0.04, 0.2, 0), Vector3(0, 0, PI * 0.5), 12)
	for i in 4: _cyl(root, 0.013, 0.013, 0.012, _m(Color("#C9B38A"), 0.6, 0.35), Vector3(0, 0.4 + float(i) * 0.3, 0), Vector3.ZERO, 6)
	_box(root, Vector3(0.004, 0.7, 0.004), _m(Color("#EDE6D2"), 0.0, 0.5), Vector3(0, 1.1, 0.14), Vector3(0.3, 0, 0))

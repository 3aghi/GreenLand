# STATUS: DONE
# PHASE: 7
# DEPENDS: client/weapon_models.gd (_tier colours), client/placeholder_factory.gd (parts_of)
# SPEC: Worn armour / clothing on the 3D avatar. Until now only the held weapon was drawn; helmets, plates, boots, cloaks, shields,
#   packs and amulets were invisible. Pieces are procedural, tinted by tier (copper / iron / steel / mythril / dragon ...) and are attached to the
#   rig's contract pivots (head, body, arm_*, fore_*, leg_*, shin_*, foot_*), sized from the pivots' own offsets so they fit procedural
#   characters and imported heroes alike. Every node is named "Worn_<slot>" so a refresh removes exactly what it added.
# API:
#   static func apply(parts: Dictionary, equip: Dictionary, data: GameData) -> void   # equip = slot -> item id
class_name WornArmor
extends RefCounted

const SLOTS := ["head", "chest", "legs", "feet", "hands", "back", "offhand", "neck"]

static var _mats: Dictionary = {}

static func apply(parts_in: Dictionary, equip: Dictionary, data: GameData) -> void:
	clear(parts_in)
	var parts := _fit(parts_in)
	for slot in SLOTS:
		var id := str(equip.get(slot, ""))
		if id.is_empty() or data == null: continue
		var def := data.get_def("items", id)
		if def.is_empty(): continue
		var st := _style(id)
		match slot:
			"head": _head(parts, id, st)
			"chest": _chest(parts, id, st)
			"legs": _legs(parts, id, st)
			"feet": _feet(parts, id, st)
			"hands": _hands(parts, id, st)
			"back": _back(parts, id, st)
			"offhand": _shield(parts, id, st)
			"neck": _amulet(parts, id, st)

## Imported heroes can have body / head proxy pivots that sit at the rig origin (their bones are named differently). For those we hang the
## pieces on small anchors under the root, placed from the reliable limb pivots (hip and shoulder heights).
static func _fit(parts: Dictionary) -> Dictionary:
	var out := parts.duplicate()
	var root := parts.get("root") as Node3D
	var leg := parts.get("leg_l") as Node3D
	var arm := parts.get("arm_l") as Node3D
	if root == null or leg == null or arm == null: return out
	var body := parts.get("body") as Node3D
	if body == null or body.position.length() < 0.05:
		var a := Node3D.new()
		a.name = "Worn_anchor_body"
		a.position = Vector3(0, leg.position.y + 0.02, 0)
		root.add_child(a)
		out["body"] = a
	var head := parts.get("head") as Node3D
	if head == null or head.position.length() < 0.05:
		var h := Node3D.new()
		h.name = "Worn_anchor_head"
		h.position = Vector3(0, arm.position.y + 0.16, 0)
		root.add_child(h)
		out["head"] = h
	if out.get("body") is Node3D:
		var bn := out["body"] as Node3D
		out["_sw"] = absf(arm.position.x)
		out["_sy"] = arm.position.y if arm.get_parent() == bn else arm.position.y - bn.position.y
	return out

static func clear(parts: Dictionary) -> void:
	for k in parts:
		var n = parts[k]
		if not (n is Node): continue
		for c in (n as Node).get_children():
			if str(c.name).begins_with("Worn_"):
				(n as Node).remove_child(c)
				c.queue_free()

# ---------------------------------------------------------------------------------------------------------------------
# Styles
# ---------------------------------------------------------------------------------------------------------------------

static func _style(id: String) -> Dictionary:
	var t := WeaponModels._tier(id)
	var s := {"main": t["metal"], "dark": t["dark"], "trim": t["trim"], "metal": true, "rough": float(t["rough"]), "glow": float(t["glow"]), "glow_col": t["glow_col"]}
	var cloth := id.begins_with("hide") or id.begins_with("leather") or id.begins_with("fur") or id.begins_with("ranger") or id.begins_with("traveler") \
		or id.begins_with("linen") or id.begins_with("captain") or id.begins_with("survival") or id.begins_with("shadow") or id.begins_with("sea_legs") or id.begins_with("aeronaut")
	if cloth:
		s["metal"] = false
		s["rough"] = 0.9
		s["main"] = Color("#8A5A32"); s["dark"] = Color("#5E3C20"); s["trim"] = Color("#C9A56B")
		if id.begins_with("linen"): s["main"] = Color("#E8DEC4"); s["dark"] = Color("#BFB391")
		if id.begins_with("fur"): s["main"] = Color("#CFC4B0"); s["dark"] = Color("#8E8470")
		if id.begins_with("captain"): s["main"] = Color("#2E4A7A"); s["dark"] = Color("#1E3257"); s["trim"] = Color("#E6C35A")
		if id.begins_with("shadow"): s["main"] = Color("#2B2540"); s["dark"] = Color("#171326"); s["trim"] = Color("#8F6CFF")
		if id.begins_with("traveler"): s["main"] = Color("#5E7F4A"); s["dark"] = Color("#3E5A30")
		if id.begins_with("ranger"): s["main"] = Color("#4E6B3A"); s["dark"] = Color("#324A26")
		if id.begins_with("sea_legs"): s["main"] = Color("#3C5E7A"); s["dark"] = Color("#26405A")
	elif id.begins_with("chain"):
		s["main"] = Color("#9AA3B0"); s["dark"] = Color("#5C6470"); s["rough"] = 0.5
	elif id.begins_with("dragon"):
		s["main"] = Color("#B23A2A"); s["dark"] = Color("#5E1A14"); s["trim"] = Color("#E8B84A"); s["glow"] = 0.25; s["glow_col"] = Color("#FF5A2A")
	elif id.begins_with("aegis"):
		s["main"] = Color("#E8D28A"); s["dark"] = Color("#C28A2E"); s["trim"] = Color("#6FB4FF")
	elif id.begins_with("tidal"):
		s["main"] = Color("#5FC9C0"); s["dark"] = Color("#2E8F86"); s["trim"] = Color("#E8FAF7")
	elif id.begins_with("crown") or id.begins_with("golden") or id.begins_with("ring"):
		s["main"] = Color("#E8C04A"); s["dark"] = Color("#B8912A"); s["trim"] = Color("#E0405A"); s["rough"] = 0.2
	elif id.begins_with("dawn"):
		s["main"] = Color("#F2D27A"); s["dark"] = Color("#C28A2E"); s["trim"] = Color("#FFF2C8")
	elif id.begins_with("reinforced"):
		s["main"] = Color("#8A5A32"); s["dark"] = Color("#6F7480"); s["trim"] = Color("#C9CED8")
	return s

static func _m(st: Dictionary, key: String = "main", glow: bool = false) -> StandardMaterial3D:
	var col: Color = st[key]
	var metal: bool = bool(st["metal"])
	var gl: float = float(st["glow"]) if glow else 0.0
	var k := "%s|%s|%s|%.2f" % [col.to_html(), metal, str(st["rough"]), gl]
	if _mats.has(k): return _mats[k] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = 0.18 if metal else 0.0
	m.roughness = float(st["rough"])
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if gl > 0.0:
		m.emission_enabled = true
		m.emission = st["glow_col"] as Color
		m.emission_energy_multiplier = gl * 2.0
	_mats[k] = m
	return m

# ---------------------------------------------------------------------------------------------------------------------
# Primitives (all children are named Worn_*)
# ---------------------------------------------------------------------------------------------------------------------

static func _put(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO, scale: Vector3 = Vector3.ONE, tag: String = "x") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "Worn_" + tag
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.scale = scale
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

static func _ell(parent: Node3D, r: Vector3, mat: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO, tag: String = "x") -> MeshInstance3D:
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 14
	sm.rings = 8
	return _put(parent, sm, mat, pos, rot, r, tag)

static func _cyl(parent: Node3D, rt: float, rb: float, h: float, mat: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO, tag: String = "x", segs: int = 12) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = rt
	cm.bottom_radius = rb
	cm.height = h
	cm.radial_segments = segs
	cm.rings = 1
	return _put(parent, cm, mat, pos, rot, Vector3.ONE, tag)

static func _box(parent: Node3D, size: Vector3, mat: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO, tag: String = "x") -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	return _put(parent, bm, mat, pos, rot, Vector3.ONE, tag)

static func _p(parts: Dictionary, name: String) -> Node3D:
	return parts.get(name) as Node3D

## Length of the limb segment that ends at pivot `child` (its offset from the parent pivot), with a fallback.
static func _seg(child: Node3D, fallback: float) -> float:
	return absf(child.position.y) if child != null and absf(child.position.y) > 0.05 else fallback


# ---------------------------------------------------------------------------------------------------------------------
# Library models (assets/models/armor/*.glb, from the rpg_items library). They are normalised at runtime: the model is centred and
# stretched to `size` (metres, in the avatar's axes) so one set of numbers fits every rig. Falls back to the procedural pieces when missing.
# ---------------------------------------------------------------------------------------------------------------------

const LIB_DIR := "res://assets/models/armor/"
static var _scenes: Dictionary = {}

static func has_lib(name: String) -> bool:
	return ResourceLoader.exists(LIB_DIR + name + ".glb")

static func _lib_scene(name: String) -> PackedScene:
	if not _scenes.has(name): _scenes[name] = load(LIB_DIR + name + ".glb")
	return _scenes[name] as PackedScene

## Union of all mesh AABBs of `root`, in root space.
static func _bounds(root: Node3D) -> AABB:
	var bb := AABB()
	var first := true
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var xf := Transform3D.IDENTITY
		var n: Node = m
		while n != null and n != root:
			xf = (n as Node3D).transform * xf
			n = n.get_parent()
		var a := xf * m.get_aabb()
		bb = a if first else bb.merge(a)
		first = false
	return bb

## Instantiate a library model under `parent`, centred at `pos`, stretched to `size`, rotated by `rot`. `tint` multiplies the albedo
## (white = native colours). side: -1 / +1 keeps only the left / right half (the boots file holds a pair).
static func _lib(parent: Node3D, name: String, size: Vector3, pos: Vector3, rot: Vector3, tag: String, tint: Color = Color.WHITE, side: int = 0, replace: bool = false) -> Node3D:
	if not has_lib(name): return null
	var root := _lib_scene(name).instantiate() as Node3D
	if root == null: return null
	root.name = "Worn_" + tag
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		m.name = "Worn_" + tag + "_m"
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if side != 0: m.mesh = _half(m.mesh, side)
		if tint != Color.WHITE:
			for si in m.mesh.get_surface_count():
				var bm := m.mesh.surface_get_material(si) as BaseMaterial3D
				if bm == null: continue
				var d := bm.duplicate() as BaseMaterial3D
				d.albedo_color = tint if replace else bm.albedo_color * tint
				if replace: d.vertex_color_use_as_albedo = false
				m.set_surface_override_material(si, d)
	var bb := _bounds(root)
	var sc := Vector3(
		size.x / bb.size.x if size.x > 0.0 else 1.0,
		size.y / bb.size.y if size.y > 0.0 else 1.0,
		size.z / bb.size.z if size.z > 0.0 else 1.0)
	var uniform := maxf(sc.x if size.x > 0.0 else 0.0, maxf(sc.y if size.y > 0.0 else 0.0, sc.z if size.z > 0.0 else 0.0))
	if size.x <= 0.0: sc.x = uniform
	if size.y <= 0.0: sc.y = uniform
	if size.z <= 0.0: sc.z = uniform
	var basis := Basis.from_euler(rot) * Basis.from_scale(sc)
	root.transform = Transform3D(basis, pos - basis * bb.get_center())
	parent.add_child(root)
	return root

## Keep only the triangles whose centre lies on one side of x = 0.
static func _half(mesh: Mesh, side: int) -> Mesh:
	var out := ArrayMesh.new()
	for si in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(si)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if idx.is_empty():
			idx.resize(v.size())
			for i in v.size(): idx[i] = i
		var keep := PackedInt32Array()
		for t in range(0, idx.size() - 2, 3):
			var cx := (v[idx[t]].x + v[idx[t + 1]].x + v[idx[t + 2]].x) / 3.0
			if (cx < 0.0) == (side < 0): keep.append_array(PackedInt32Array([idx[t], idx[t + 1], idx[t + 2]]))
		if keep.is_empty(): continue
		arr[Mesh.ARRAY_INDEX] = keep
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		out.surface_set_material(out.get_surface_count() - 1, mesh.surface_get_material(si))
	return out

## Which library chest piece and tint suit this item.
static func _chest_lib(id: String, st: Dictionary) -> Array:
	if id.begins_with("dragon") or id.begins_with("aegis") or id.begins_with("dawn") or id.begins_with("golden"):
		return ["armor_golden", Color(1, 1, 1).lerp(st["main"], 0.55) if id.begins_with("dragon") else Color.WHITE]
	if not bool(st["metal"]) or id.begins_with("reinforced"):
		return ["armor_leather", Color(1.5, 1.5, 1.5).lerp(st["main"] * 1.6, 0.45)]
	var tint := Color.WHITE
	if id.begins_with("copper") or id.begins_with("mythril") or id.begins_with("tidal"): tint = Color(1, 1, 1).lerp(st["main"], 0.7)
	return ["armor_metal", tint]

# ---------------------------------------------------------------------------------------------------------------------
# Pieces
# ---------------------------------------------------------------------------------------------------------------------

static func _head(parts: Dictionary, id: String, st: Dictionary) -> void:
	var h := _p(parts, "head")
	if h == null: return
	var main := _m(st)
	var dark := _m(st, "dark")
	var trim := _m(st, "trim")
	var tag := "head"
	if (id.ends_with("crown") or id.begins_with("crown")) and has_lib("crown"):
		_lib(h, "crown", Vector3(0.3, 0, 0), Vector3(0, 0.27, 0), Vector3.ZERO, tag)
	elif id.ends_with("crown") or id.begins_with("crown"):
		_cyl(h, 0.135, 0.14, 0.07, trim, Vector3(0, 0.2, 0), Vector3.ZERO, tag, 16)
		for i in 7:
			var a := float(i) / 7.0 * TAU
			_cyl(h, 0.0, 0.025, 0.09, trim, Vector3(cos(a) * 0.135, 0.28, sin(a) * 0.135), Vector3.ZERO, tag, 5)
		_ell(h, Vector3(0.022, 0.022, 0.022), _m({"main": Color("#E0405A"), "dark": Color("#E0405A"), "trim": Color("#E0405A"), "metal": false, "rough": 0.2, "glow": 0.6, "glow_col": Color("#FF4A6A")}, "main", true), Vector3(0, 0.25, -0.14), Vector3.ZERO, tag)
	elif "goggles" in id:
		for sx in [-1.0, 1.0]:
			_cyl(h, 0.042, 0.042, 0.03, dark, Vector3(float(sx) * 0.06, 0.15, -0.125), Vector3(PI * 0.5, 0, 0), tag, 14)
			_cyl(h, 0.03, 0.03, 0.034, _m({"main": Color("#7FD8FF"), "dark": Color("#7FD8FF"), "trim": Color("#7FD8FF"), "metal": false, "rough": 0.1, "glow": 0.4, "glow_col": Color("#7FD8FF")}, "main", true), Vector3(float(sx) * 0.06, 0.15, -0.128), Vector3(PI * 0.5, 0, 0), tag, 14)
		_box(h, Vector3(0.28, 0.03, 0.03), dark, Vector3(0, 0.15, -0.0), Vector3.ZERO, tag)
	elif "hood" in id or "coif" in id or "cap" in id:
		_ell(h, Vector3(0.15, 0.15, 0.15), main, Vector3(0, 0.14, 0.015), Vector3.ZERO, tag)
		if "hood" in id: _cyl(h, 0.0, 0.1, 0.18, main, Vector3(0, 0.1, 0.14), Vector3(-1.2, 0, 0), tag, 8)       # hood tail
	else:                                                              # helmet: dome, brow band, nose guard, crest
		_ell(h, Vector3(0.147, 0.135, 0.148), main, Vector3(0, 0.15, 0.0), Vector3.ZERO, tag)
		_cyl(h, 0.15, 0.15, 0.04, dark, Vector3(0, 0.1, 0.0), Vector3.ZERO, tag, 18)
		_box(h, Vector3(0.025, 0.1, 0.02), dark, Vector3(0, 0.07, -0.145), Vector3.ZERO, tag)
		if id.begins_with("dragon") or id.begins_with("mythril") or id.begins_with("steel"):
			_box(h, Vector3(0.02, 0.07, 0.2), trim, Vector3(0, 0.3, 0.0), Vector3.ZERO, tag)                # crest
		if id.begins_with("dragon"):
			for sx in [-1.0, 1.0]: _cyl(h, 0.0, 0.025, 0.2, trim, Vector3(float(sx) * 0.14, 0.27, 0.0), Vector3(0, 0, float(sx) * -0.5), tag, 6)   # horns

static func _chest(parts: Dictionary, id: String, st: Dictionary) -> void:
	var body := _p(parts, "body")
	if body == null: return
	var main := _m(st)
	var dark := _m(st, "dark")
	var trim := _m(st, "trim")
	var tag := "chest"
	if "cloak" in id:
		_cloak(body, st, tag)
		return
	var lib := _chest_lib(id, st)
	if has_lib(str(lib[0])):
		var w := float(parts.get("_sw", 0.25)) * 2.0 + 0.14
		var sy := float(parts.get("_sy", 0.5))
		_lib(body, str(lib[0]), Vector3(w, sy * 0.85, w * 0.8), Vector3(0, sy * 0.62, -0.03), Vector3(0, PI, 0), tag, lib[1])
		if "coat" in id:
			_cyl(body, 0.2, 0.26, 0.36, main, Vector3(0, -0.07, 0.0), Vector3.ZERO, tag, 16)
		return
	var plate := "plate" in id or "cuirass" in id
	if plate:
		_ell(body, Vector3(0.19, 0.25, 0.125), main, Vector3(0, 0.36, -0.005), Vector3.ZERO, tag)             # cuirass
		_cyl(body, 0.17, 0.19, 0.05, dark, Vector3(0, 0.12, 0), Vector3.ZERO, tag, 16)                          # belt
		_box(body, Vector3(0.06, 0.34, 0.01), trim, Vector3(0, 0.35, -0.128), Vector3.ZERO, tag)               # centre ridge
		for sx in [-1.0, 1.0]:                                                                                 # pauldrons
			var arm := _p(parts, "arm_l" if sx < 0 else "arm_r")
			if arm != null:
				_ell(arm, Vector3(0.1, 0.07, 0.1), main, Vector3(0, 0.0, 0), Vector3.ZERO, tag)
				_cyl(arm, 0.075, 0.08, 0.05, trim, Vector3(0, -0.06, 0), Vector3.ZERO, tag, 12)
	else:                                                                                                     # cloth / leather tunic, vest, coat
		var long := "coat" in id
		_ell(body, Vector3(0.175, 0.25, 0.115), main, Vector3(0, 0.36, 0.0), Vector3.ZERO, tag)
		_cyl(body, 0.18, 0.2, 0.06, dark, Vector3(0, 0.12, 0), Vector3.ZERO, tag, 16)                          # belt
		_box(body, Vector3(0.05, 0.24, 0.012), trim, Vector3(0, 0.38, -0.118), Vector3.ZERO, tag)              # front lacing / buttons
		if long:
			_cyl(body, 0.2, 0.26, 0.36, main, Vector3(0, -0.07, 0.0), Vector3.ZERO, tag, 16)                    # coat skirt
			for sx in [-1.0, 1.0]:
				var arm2 := _p(parts, "arm_l" if sx < 0 else "arm_r")
				if arm2 != null: _cyl(arm2, 0.056, 0.07, 0.3, main, Vector3(0, -0.15, 0), Vector3.ZERO, tag, 12)
		if "fur" in id:
			_cyl(body, 0.15, 0.2, 0.1, _m(st, "dark"), Vector3(0, 0.6, 0), Vector3.ZERO, tag, 14)               # fur collar

static func _cloak(body: Node3D, st: Dictionary, tag: String) -> void:
	var main := _m(st)
	var trim := _m(st, "trim")
	_cyl(body, 0.15, 0.17, 0.05, trim, Vector3(0, 0.6, 0.02), Vector3.ZERO, tag, 14)                           # clasp collar
	var slab := _box(body, Vector3(0.36, 0.78, 0.02), main, Vector3(0, 0.22, 0.13), Vector3(0.06, 0, 0), tag)
	slab.mesh = _tapered_slab(0.3, 0.46, 0.78)
	slab.position = Vector3(0, 0.62, 0.13)
	slab.rotation = Vector3(0.05, 0, 0)
	slab.set_meta("sway", 0.05)        # base pitch; PlayerView streams it backwards with speed

static func _tapered_slab(w_top: float, w_bot: float, h: float) -> ArrayMesh:
	var v := PackedVector3Array([Vector3(-w_top * 0.5, 0, 0), Vector3(w_top * 0.5, 0, 0), Vector3(w_bot * 0.5, -h, 0), Vector3(-w_bot * 0.5, -h, 0)])
	var n := PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

static func _legs(parts: Dictionary, id: String, st: Dictionary) -> void:
	var main := _m(st)
	var dark := _m(st, "dark")
	var plate := "greaves" in id
	for side in ["l", "r"]:
		var leg := _p(parts, "leg_" + side)
		var shin := _p(parts, "shin_" + side)
		if leg == null: continue
		var thigh := _seg(shin, 0.44)
		_cyl(leg, 0.108, 0.075, thigh, main, Vector3(0, -thigh * 0.5, 0), Vector3.ZERO, "legs", 14)             # thigh
		_cyl(leg, 0.114, 0.114, 0.04, dark, Vector3(0, -0.02, 0), Vector3.ZERO, "legs", 14)                      # waist band
		if shin != null:
			var foot := _p(parts, "foot_" + side)
			var sl := _seg(foot, 0.42)
			_cyl(shin, 0.078, 0.052, sl, main, Vector3(0, -sl * 0.5, 0), Vector3.ZERO, "legs", 14)             # shin
			if plate: _ell(shin, Vector3(0.075, 0.06, 0.07), dark, Vector3(0, 0.0, -0.02), Vector3.ZERO, "legs")   # knee cop

static func _feet(parts: Dictionary, id: String, st: Dictionary) -> void:
	var main := _m(st)
	var dark := _m(st, "dark")
	for side in ["l", "r"]:
		var foot := _p(parts, "foot_" + side)
		var shin := _p(parts, "shin_" + side)
		if foot == null: continue
		_box(foot, Vector3(0.1, 0.06, 0.26), main, Vector3(0, -0.03, -0.06), Vector3.ZERO, "feet")             # boot foot
		_box(foot, Vector3(0.105, 0.025, 0.27), dark, Vector3(0, -0.07, -0.06), Vector3.ZERO, "feet")         # sole
		_cyl(foot, 0.06, 0.07, 0.2, main, Vector3(0, 0.1, 0.0), Vector3.ZERO, "feet", 12)                       # boot shaft
		if "sabaton" in id: _ell(foot, Vector3(0.05, 0.035, 0.07), dark, Vector3(0, -0.02, -0.19), Vector3.ZERO, "feet")
		if shin == null: continue

static func _hands(parts: Dictionary, id: String, st: Dictionary) -> void:
	var main := _m(st)
	var dark := _m(st, "dark")
	for side in ["l", "r"]:
		var fore := _p(parts, "fore_" + side)
		var hand := _p(parts, "hand_" + side)
		if fore == null: continue
		var fl := _seg(hand, 0.28)
		_cyl(fore, 0.052, 0.045, 0.16, main, Vector3(0, -fl + 0.08, 0), Vector3.ZERO, "hands", 12)             # gauntlet cuff
		_ell(fore, Vector3(0.05, 0.06, 0.045), dark, Vector3(0, -fl - 0.04, 0), Vector3.ZERO, "hands")

static func _back(parts: Dictionary, id: String, st: Dictionary) -> void:
	var body := _p(parts, "body")
	if body == null: return
	var main := _m(st)
	var dark := _m(st, "dark")
	var trim := _m(st, "trim")
	if "pack" in id:
		_box(body, Vector3(0.26, 0.34, 0.14), main, Vector3(0, 0.38, 0.17), Vector3.ZERO, "back")
		_box(body, Vector3(0.22, 0.12, 0.15), dark, Vector3(0, 0.6, 0.17), Vector3.ZERO, "back")
		_cyl(body, 0.06, 0.06, 0.3, trim, Vector3(0, 0.12, 0.17), Vector3(0, 0, PI * 0.5), "back", 10)          # bedroll
		for sx in [-1.0, 1.0]: _box(body, Vector3(0.03, 0.3, 0.02), dark, Vector3(float(sx) * 0.09, 0.4, -0.1), Vector3.ZERO, "back")   # straps
	else:
		_cloak(body, st, "back")

static func _shield(parts: Dictionary, id: String, st: Dictionary) -> void:
	var fore := _p(parts, "fore_l")
	if fore == null: return
	var main := _m(st)
	var dark := _m(st, "dark")
	var trim := _m(st, "trim")
	var hand := _p(parts, "hand_l")
	var fl := _seg(hand, 0.28)
	var lname := "shield_celtic_golden" if (id.begins_with("aegis") or id.begins_with("dragon")) else ("shield_heater" if id.begins_with("mythril") else "shield_round")
	if has_lib(lname):
		_lib(fore, lname, Vector3(0.36 if lname == "shield_celtic_golden" else 0.5, 0, 0), Vector3(-0.09, -fl * 0.6, -0.04), Vector3(0, -PI * 0.5, 0), "shield")
		return
	var big := id.begins_with("aegis") or id.begins_with("mythril") or id.begins_with("dragon")
	var r := 0.3 if big else 0.26
	_cyl(fore, r, r, 0.035, main, Vector3(-0.06, -fl * 0.6, -0.04), Vector3(0, 0, PI * 0.5), "shield", 20)
	_cyl(fore, r * 0.95, r * 0.95, 0.04, trim, Vector3(-0.08, -fl * 0.6, -0.04), Vector3(0, 0, PI * 0.5), "shield", 20)
	_cyl(fore, r * 0.85, r * 0.85, 0.045, main, Vector3(-0.085, -fl * 0.6, -0.04), Vector3(0, 0, PI * 0.5), "shield", 20)
	_ell(fore, Vector3(0.05, 0.05, 0.05), dark, Vector3(-0.1, -fl * 0.6, -0.04), Vector3.ZERO, "shield")        # boss

static func _amulet(parts: Dictionary, id: String, st: Dictionary) -> void:
	var body := _p(parts, "body")
	if body == null: return
	var trim := _m(st, "trim")
	_ell(body, Vector3(0.03, 0.04, 0.015), _m(st), Vector3(0, 0.5, -0.115), Vector3.ZERO, "neck")
	_ell(body, Vector3(0.014, 0.014, 0.014), _m({"main": Color("#7FF0FF"), "dark": Color("#7FF0FF"), "trim": Color("#7FF0FF"), "metal": false, "rough": 0.1, "glow": 0.8, "glow_col": Color("#7FF0FF")}, "main", true), Vector3(0, 0.5, -0.13), Vector3.ZERO, "neck")


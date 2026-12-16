# STATUS: DONE
# PHASE: 6
# DEPENDS: client/character_look.gd, data/outfits.json
# SPEC: Procedural stylised-fantasy male/female 3D character (no imported art needed). Smooth lathe-built torso,
#   limbs and skirts, face with eyes/brows/mouth, hair styles, ear shapes (human / elf / bunny), 10 outfits
#   built from data/outfits.json recipes (crown, cape, armour plates, glow lines, quiver, ghillie, ...).
#   Returns the same rig contract as PlaceholderFactory.make_player: origin at the feet, front = -Z,
#   node meta "parts" = {root, body, head, arm_l, arm_r, leg_l, leg_r, hair, cape, tail} for AnimationDriver, plus the
#   joint pivots fore_l/r (elbows), shin_l/r (knees) and, on the procedural rig, foot_l/r (ankles).
# API:
#   static func build(gender: String, outfit_id: String, look: Dictionary = {}) -> Node3D
#   static func outfit_ids() -> Array ; static func outfit_def(outfit_id, gender) -> Dictionary ; static func look_options() -> Dictionary
#   static func height_of(gender) -> float
# NOTES: Original design. The owner's concept sheets only guided proportions and colour palettes.
#   Metallic values are kept low because the GL Compatibility renderer has no reflection probes.
class_name CharacterBuilder
extends RefCounted

const DATA_PATH := "res://data/outfits.json"
const KNEE_Y := -0.44               # knee height below the hip pivot (procedural rig)
const ANKLE_Y := -0.86              # ankle height below the hip pivot
static var _data: Dictionary = {}
static var _mats: Dictionary = {}
static var _unit_sphere: SphereMesh = null

# ---------------------------------------------------------------------------
# Data access
# ---------------------------------------------------------------------------

static func _load() -> void:
	if not _data.is_empty(): return
	var f := FileAccess.open(DATA_PATH, FileAccess.READ)
	if f == null:
		push_warning("outfits.json missing; using fallback outfit")
		_data = {"outfits": {"starter": {"suit": "#3C7890", "trim": "#D5DDE6", "boots": "#35465A", "legs": "long", "sleeves": "short", "torso": "suit", "parts": []}}, "look_options": {}}
		return
	var parsed = JSON.parse_string(f.get_as_text())
	_data = parsed if typeof(parsed) == TYPE_DICTIONARY else {}

static func outfit_ids() -> Array:
	_load()
	return (_data.get("outfits", {}) as Dictionary).keys()

static func look_options() -> Dictionary:
	_load()
	return _data.get("look_options", {}) as Dictionary

static func outfit_def(outfit_id: String, gender: String) -> Dictionary:
	_load()
	var all: Dictionary = _data.get("outfits", {})
	var base: Dictionary = (all.get(outfit_id, all.get("starter", {})) as Dictionary).duplicate(true)
	var over: Dictionary = base.get(gender, {})
	for k in over: base[k] = over[k]
	base["id"] = outfit_id if all.has(outfit_id) else "starter"
	return base

static func height_of(gender: String) -> float:
	return 1.74 if gender == "female" else 1.86

# ---------------------------------------------------------------------------
# Materials and primitives
# ---------------------------------------------------------------------------

static func _mat(col: Color, kind: String = "cloth", glow: float = 0.0, double_sided: bool = false) -> StandardMaterial3D:
	var key := "%s|%s|%.2f|%s" % [col.to_html(), kind, glow, double_sided]
	if _mats.has(key): return _mats[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.85
	match kind:
		"skin":
			m.roughness = 0.55
			m.metallic = 0.0
			m.metallic_specular = 0.45
			m.emission_enabled = true
			m.emission = col.lightened(0.08)
			m.emission_energy_multiplier = 0.03
		"hair":
			m.roughness = 0.62
			m.metallic_specular = 0.25
		"velvet": m.roughness = 0.95
		"pearl":
			m.roughness = 0.28
			m.metallic = 0.25
		"chrome":
			m.roughness = 0.3
			m.metallic = 0.4
		"gold":
			m.roughness = 0.28
			m.metallic = 0.45
		"latex":
			m.roughness = 0.2
			m.metallic = 0.3
		"lycra": m.roughness = 0.4
		"tactical": m.roughness = 0.6
		"leather": m.roughness = 0.7
		"metal":
			m.roughness = 0.35
			m.metallic = 0.4
		"eye":
			m.roughness = 0.15
		"glass":
			m.roughness = 0.1
			m.albedo_color = Color(col.r, col.g, col.b, 0.55)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = glow
	if double_sided: m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mats[key] = m
	return m

static func _ensure_unit_sphere() -> SphereMesh:
	if _unit_sphere == null:
		_unit_sphere = SphereMesh.new()
		_unit_sphere.radius = 0.5
		_unit_sphere.height = 1.0
		_unit_sphere.radial_segments = 24
		_unit_sphere.rings = 12
	return _unit_sphere

static func _node(parent: Node3D, pivot_name: String, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = pivot_name
	n.position = pos
	parent.add_child(n)
	return n

## Ellipsoid with the given radii.
static func _ell(parent: Node3D, radii: Vector3, mat: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _ensure_unit_sphere()
	mi.scale = radii * 2.0
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi

static func _cyl(parent: Node3D, r_top: float, r_bot: float, h: float, mat: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO, segs: int = 14) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = r_top
	m.bottom_radius = r_bot
	m.height = h
	m.radial_segments = segs
	m.rings = 1
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi

static func _box(parent: Node3D, size: Vector3, mat: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi

## Surface of revolution. profile = Array of [y, rx, rz, z_offset]; ordered bottom -> top.
static func _lathe(parent: Node3D, profile: Array, mat: Material, pos: Vector3 = Vector3.ZERO, segs: int = 20, cap_top: bool = false, cap_bottom: bool = false, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := profile.size()
	for i in rings:
		var p: Array = profile[i]
		var y := float(p[0])
		var rx := float(p[1])
		var rz := float(p[2])
		var zo := float(p[3]) if p.size() > 3 else 0.0
		for j in segs:
			var a := float(j) / float(segs) * TAU
			st.set_uv(Vector2(float(j) / float(segs), float(i) / float(maxi(rings - 1, 1))))
			st.add_vertex(Vector3(cos(a) * rx, y, sin(a) * rz + zo))
	for i in rings - 1:
		for j in segs:
			var j1 := (j + 1) % segs
			var p00 := i * segs + j
			var p01 := i * segs + j1
			var p10 := (i + 1) * segs + j
			var p11 := (i + 1) * segs + j1
			st.add_index(p00)
			st.add_index(p01)
			st.add_index(p10)
			st.add_index(p01)
			st.add_index(p11)
			st.add_index(p10)
	st.generate_normals()
	var mesh := st.commit()
	# caps use their own (duplicated) vertices so rim normals stay smooth
	if cap_top or cap_bottom:
		var cap_st := SurfaceTool.new()
		cap_st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for cap in [true, false]:
			if (cap and not cap_top) or (not cap and not cap_bottom): continue
			var ring_i := rings - 1 if cap else 0
			var q: Array = profile[ring_i]
			var qy := float(q[0])
			var qrx := float(q[1])
			var qrz := float(q[2])
			var qzo := float(q[3]) if q.size() > 3 else 0.0
			var normal := Vector3.UP if cap else Vector3.DOWN
			for j in segs:
				var a0 := float(j) / float(segs) * TAU
				var a1 := float(j + 1) / float(segs) * TAU
				var c := Vector3(0, qy, qzo)
				var v0 := Vector3(cos(a0) * qrx, qy, sin(a0) * qrz + qzo)
				var v1 := Vector3(cos(a1) * qrx, qy, sin(a1) * qrz + qzo)
				var tri: Array = [c, v1, v0] if cap else [c, v0, v1]
				for v in tri:
					cap_st.set_normal(normal)
					cap_st.add_vertex(v as Vector3)
		var cap_mesh := cap_st.commit()
		var arrays := cap_mesh.surface_get_arrays(0)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	for s in mesh.get_surface_count(): mi.set_surface_override_material(s, mat)
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi

## Double-sided curved cloth strip hanging from y=0 down to y=-length (cape, train, veil).
static func _cloth(parent: Node3D, top_w: float, bot_w: float, length: float, curve: float, mat: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 8
	var cols := 6
	for r in rows + 1:
		var t := float(r) / float(rows)
		var w := lerpf(top_w, bot_w, t)
		for c in cols + 1:
			var u := float(c) / float(cols) - 0.5
			var x := u * w
			var z := curve * (t * t) + (u * u) * 0.5 * (0.2 + t * 0.5)
			st.set_uv(Vector2(float(c) / float(cols), t))
			st.add_vertex(Vector3(x, -t * length, z))
	for r in rows:
		for c in cols:
			var a := r * (cols + 1) + c
			var b := a + 1
			var d := a + cols + 1
			var e := d + 1
			st.add_index(a)
			st.add_index(b)
			st.add_index(d)
			st.add_index(b)
			st.add_index(e)
			st.add_index(d)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi

# ---------------------------------------------------------------------------
# Build
# ---------------------------------------------------------------------------

const SCIFI_GIRL := "res://assets/characters/scifi_girl_rigged.scn"

## Imported, skinned female model (Scifi Girl v.01 by patrix, CC BY-NC-SA 4.0 — see assets/CREDITS.md). It was
## rigged by tools/rig_scifi_girl.gd. Plain Node3D pivots carry the same part names as the procedural rig, so
## AnimationDriver works unchanged; RigSync copies them onto the skeleton. Outfits / look options do not apply to her.
static func _build_imported_female() -> Node3D:
	if not ResourceLoader.exists(SCIFI_GIRL): return null
	var scene := load(SCIFI_GIRL) as PackedScene
	if scene == null: return null
	var model := scene.instantiate() as Node3D
	if model == null: return null
	var skel := model.get_node_or_null("Skeleton3D") as Skeleton3D
	if skel == null: return null
	var root := Node3D.new()
	root.name = "Character"
	var rig := _node(root, "rig", Vector3.ZERO)
	rig.add_child(model)
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).visibility_range_end = 60.0
	var proxies := {}
	for part in ["body", "head", "arm_l", "arm_r", "leg_l", "leg_r", "chest", "hips"]:
		proxies[part] = _node(rig, part + "_pivot", Vector3.ZERO)
	(proxies["arm_l"] as Node3D).position = Vector3(-0.19, 1.40, 0)   # shoulder pivots: held items attach here
	(proxies["arm_r"] as Node3D).position = Vector3(0.19, 1.40, 0)
	# Elbow / knee proxies hang off the arm / leg proxies at the skeleton's own joint offsets. AnimationDriver bends them
	# and RigSync copies the result onto the fore_* / shin_* bones (the hand proxy also carries held items).
	for side in ["l", "r"]:
		var sx := -1.0 if side == "l" else 1.0
		var arm_p := proxies["arm_" + side] as Node3D
		proxies["fore_" + side] = _node(arm_p, "fore_" + side + "_pivot", Vector3(sx * 0.08, -0.32, 0))
		var leg_p := proxies["leg_" + side] as Node3D
		leg_p.position = Vector3(sx * 0.09, 0.9, 0)
		proxies["shin_" + side] = _node(leg_p, "shin_" + side + "_pivot", Vector3(0, -0.43, 0))
	var sync := RigSync.new()
	sync.name = "RigSync"
	root.add_child(sync)
	sync.setup(skel, proxies)
	rig.add_child(_blob_shadow(0.5))
	var parts := {"root": rig}
	for part in proxies: parts[part] = proxies[part]
	root.set_meta("parts", parts)
	root.set_meta("gender", "female")
	root.set_meta("outfit_id", "starter")
	root.set_meta("height", height_of("female"))
	root.set_meta("imported", true)
	return root

static func build(gender: String, outfit_id: String, look: Dictionary = {}) -> Node3D:
	_load()
	var hero_id := OwnerHeroes.id_from_outfit(outfit_id)       # "hero_<id>": one of the owner's four characters
	if hero_id != "":
		var hero := OwnerHeroes.build(hero_id)
		if hero != null:
			OwnerHeroes.apply_look(hero, hero_id, look if not look.is_empty() else CharacterLook.defaults("female"))
			return hero
	if gender == "female":
		var imported := _build_imported_female()
		if imported != null: return imported
	var female := gender == "female"
	var g := "female" if female else "male"
	var def := outfit_def(outfit_id, g)
	var opts := look_options()
	var lk := CharacterLook.defaults(g)
	for k in look: lk[k] = int(look[k])
	var skin_list: Array = opts.get("skin_tones", ["#E8B892", "#EBC09A", "#D4A07A"])
	var hair_list: Array = opts.get("hair_colors", ["#5B3A22"])
	var eye_list: Array = opts.get("eye_colors", ["#3A7FD0"])
	var ear_list: Array = opts.get("ears", ["human"])
	var hair_styles: Array = opts.get("hair_styles", ["short"])
	var skin_col := Color(str(skin_list[clampi(int(lk["skin"]), 0, skin_list.size() - 1)]))
	var hair_col := Color(str(hair_list[clampi(int(lk["hair_color"]), 0, hair_list.size() - 1)]))
	var eye_col := Color(str(eye_list[clampi(int(lk["eyes"]), 0, eye_list.size() - 1)]))
	var ears := str(ear_list[clampi(int(lk["ears"]), 0, ear_list.size() - 1)])
	var hair_style := str(hair_styles[clampi(int(lk["hair_style"]), 0, hair_styles.size() - 1)])

	var suit_col := Color(str(def.get("suit", "#3C7890")))
	var trim_col := Color(str(def.get("trim", "#D5DDE6")))
	var boot_col := Color(str(def.get("boots", "#35465A")))
	var glove_str := str(def.get("gloves", ""))
	var glow_str := str(def.get("glow", ""))
	var kind := str(def.get("material", "cloth"))
	var parts_list: Array = def.get("parts", [])
	var torso_style := str(def.get("torso", "suit"))
	var legs_style := str(def.get("legs", "long"))
	var sleeves := str(def.get("sleeves", "long"))

	var skin := _mat(skin_col, "skin")
	var suit := _mat(suit_col, kind)
	var suit2 := _mat(suit_col, kind, 0.0, true)
	var trim := _mat(trim_col, "gold" if str(def.get("id", "")) == "royalty" else "metal")
	var boots := _mat(boot_col, "leather")
	var hair := _mat(hair_col, "hair")

	# dimensions ----------------------------------------------------------
	var hip_h := 0.86 if female else 0.97
	var hip_x := 0.112 if female else 0.105
	var shoulder_x := 0.195 if female else 0.285
	var shoulder_y := 0.53 if female else 0.56

	var root := Node3D.new()
	root.name = "Character"
	var rig := _node(root, "rig", Vector3.ZERO)
	var body := _node(rig, "body", Vector3(0, hip_h, 0))

	# torso -------------------------------------------------------------------
	var torso_mat: Material = skin
	if torso_style in ["suit", "coat", "bodice"]: torso_mat = suit
	var torso_profile: Array
	if female:
		# Athletic feminine silhouette closer to the high-poly reference
		# wider hips, defined waist, fuller chest, softer shoulders
		torso_profile = [
			[-0.05, 0.145, 0.115, 0.0],   # hip
			[0.04, 0.155, 0.125, 0.0],
			[0.12, 0.135, 0.110, 0.0],   # waist
			[0.20, 0.125, 0.102, 0.0],
			[0.30, 0.155, 0.125, 0.0],   # underbust
			[0.38, 0.175, 0.140, 0.0],   # bust
			[0.46, 0.168, 0.128, 0.0],
			[0.52, 0.145, 0.110, 0.0],
			[0.58, 0.095, 0.078, 0.0],   # upper chest
			[0.64, 0.055, 0.052, 0.0],   # neck base
			[0.72, 0.045, 0.045, 0.0]
		]
	else:
		torso_profile = [[-0.08, 0.155, 0.115, 0.0], [0.02, 0.19, 0.13, 0.0], [0.12, 0.185, 0.125, 0.0], [0.22, 0.17, 0.12, 0.0], [0.34, 0.2, 0.135, 0.0], [0.45, 0.235, 0.145, 0.0], [0.54, 0.245, 0.13, 0.0], [0.60, 0.17, 0.10, 0.0], [0.65, 0.075, 0.07, 0.0], [0.74, 0.062, 0.062, 0.0]]
	_lathe(body, torso_profile, torso_mat, Vector3.ZERO, 26)
	# More readable human anatomy: pelvis, obliques and shoulder/clavicle transitions.
	# These low-poly forms overlap the main torso slightly to avoid a segmented mannequin look.
	var pelvis_mat: Material = suit if legs_style != "shorts" else skin
	_ell(body, Vector3(0.17 if female else 0.19, 0.105, 0.12), pelvis_mat, Vector3(0, -0.035, 0.012))
	for sx in [-1.0, 1.0]:
		_ell(body, Vector3(0.07 if female else 0.09, 0.085, 0.09), torso_mat, Vector3(float(sx) * (0.125 if female else 0.16), 0.48, 0.0), Vector3(0, 0, float(sx) * -0.16))
	# A narrow neck blends the head into the shoulder line rather than floating above it.
	_ell(body, Vector3(0.055, 0.105, 0.055), skin, Vector3(0, 0.655, 0.0))
	var chest_node: Node3D = null
	var hips_node: Node3D = null
	if female:
		# Chest pivot for secondary bounce during locomotion
		chest_node = _node(body, "chest", Vector3(0, 0.40, -0.02))
		for sx in [-1.0, 1.0]:
			_ell(chest_node, Vector3(0.066, 0.062, 0.06), torso_mat, Vector3(float(sx) * 0.07, 0.0, -0.062))
		# Hips pivot for sway (visual mass at pelvis)
		hips_node = _node(body, "hips", Vector3(0, -0.02, 0.02))
		_ell(hips_node, Vector3(0.155, 0.09, 0.12), pelvis_mat, Vector3(0, 0.0, 0.0))
		for sx in [-1.0, 1.0]:
			_ell(hips_node, Vector3(0.07, 0.085, 0.075), pelvis_mat, Vector3(float(sx) * 0.085, -0.02, 0.012))
	else:
		# pecs + shoulders mass
		for sx in [-1.0, 1.0]:
			_ell(body, Vector3(0.085, 0.065, 0.06), torso_mat, Vector3(float(sx) * 0.095, 0.44, -0.085))
	# neck is part of the torso lathe (always skin where visible)
	_ell(body, Vector3(0.052, 0.06, 0.052), skin, Vector3(0, 0.67 if female else 0.70, 0))
	if female:
		# collarbone / upper chest soft mass for a more feminine silhouette
		for sx in [-1.0, 1.0]:
			pass


	# Small layered survival details keep the starter avatar readable at mobile scale.
	# They are low-poly primitives, shared materials, and intentionally inexpensive.
	var belt_mat := _mat(Color(str(def.get("trim", "#C29A61"))), "leather")
	_cyl(body, 0.156 if female else 0.19, 0.162 if female else 0.19, 0.06, belt_mat, Vector3(0, 0.05 if female else 0.015, 0), Vector3.ZERO, 22)
	_box(body, Vector3(0.06, 0.06, 0.02), _mat(Color("#D5B46B"), "metal"), Vector3(0, 0.05 if female else 0.02, -0.135 if female else -0.145))
	# Neck scarf/collar adds a clear silhouette break between head and torso.
	_cyl(body, 0.062, 0.076, 0.045, _mat(trim_col.darkened(0.12), "cloth"), Vector3(0, 0.6, 0.0), Vector3.ZERO, 16)
	# clothing overlays on a skin torso ---------------------------------------
	if torso_style == "halter" or torso_style == "crop":
		var bust_y := 0.40
		_lathe(body, [[bust_y - 0.075, 0.150, 0.118, -0.004], [bust_y, 0.172, 0.138, -0.012], [bust_y + 0.075, 0.150, 0.116, -0.004]], suit, Vector3.ZERO, 22, false, false)
		_cyl(body, 0.012, 0.012, 0.24, suit, Vector3(0.0, 0.58, -0.02), Vector3(0, 0, PI * 0.5), 6)
		_box(body, Vector3(0.012, 0.16, 0.012), suit, Vector3(-0.05, 0.5, -0.07), Vector3(0, 0, -0.15))
		_box(body, Vector3(0.012, 0.16, 0.012), suit, Vector3(0.05, 0.5, -0.07), Vector3(0, 0, 0.15))
	if torso_style == "one_shoulder":
		_lathe(body, [[0.28, 0.2, 0.14, 0.0], [0.42, 0.245, 0.15, 0.0], [0.56, 0.24, 0.13, 0.0]], suit, Vector3.ZERO, 22, false, false, Vector3(0, 0, 0.0))
		_ell(body, Vector3(0.12, 0.07, 0.11), suit, Vector3(0.2, 0.56, 0.0))
	if torso_style == "coat":
		# male coat front panels / high collar
		_cyl(body, 0.085, 0.085, 0.08, trim, Vector3(0, 0.68, 0.0), Vector3.ZERO, 14)
	if torso_style == "bodice":
		_lathe(body, [[0.12, 0.172, 0.13, 0.0], [0.2, 0.123, 0.1, 0.0], [0.3, 0.14, 0.113, 0.0]], trim, Vector3.ZERO, 22, false, false)
		_ell(body, Vector3(0.14, 0.075, 0.07), skin, Vector3(0, 0.5, -0.085))

	# head ------------------------------------------------------------------------
	var head_y := 0.80 if female else 0.84
	var head := _node(body, "head", Vector3(0, head_y - 0.12, 0))
	var hr := Vector3(0.122, 0.138, 0.126) if female else Vector3(0.126, 0.14, 0.13)
	_ell(head, hr, skin, Vector3(0, 0.12, 0))
	_ell(head, Vector3(hr.x * 0.78, hr.y * 0.55, hr.z * 0.78), skin, Vector3(0, 0.055, -0.03))   # jaw / chin
	# Cheekbones and a subtle nose bridge add a more human face profile at gameplay distance.
	_ell(head, Vector3(0.008, 0.02, 0.01), skin, Vector3(0, 0.092, -hr.z + 0.004))
	_build_face(head, female, skin_col, eye_col, hair_col, hr)
	_build_ears(head, ears, skin, skin_col, hr)
	var hair_parts := _build_hair(head, body, hair_style, hair, hr, female, parts_list.has("hoodie_hood") or parts_list.has("ghillie"))

	# arms ----------------------------------------------------------------------------
	var arm_mat_upper: Material = skin
	var arm_mat_lower: Material = skin
	if sleeves == "long":
		arm_mat_upper = suit
		arm_mat_lower = suit
	elif sleeves == "short":
		arm_mat_upper = suit
	var glove_mat: Material = skin
	if glove_str != "": glove_mat = _mat(Color(glove_str), kind)
	var arm_nodes: Dictionary = {}
	var fore_nodes: Dictionary = {}
	for side in [-1, 1]:
		var arm := _node(body, "arm_l" if side < 0 else "arm_r", Vector3(float(side) * shoulder_x, shoulder_y, 0))
		var ar := 0.054 if female else 0.062
		_ell(arm, Vector3(ar * 1.02, ar * 1.1, ar * 1.02), arm_mat_upper, Vector3(0, -0.03, 0))   # rounded deltoid
		_lathe(arm, [[-0.30, ar * 0.72, ar * 0.72, 0.0], [-0.16, ar * 0.9, ar * 0.9, 0.0], [0.0, ar * 1.05, ar * 1.0, 0.0]], arm_mat_upper, Vector3.ZERO, 14)
		var fore := _node(arm, "fore", Vector3(0, -0.30, 0))
		fore.rotation.x = 0.24 if female else 0.1
		fore_nodes[side] = fore
		_lathe(fore, [[-0.28, ar * 0.5, ar * 0.5, 0.0], [-0.16, ar * 0.68, ar * 0.68, 0.0], [0.0, ar * 0.72, ar * 0.72, 0.0]], arm_mat_lower, Vector3.ZERO, 14)
		_ell(fore, Vector3(ar * 0.78, ar * 0.9, ar * 0.62), glove_mat, Vector3(0, -0.32, 0))
		# Elbow and forearm volume give the arm a jointed, tapered silhouette.
		_ell(arm, Vector3(ar * 0.72, ar * 0.78, ar * 0.72), arm_mat_lower, Vector3(0, -0.31, 0.0))
		if glove_str != "":
			_cyl(fore, ar * 0.62, ar * 0.55, 0.07, glove_mat, Vector3(0, -0.25, 0), Vector3.ZERO, 12)
		if parts_list.has("wrist_wraps"):
			_cyl(fore, ar * 0.6, ar * 0.6, 0.06, _mat(trim_col, "leather"), Vector3(0, -0.24, 0), Vector3.ZERO, 10)
		arm.rotation.z = float(side) * (-0.17 if female else -0.11)
		arm_nodes[side] = arm
	var arm_l: Node3D = arm_nodes[-1]
	var arm_r: Node3D = arm_nodes[1]

	# legs ------------------------------------------------------------------------------
	var leg_mat: Material = skin
	if legs_style in ["long", "coat_tails"]: leg_mat = suit
	var leg_nodes: Dictionary = {}
	var shin_nodes: Dictionary = {}
	var foot_nodes: Dictionary = {}
	for side in [-1, 1]:
		var leg := _node(rig, "leg_l" if side < 0 else "leg_r", Vector3(float(side) * hip_x, hip_h - 0.02, 0))
		var lr := 0.104 if female else 0.112
		# Real knee and ankle joints: the leg is a thigh (this node) + a shin pivot at the knee + a foot pivot at the
		# ankle, so AnimationDriver can bend the knee and roll the foot like a person (parts shin_*, foot_*).
		var shin := _node(leg, "shin", Vector3(0, KNEE_Y, 0))
		var foot := _node(shin, "foot", Vector3(0, ANKLE_Y - KNEE_Y, 0))
		_lathe(leg, [[-0.44, lr * 0.52, lr * 0.54, 0.0], [-0.36, lr * 0.62, lr * 0.62, 0.0], [-0.22, lr * 0.84, lr * 0.84, 0.0], [-0.08, lr * 0.98, lr * 0.96, 0.0], [0.02, lr * 1.0, lr * 0.98, 0.0]], leg_mat, Vector3.ZERO, 18)
		_lathe(shin, [[-0.42, 0.034, 0.034, 0.0], [-0.32, 0.040, 0.042, 0.0], [-0.24, lr * 0.52, lr * 0.56, 0.004], [-0.16, lr * 0.66, lr * 0.72, 0.012], [-0.08, lr * 0.60, lr * 0.62, 0.006], [0.0, lr * 0.52, lr * 0.54, 0.0]], leg_mat, Vector3.ZERO, 18)
		_ell(shin, Vector3(lr * 0.62, 0.07, lr * 0.6), leg_mat, Vector3.ZERO)   # knee cap hides the joint seam while bent
		if legs_style == "shorts":
			_lathe(leg, [[-0.26, lr * 0.84, lr * 0.84, 0.0], [-0.12, lr * 0.93, lr * 0.93, 0.0], [0.03, lr * 1.08, lr * 1.07, 0.0]], suit, Vector3.ZERO, 16)
		# foot / boot
		var barefoot := false
		var boot_mat: Material = skin if barefoot else boots
		if not barefoot:
			_lathe(shin, [[-0.44, 0.05, 0.05, 0.0], [-0.32, 0.058, 0.06, 0.0], [-0.22, lr * 0.66, lr * 0.74, 0.008], [-0.14, lr * 0.72, lr * 0.78, 0.012]], boots, Vector3.ZERO, 14)
		# Distinct knee, calf and ankle transitions make the legs read as limbs, not tapered posts.
		_ell(foot, Vector3(0.05, 0.04, 0.115), boot_mat, Vector3(0, -0.005, -0.045))
		if barefoot:
			_ell(foot, Vector3(0.052, 0.012, 0.12), _mat(boot_col, "leather"), Vector3(0, -0.04, -0.045))
		if parts_list.has("knee_pads"):
			_ell(shin, Vector3(0.062, 0.05, 0.045), _mat(trim_col, "metal"), Vector3(0, -0.02, -0.04))
		_ell(leg, Vector3(lr * 1.02, 0.1, lr * 1.0), pelvis_mat if legs_style == "shorts" else leg_mat, Vector3(0, -0.01, 0))
		leg_nodes[side] = leg
		shin_nodes[side] = shin
		foot_nodes[side] = foot
	var leg_l: Node3D = leg_nodes[-1]
	var leg_r: Node3D = leg_nodes[1]

	# Small silhouette details make the starter survivor read as a complete person even
	# before any premium outfit is equipped: palms, fingers, collar, belt and boot cuffs.
	for side in [-1.0, 1.0]:
		var arm_node: Node3D = fore_nodes[-1 if side < 0.0 else 1]
		_ell(arm_node, Vector3(0.045, 0.035, 0.055), skin, Vector3(0.0, -0.34, -0.018))
		for finger in 3:
			var fx := (float(finger) - 1.0) * 0.025
			_ell(arm_node, Vector3(0.010, 0.027, 0.012), skin, Vector3(fx, -0.382, -0.025))
		if not str(def.get("id", "starter")) == "starter":
			_cyl(arm_node, 0.052, 0.052, 0.045, _mat(trim_col, "leather"), Vector3(0.0, -0.24, 0.0), Vector3.ZERO, 12)
	# A simple belt and central clasp are part of the starter outfit, not an unlock.
	# Collar and chest seam add depth without changing outfit stats or equipment slots.
	_lathe(body, [[0.60, 0.085, 0.075, 0.0], [0.65, 0.078, 0.07, 0.0]], _mat(trim_col.darkened(0.08), "cloth"), Vector3.ZERO, 18)

	# skirts / gowns / coat tails (move with the body) -------------------------------
	var cape_node: Node3D = null
	match legs_style:
		"gown":
			_lathe(body, [[-0.86, 0.46, 0.4, 0.04], [-0.55, 0.36, 0.32, 0.02], [-0.25, 0.27, 0.22, 0.0], [0.0, 0.2, 0.15, 0.0], [0.17, 0.12, 0.1, 0.0]], suit, Vector3.ZERO, 26, false, false)
			_lathe(body, [[-0.86, 0.465, 0.405, 0.04], [-0.84, 0.455, 0.395, 0.04]], trim, Vector3.ZERO, 26, false, false)
		"coat_tails":
			_lathe(body, [[-0.58, 0.3, 0.2, 0.05], [-0.3, 0.26, 0.18, 0.03], [0.0, 0.215, 0.15, 0.0], [0.15, 0.17, 0.125, 0.0]], suit, Vector3.ZERO, 22, false, false)
			_lathe(body, [[-0.585, 0.302, 0.202, 0.05], [-0.56, 0.296, 0.196, 0.05]], trim, Vector3.ZERO, 22, false, false)
		"loincloth":
			_box(body, Vector3(0.24, 0.3, 0.02), suit, Vector3(0, -0.14, -0.13), Vector3(-0.05, 0, 0))
			_box(body, Vector3(0.24, 0.26, 0.02), suit, Vector3(0, -0.12, 0.12), Vector3(0.05, 0, 0))
		"skirt_short":
			_lathe(body, [[-0.3, 0.3, 0.26, 0.0], [0.0, 0.2, 0.15, 0.0], [0.17, 0.12, 0.1, 0.0]], suit, Vector3.ZERO, 22, false, false)
	if legs_style == "shorts" or legs_style == "loincloth":
		_lathe(body, [[-0.06, 0.15, 0.115, 0.0], [0.03, 0.18, 0.13, 0.0], [0.1, 0.18, 0.126, 0.0]], suit, Vector3.ZERO, 20, false, false)

	# accessories ---------------------------------------------------------------------
	var glow_col := Color(glow_str) if glow_str != "" else Color(0.3, 0.9, 1.0)
	var glow_mat := _mat(glow_col, "cloth", 2.2)
	for part in parts_list:
		match str(part):
			"crown":
				_make_crown(head, hr, trim, false)
			"tiara":
				_make_crown(head, hr, trim, true)
			"halo":
				var halo := _cyl(head, 0.17, 0.17, 0.012, glow_mat, Vector3(0, 0.36, 0.0), Vector3.ZERO, 28)
				halo.mesh = _ring_mesh(0.17, 0.012, 28)
			"cape":
				cape_node = _node(body, "cape", Vector3(0, shoulder_y + 0.08, 0.1))
				_cloth(cape_node, 0.4, 0.78, 1.25, 0.26, suit2, Vector3.ZERO)
				_cloth(cape_node, 0.41, 0.8, 0.07, 0.26, _mat(trim_col, "gold", 0.0, true), Vector3(0, -1.18, 0.0))
				_ell(body, Vector3(0.2, 0.04, 0.09), trim, Vector3(0, shoulder_y + 0.09, 0.02))
			"train":
				cape_node = _node(body, "cape", Vector3(0, -0.02, 0.14))
				_cloth(cape_node, 0.28, 0.62, 0.95, 0.5, suit2, Vector3.ZERO, Vector3(0.0, 0.0, 0.0))
			"veil":
				_cloth(head, 0.28, 0.4, 0.42, 0.12, _mat(Color(0.95, 0.88, 0.9, 0.55), "cloth", 0.0, true), Vector3(0, 0.26, 0.08))
			"shoulder_pads":
				for sx in [-1.0, 1.0]:
					var pad_mat := _mat(trim_col, "metal") if str(def.get("id", "")) != "royalty" else trim
					_ell(body, Vector3(0.1 if female else 0.125, 0.06, 0.11 if female else 0.13), pad_mat, Vector3(float(sx) * (shoulder_x + 0.01), shoulder_y + 0.07, 0.0), Vector3(0, 0, float(sx) * -0.25))
					if glow_str != "": _ell(body, Vector3(0.05, 0.012, 0.06), glow_mat, Vector3(float(sx) * (shoulder_x + 0.01), shoulder_y + 0.125, 0.0), Vector3(0, 0, float(sx) * -0.25))
			"chest_plate":
				var plate_mat := _mat(trim_col, "metal")
				if female:
					_lathe(body, [[0.35, 0.168, 0.133, -0.004], [0.42, 0.185, 0.145, -0.012], [0.5, 0.172, 0.118, -0.004]], plate_mat, Vector3.ZERO, 22, false, false)
				else:
					_lathe(body, [[0.3, 0.215, 0.14, -0.006], [0.45, 0.255, 0.155, -0.012], [0.55, 0.255, 0.135, -0.006]], plate_mat, Vector3.ZERO, 22, false, false)
				if glow_str != "": _box(body, Vector3(0.02, 0.15, 0.01), glow_mat, Vector3(0, 0.42, -0.155))
			"belt":
				_lathe(body, [[0.14, 0.18 if female else 0.19, 0.134, 0.0], [0.2, 0.125 if female else 0.178, 0.1, 0.0]], _mat(trim_col, "leather"), Vector3(0, -0.02, 0), 22, false, false)
				_box(body, Vector3(0.05, 0.045, 0.01), _mat(Color("#D9B65B"), "gold"), Vector3(0, 0.15, -0.128))
			"pouches":
				for sx in [-1.0, 1.0]:
					_box(body, Vector3(0.07, 0.09, 0.05), _mat(trim_col, "leather"), Vector3(float(sx) * 0.17, 0.0, -0.01))
			"backpack":
				_box(body, Vector3(0.3, 0.38, 0.12), _mat(trim_col, "metal"), Vector3(0, 0.38, 0.17))
				_box(body, Vector3(0.22, 0.04, 0.02), glow_mat, Vector3(0, 0.45, 0.235))
			"quiver":
				var q := _node(body, "quiver", Vector3(0.06, 0.38, 0.14))
				q.rotation = Vector3(0.0, 0.0, -0.35)
				_cyl(q, 0.05, 0.045, 0.5, _mat(Color("#6B4A2B"), "leather"), Vector3.ZERO, Vector3.ZERO, 10)
				for i in 4:
					var ax := -0.025 + float(i % 2) * 0.05
					_cyl(q, 0.006, 0.006, 0.2, _mat(Color("#C9B88A"), "cloth"), Vector3(ax, 0.32, -0.01 + float(i / 2) * 0.03), Vector3.ZERO, 5)
					_cyl(q, 0.016, 0.0, 0.05, _mat(Color("#D63A3A"), "cloth"), Vector3(ax, 0.43, -0.01 + float(i / 2) * 0.03), Vector3.ZERO, 5)
				_cyl(body, 0.012, 0.012, 0.46, _mat(Color("#6B4A2B"), "leather"), Vector3(0, 0.42, -0.0), Vector3(0, 0, 0.55), 5)
			"scarf":
				_lathe(body, [[0.6, 0.095, 0.088, 0.0], [0.67, 0.088, 0.082, 0.0]], _mat(trim_col, "cloth"), Vector3.ZERO, 16, false, false)
				_cloth(body, 0.07, 0.1, 0.4, -0.04, _mat(trim_col, "cloth", 0.0, true), Vector3(0.06, 0.62, -0.1))
			"goggles":
				for sx in [-1.0, 1.0]:
					_cyl(head, 0.03, 0.03, 0.02, _mat(Color("#8A6A3A"), "metal"), Vector3(float(sx) * 0.05, 0.215, -0.105), Vector3(PI * 0.5, 0, 0), 12)
					_cyl(head, 0.022, 0.022, 0.024, _mat(Color("#9FD6E8"), "glass"), Vector3(float(sx) * 0.05, 0.215, -0.108), Vector3(PI * 0.5, 0, 0), 12)
				_box(head, Vector3(0.24, 0.02, 0.2), _mat(Color("#4D3B29"), "leather"), Vector3(0, 0.215, -0.01))
			"visor":
				_box(head, Vector3(0.2, 0.036, 0.02), glow_mat, Vector3(0, 0.13, -0.112))
			"mask":
				_ell(head, Vector3(0.075, 0.06, 0.06), _mat(trim_col, "tactical"), Vector3(0, 0.045, -0.085))
				_cyl(head, 0.026, 0.03, 0.05, _mat(Color("#2B2B2B"), "metal"), Vector3(0, 0.03, -0.14), Vector3(PI * 0.5, 0, 0), 10)
				for sx in [-1.0, 1.0]:
					_cyl(head, 0.026, 0.026, 0.012, _mat(Color("#9FD6E8"), "glass"), Vector3(float(sx) * 0.05, 0.13, -0.108), Vector3(PI * 0.5, 0, 0), 12)
			"hoodie_hood":
				_ell(body, Vector3(0.12, 0.09, 0.1), suit, Vector3(0, 0.66, 0.07))
				_box(body, Vector3(0.22, 0.12, 0.02), suit, Vector3(0, 0.12, -0.12))
				_box(body, Vector3(0.015, 0.08, 0.015), trim, Vector3(-0.04, 0.55, -0.11))
				_box(body, Vector3(0.015, 0.08, 0.015), trim, Vector3(0.04, 0.55, -0.11))
			"bag_strap":
				_cyl(body, 0.016, 0.016, 0.7, _mat(Color("#14151A"), "cloth"), Vector3(0, 0.3, -0.005), Vector3(0.0, 0.0, 0.72), 6)
				_box(body, Vector3(0.18, 0.13, 0.08), _mat(Color("#14151A"), "cloth"), Vector3(-0.2, 0.02, 0.12))
			"ghillie":
				for i in 16:
					var a := float(i) * 2.4
					var leaf_pos := Vector3(cos(a) * 0.2, 0.3 + float(i % 5) * 0.07, sin(a) * 0.11)
					_cyl(body, 0.0, 0.035, 0.18, _mat(Color("#3F5A2A").lerp(Color("#6C8A3A"), float(i % 3) / 3.0), "cloth"), leaf_pos + Vector3(0, -0.04, 0), Vector3(sin(a) * 0.5, 0, -cos(a) * 0.3), 4)
				for sx in [-1.0, 1.0]:
					for k in 5:
						_cyl(arm_l if sx < 0 else arm_r, 0.0, 0.03, 0.16, _mat(Color("#3F5A2A").lerp(Color("#6C8A3A"), float(k % 3) / 3.0), "cloth"), Vector3(float(sx) * 0.03, -0.1 - float(k) * 0.08, 0.02 * float(k % 2)), Vector3(0, 0, float(sx) * 0.4), 4)
				_ell(head, Vector3(hr.x * 1.12, hr.y * 0.8, hr.z * 1.1), _mat(Color("#4F6A33"), "cloth"), Vector3(0, 0.2, 0.03))
			"glow_lines":
				for sx in [-1.0, 1.0]:
					_box(body, Vector3(0.01, 0.34, 0.01), glow_mat, Vector3(float(sx) * 0.12, 0.3, -0.115))
					_box(arm_l if sx < 0 else arm_r, Vector3(0.008, 0.5, 0.008), glow_mat, Vector3(0.0, -0.3, -0.05 if female else -0.062))
					(leg_l if sx < 0 else leg_r).add_child(_glow_strip(glow_mat, 0.7))
				_box(body, Vector3(0.012, 0.22, 0.01), glow_mat, Vector3(0, 0.3, -0.12))
			"racing_stripes":
				var s_mat := _mat(trim_col, "lycra", 0.35)
				for sx in [-1.0, 1.0]:
					_box(body, Vector3(0.035, 0.5, 0.01), s_mat, Vector3(float(sx) * 0.13, 0.3, -0.108))
					_box(arm_l if sx < 0 else arm_r, Vector3(0.03, 0.5, 0.006), s_mat, Vector3(0.0, -0.3, -0.056))
					(leg_l if sx < 0 else leg_r).add_child(_glow_strip(s_mat, 0.7, 0.03))
			"gold_trim":
				_cyl(body, 0.19, 0.19, 0.015, trim, Vector3(0, 0.17, 0.0), Vector3.ZERO, 22)
				for sx in [-1.0, 1.0]:
					_cyl(arm_l if sx < 0 else arm_r, 0.052, 0.052, 0.035, trim, Vector3(0, -0.5, 0.0), Vector3.ZERO, 12)
	# soft blob shadow so the character sits on the ground (real shadows are off for low-end phones)
	rig.add_child(_blob_shadow(0.5 if female else 0.55))

	var parts := {"root": rig, "body": body, "head": head, "arm_l": arm_l, "arm_r": arm_r, "leg_l": leg_l, "leg_r": leg_r}
	parts["fore_l"] = fore_nodes[-1]      # elbows
	parts["fore_r"] = fore_nodes[1]
	parts["shin_l"] = shin_nodes[-1]      # knees
	parts["shin_r"] = shin_nodes[1]
	parts["foot_l"] = foot_nodes[-1]      # ankles
	parts["foot_r"] = foot_nodes[1]
	if hair_parts.has("hair"): parts["hair"] = hair_parts["hair"]
	if cape_node != null: parts["cape"] = cape_node
	if chest_node != null: parts["chest"] = chest_node
	if hips_node != null: parts["hips"] = hips_node
	root.set_meta("parts", parts)
	root.set_meta("gender", g)
	root.set_meta("outfit_id", str(def.get("id", "starter")))
	root.set_meta("height", height_of(g))
	return root

static func _glow_strip(mat: Material, length: float, width: float = 0.014) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(width, length, 0.01)
	mi.mesh = box
	mi.material_override = mat
	mi.position = Vector3(0.05, -0.4, -0.085)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

static func _ring_mesh(radius: float, thickness: float, segs: int) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = radius - thickness
	t.outer_radius = radius + thickness
	t.rings = segs
	t.ring_segments = 8
	return t

static func _blob_shadow(radius: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(radius * 2.0, radius * 2.0)
	mi.mesh = quad
	var tex := GradientTexture2D.new()
	var grad := Gradient.new()
	grad.set_color(0, Color(0, 0, 0, 0.45))
	grad.set_color(1, Color(0, 0, 0, 0.0))
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 64
	tex.height = 64
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = tex
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.rotation = Vector3(-PI * 0.5, 0, 0)
	mi.position = Vector3(0, 0.03, 0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.name = "BlobShadow"
	return mi

# ---------------------------------------------------------------------------
# Face, ears, hair, crown
# ---------------------------------------------------------------------------

static func _build_face(head: Node3D, female: bool, skin_col: Color, eye_col: Color, hair_col: Color, hr: Vector3) -> void:
	# Stylised, readable face: small natural eyes, soft brows, tiny nose, gentle lips.
	var eye_x := hr.x * (0.40 if female else 0.42)
	var eye_y := 0.112
	var surf := sqrt(maxf(0.2, 1.0 - pow(eye_x / hr.x, 2.0) - pow((eye_y - 0.12) / hr.y, 2.0)))
	var ez := -hr.z * surf + 0.004
	var white := _mat(skin_col.lerp(Color("#F4F1EA"), 0.8), "eye")
	var iris := _mat(eye_col if eye_col != Color(0, 0, 0) else Color("#4A7EC8"), "eye", 0.08)
	var dark := _mat(Color("#14141A"), "eye")
	var shine := _mat(Color.WHITE, "eye", 1.2)
	var lash := _mat(Color("#1E1614"), "eye")
	var es := 1.1 if female else 1.0
	for sx in [-1.0, 1.0]:
		var x := float(sx) * eye_x
		_ell(head, Vector3(0.022, 0.020, 0.010) * es, white, Vector3(x, eye_y, ez))
		_ell(head, Vector3(0.0145, 0.0165, 0.008) * es, iris, Vector3(x, eye_y - 0.001, ez - 0.004))
		_ell(head, Vector3(0.0075, 0.009, 0.006), dark, Vector3(x, eye_y - 0.001, ez - 0.008))
		_ell(head, Vector3(0.004, 0.004, 0.004), shine, Vector3(x + float(sx) * -0.005, eye_y + 0.006, ez - 0.011))
		# upper lid / lash line (thicker on the outer side for a feminine look)
		_box(head, Vector3(0.044 if female else 0.04, 0.006, 0.006), lash, Vector3(x, eye_y + 0.019, ez - 0.003), Vector3(0, 0, float(sx) * (0.16 if female else 0.04)))
		_box(head, Vector3(0.04, 0.0045, 0.006), _mat(hair_col.darkened(0.25), "hair"), Vector3(x, eye_y + 0.044, ez + 0.002), Vector3(0, 0, float(sx) * 0.14))
	# nose: soft tip and a quiet bridge
	var nose_z := -hr.z * 0.97
	_ell(head, Vector3(0.011, 0.013, 0.012), _mat(skin_col.darkened(0.04), "skin"), Vector3(0, 0.074, nose_z))
	# lips: small, slightly curved
	var lip_col := Color("#C0605E") if female else Color("#A0605A")
	_ell(head, Vector3(0.022 if female else 0.02, 0.006, 0.008), _mat(lip_col, "skin"), Vector3(0, 0.038, -hr.z * 0.93))
	_ell(head, Vector3(0.016 if female else 0.014, 0.005, 0.007), _mat(lip_col.darkened(0.1), "skin"), Vector3(0, 0.030, -hr.z * 0.93))
	if female:
		for sx in [-1.0, 1.0]:
			_ell(head, Vector3(0.022, 0.011, 0.006), _mat(skin_col.lerp(Color("#E88A8A"), 0.3), "skin"), Vector3(float(sx) * 0.062, 0.066, -hr.z * 0.9))

static func _build_ears(head: Node3D, ears: String, skin: Material, skin_col: Color, hr: Vector3) -> void:
	for sx in [-1.0, 1.0]:
		var x := float(sx) * (hr.x - 0.004)
		match ears:
			"elf":
				var e := _cyl(head, 0.0, 0.026, 0.15, skin, Vector3(x + float(sx) * 0.045, 0.16, 0.01), Vector3(0, 0, float(sx) * -1.2), 8)
				e.rotation.y = float(sx) * 0.1
			"bunny":
				var pivot := _node(head, "bunny_ear_%d" % int(sx), Vector3(float(sx) * 0.055, 0.2, 0.03))
				pivot.rotation = Vector3(-0.1, 0.0, float(sx) * -0.22)
				var outer := _mat(skin_col.lightened(0.15), "skin")
				_ell(pivot, Vector3(0.036, 0.17, 0.014), outer, Vector3(0, 0.17, 0))
				_ell(pivot, Vector3(0.022, 0.13, 0.008), _mat(Color("#F5A3B8"), "skin"), Vector3(0, 0.17, -0.008))
				_ell(head, Vector3(0.012, 0.026, 0.02), skin, Vector3(x, 0.115, 0.0))
			_:
				_ell(head, Vector3(0.014, 0.03, 0.022), skin, Vector3(x, 0.115, 0.0))

static func _build_hair(head: Node3D, body: Node3D, style: String, hair: Material, hr: Vector3, female: bool, covered: bool) -> Dictionary:
	var out := {}
	if covered and style == "short":
		pass
	# cap
	_ell(head, Vector3(hr.x * 1.05, hr.y * 0.98, hr.z * 1.03), hair, Vector3(0, 0.152, 0.028), Vector3(-0.18, 0, 0))
	# side-swept fringe: a few overlapping locks over the forehead
	for i in 5:
		var t := float(i) / 4.0 - 0.5
		_ell(head, Vector3(0.042, 0.03, 0.02), hair, Vector3(t * 0.18 + 0.02, 0.232 - absf(t) * 0.05, -hr.z * 0.8), Vector3(-0.5, 0, -t * 0.9))
	match style:
		"short":
			_ell(head, Vector3(0.05, 0.035, 0.07), hair, Vector3(0, 0.27, -0.04))
			for sx in [-1.0, 1.0]:
				_ell(head, Vector3(0.018, 0.05, 0.04), hair, Vector3(float(sx) * (hr.x + 0.002), 0.14, 0.02))
		"long":
			var back := _node(head, "hair", Vector3(0, 0.15, 0.06))
			_lathe(back, [[-0.7, 0.07, 0.036, 0.0], [-0.45, 0.115, 0.05, 0.0], [-0.2, 0.135, 0.062, 0.0], [0.0, 0.125, 0.085, 0.0], [0.08, 0.1, 0.1, 0.0]], hair, Vector3.ZERO, 18)
			for sx in [-1.0, 1.0]:
				_lathe(head, [[-0.32, 0.016, 0.016, 0.0], [-0.12, 0.028, 0.026, 0.0], [0.08, 0.034, 0.03, 0.0]], hair, Vector3(float(sx) * (hr.x + 0.012), 0.16, -0.035), 10)
			out["hair"] = back
		"bun":
			# High bun + bangs closer to the reference character
			var bun := _node(head, "hair", Vector3(0, 0.30, 0.05))
			_ell(bun, Vector3(0.075, 0.078, 0.075), hair, Vector3.ZERO)
			_ell(bun, Vector3(0.082, 0.030, 0.082), hair, Vector3(0, -0.035, 0.0))
			_ell(bun, Vector3(0.055, 0.045, 0.055), hair, Vector3(0, 0.04, 0.0))
			# volume around head
			_lathe(head, [[-0.08, 0.08, 0.05, 0.0], [0.02, 0.12, 0.07, 0.0], [0.12, 0.11, 0.09, 0.0]], hair, Vector3(0, 0.13, 0.05), 16)
			# better bangs
			for i in 6:
				var t := float(i) / 5.0 - 0.5
				_ell(head, Vector3(0.032, 0.045, 0.020), hair, Vector3(t * 0.16, 0.230 - absf(t) * 0.025, -hr.z + 0.008), Vector3(0, 0, -t * 0.6))
			out["hair"] = bun
		"ponytail":
			var tail_node := _node(head, "hair", Vector3(0, 0.2, hr.z * 0.86))
			tail_node.rotation = Vector3(-0.32, 0, 0)
			_lathe(tail_node, [[-0.44, 0.008, 0.008, 0.0], [-0.36, 0.03, 0.026, 0.0], [-0.2, 0.052, 0.04, 0.0], [-0.06, 0.046, 0.04, 0.0], [0.0, 0.03, 0.03, 0.0]], hair, Vector3.ZERO, 14)
			_cyl(tail_node, 0.034, 0.034, 0.022, _mat(Color("#D9B65B"), "gold"), Vector3(0, -0.012, 0), Vector3.ZERO, 10)
			# temples sweep back into the tie
			for sx in [-1.0, 1.0]:
				_ell(head, Vector3(0.02, 0.07, 0.05), hair, Vector3(float(sx) * (hr.x * 0.93), 0.16, 0.0))
			out["hair"] = tail_node
		"bob":
			var bob := _node(head, "hair", Vector3(0, 0.15, 0.0))
			_lathe(bob, [[-0.16, 0.098, 0.1, 0.01], [-0.06, 0.125, 0.125, 0.012], [0.05, 0.128, 0.13, 0.01], [0.1, 0.11, 0.115, 0.01]], hair, Vector3.ZERO, 18)
			out["hair"] = bob
	return out

static func _make_crown(head: Node3D, hr: Vector3, gold: Material, tiara: bool) -> void:
	var h := 0.05 if tiara else 0.075
	var r := hr.x * (0.92 if tiara else 1.0)
	var y := 0.255 if tiara else 0.265
	var gem := _mat(Color("#E83A5A"), "eye", 1.2)
	_lathe(head, [[0.0, r, r * 1.02, 0.0], [h * 0.6, r * 1.02, r * 1.04, 0.0]], gold, Vector3(0, y, 0.01), 26, false, false)
	var count := 3 if tiara else 5
	for i in count:
		var a: float
		if tiara:
			a = -PI * 0.5 + (float(i) - 1.0) * 0.45
		else:
			a = float(i) / float(count) * TAU - PI * 0.5
		var spike := _cyl(head, 0.0, 0.016, h, gold, Vector3(cos(a) * r, y + h * 0.9, sin(a) * r * 1.02 + 0.01), Vector3.ZERO, 6)
		spike.name = "CrownSpike"
		_ell(head, Vector3(0.011, 0.011, 0.011), gem, Vector3(cos(a) * r, y + h * 1.4, sin(a) * r * 1.02 + 0.01))

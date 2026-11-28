# STATUS: DONE
# PHASE: 6
# DEPENDS: client/animation_driver.gd (part names)
# SPEC: Species-specific procedural creature models. Every species gets its own silhouette (sheep, wolf, horse,
#   deer, cow, boar, pig, bear, fox, rabbit, goat, moose, lynx), birds, golems, imp/skeleton, scorpion, turtles,
#   slime and both dragons. All models follow the rig contract used by AnimationDriver:
#   origin at the feet, front = -Z, node meta "parts" = {root, body, head, tail, leg_l, leg_r, leg_bl, leg_br,
#   wing_l, wing_r, arm_l, arm_r} (missing parts are skipped).
# API:
#   static func make(id: String) -> Node3D      # null when the id has no dedicated model
#   static func has_model(id: String) -> bool
# NOTES: Original designs. Meshes are shared unit primitives; every MeshInstance gets a visibility range so far-away
#   animals cost nothing on phones. Final rigged art can replace this module without touching callers.
class_name CreatureModels
extends RefCounted

const VIS_END := 90.0
static var _sphere_mesh: SphereMesh = null
static var _mats: Dictionary = {}

# ---------------------------------------------------------------------------
# Primitives
# ---------------------------------------------------------------------------

static func _m(c: Color, glow: float = 0.0) -> StandardMaterial3D:
	var key := "%s|%.2f" % [c.to_html(), glow]
	if _mats.has(key): return _mats[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.86
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = glow
	_mats[key] = m
	return m

static func _unit() -> SphereMesh:
	if _sphere_mesh == null:
		_sphere_mesh = SphereMesh.new()
		_sphere_mesh.radius = 0.5
		_sphere_mesh.height = 1.0
		_sphere_mesh.radial_segments = 16
		_sphere_mesh.rings = 8
	return _sphere_mesh

static func _pivot(parent: Node3D, pivot_name: String, pos: Vector3) -> Node3D:
	var p := Node3D.new()
	p.name = pivot_name
	p.position = pos
	parent.add_child(p)
	return p

## Ellipsoid with the given radii.
static func ell(parent: Node3D, radii: Vector3, col: Color, pos: Vector3, rot: Vector3 = Vector3.ZERO, glow: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _unit()
	mi.scale = radii * 2.0
	mi.material_override = _m(col, glow)
	mi.position = pos
	mi.rotation = rot
	mi.visibility_range_end = VIS_END
	parent.add_child(mi)
	return mi

## Cone / tapered cylinder; apex (r_top) up, centred on `pos`.
static func cone(parent: Node3D, r_bot: float, h: float, col: Color, pos: Vector3, rot: Vector3 = Vector3.ZERO, r_top: float = 0.0, segs: int = 8, glow: float = 0.0) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = segs
	cm.rings = 1
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.material_override = _m(col, glow)
	mi.position = pos
	mi.rotation = rot
	mi.visibility_range_end = VIS_END
	parent.add_child(mi)
	return mi

static func _box(parent: Node3D, size: Vector3, col: Color, pos: Vector3, rot: Vector3 = Vector3.ZERO, glow: float = 0.0) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = _m(col, glow)
	mi.position = pos
	mi.rotation = rot
	mi.visibility_range_end = VIS_END
	parent.add_child(mi)
	return mi

static func _eye(parent: Node3D, r: float, pos: Vector3, col: Color = Color("#15110F"), glow: float = 0.0) -> void:
	ell(parent, Vector3(r, r * 1.1, r * 0.8), col, pos, Vector3.ZERO, glow)
	ell(parent, Vector3(r * 0.35, r * 0.35, r * 0.3), Color("#FFFFFF"), pos + Vector3(-signf(pos.x) * r * 0.2, r * 0.45, -r * 0.55), Vector3.ZERO, 0.6)

static func has_model(id: String) -> bool:
	return _KIND.has(id)

# id -> builder kind; specs below
const _KIND := {
	"woolpuff": "quad", "sheep": "quad", "tusk_boar": "quad", "gl_forest_boar": "quad", "boar": "quad", "pig": "quad",
	"shadow_wolf": "quad", "grey_wolf": "quad", "wolf": "quad", "gl_fox": "quad", "rabbit": "quad", "cow": "quad", "bull": "quad",
	"brown_horse": "quad", "white_horse": "quad", "horse": "quad", "sky_stag": "quad", "gl_deer": "quad", "gl_moose": "quad",
	"gl_goat": "quad", "crag_ram": "quad", "brown_bear": "quad", "frost_lynx": "quad",
	"chicken": "bird", "gl_owl": "bird", "gl_swan": "bird", "cinder_hawk": "bird",
	"night_slime": "slime", "rock_golem": "golem", "summit_titan": "golem", "gl_crystal_golem": "golem", "ancient_golem": "golem",
	"imp": "imp", "skeleton": "skeleton", "hearth_valkyrie": "valkyrie", "gl_scorpion": "scorpion", "giant_scorpion": "scorpion", "lava_hound": "quad", "chimera": "chimera", "juvenile_chimera": "chimera", "gl_turtle": "turtle", "mossback_turtle": "turtle",
	"ember_drake": "dragon", "glacial_wyrm": "dragon",
	"river_otter": "quad", "tide_turtle": "turtle", "silver_dolphin": "aquatic", "ink_octopus": "aquatic", "tempest_serpent": "aquatic", "kraken": "aquatic",
	"pirate_skiff": "ship", "pirate_cutter": "ship", "ice_revenant": "skeleton", "crystal_sentry": "golem", "frost_warden": "golem", "crystal_colossus": "golem", "star_keeper": "skeleton", "origin_sentinel": "golem",
}

static func make(id: String) -> Node3D:
	var kind: String = str(_KIND.get(id, ""))
	var n: Node3D = null
	match kind:
		"quad": n = _quadruped(_quad_spec(id), id)
		"bird": n = _bird(id)
		"slime": n = _slime()
		"golem": n = _golem(id)
		"imp": n = _imp()
		"skeleton": n = _skeleton()
		"chimera": n = _chimera(id)
		"valkyrie": n = _valkyrie()
		"scorpion": n = _scorpion()
		"turtle": n = _turtle(id)
		"dragon": n = _dragon(id)
		"aquatic": n = AquaticModels.make(id)
		"ship": n = _pirate_ship(id)
	return n

# ---------------------------------------------------------------------------
# Quadruped species table
# ---------------------------------------------------------------------------

static func _quad_spec(id: String) -> Dictionary:
	# bl/bh/bw = body half length/height/width; legl = leg length; legt = leg thickness
	# neck_ang: radians above horizontal; nl neck length; hw/hh/hl head half sizes; sl snout length
	var sp := {"coat": Color("#8A6A4A"), "bl": 0.55, "bh": 0.32, "bw": 0.28, "legl": 0.5, "legt": 0.075, "neck_ang": 0.6, "nl": 0.3,
		"hw": 0.15, "hh": 0.15, "hl": 0.32, "sl": 0.14, "ear": "point", "tail": "short", "hoof": true, "scale": 1.0, "head_pitch": -0.2}
	match id:
		"woolpuff", "sheep":
			sp.merge({"coat": Color("#F3EFE2"), "head": Color("#6B5A4C"), "legc": Color("#4A3C34"), "bl": 0.42, "bh": 0.3, "bw": 0.27, "legl": 0.36, "legt": 0.05,
				"neck_ang": 0.7, "nl": 0.2, "hw": 0.1, "hh": 0.115, "hl": 0.25, "sl": 0.1, "ear": "side", "tail": "short", "wool": Color("#FBF8EE"), "scale": 1.0}, true)
		"pig":
			sp.merge({"coat": Color("#EDA59C"), "belly": Color("#F4BDB4"), "legc": Color("#D98A82"), "bl": 0.46, "bh": 0.3, "bw": 0.28, "legl": 0.24, "legt": 0.06,
				"neck_ang": 0.25, "nl": 0.14, "hw": 0.14, "hh": 0.14, "hl": 0.26, "sl": 0.12, "ear": "floppy", "tail": "curl", "snout_disc": Color("#E58C86"), "hoof_col": Color("#6B4A44")}, true)
		"tusk_boar", "gl_forest_boar", "boar":
			sp.merge({"coat": Color("#6A4A33"), "dark": Color("#3E2A1D"), "legc": Color("#3E2A1D"), "bl": 0.62, "bh": 0.36, "bw": 0.3, "legl": 0.36, "legt": 0.07,
				"neck_ang": 0.2, "nl": 0.18, "hw": 0.19, "hh": 0.2, "hl": 0.34, "sl": 0.2, "ear": "point_small", "tail": "short", "tusks": true, "bristles": Color("#2E1F16"), "hump": 0.5}, true)
			if id == "gl_forest_boar": sp["coat"] = Color("#7A5638")
		"chimera", "juvenile_chimera":
			var big := id == "chimera"
			sp.merge({"coat": Color("#7E3718"), "belly": Color("#B8743A"), "tusks": true, "legc": Color("#5A2A14"), "mane": Color("#5E1610"), "bl": 0.72, "bh": 0.46, "bw": 0.34, "legl": 0.42, "legt": 0.11,
				"neck_ang": 0.28, "nl": 0.16, "hw": 0.24, "hh": 0.24, "hl": 0.36, "sl": 0.14, "ear": "point", "tail": "bushy", "tail_col": Color("#3E8F3A"), "horns": "curved", "hoof": false,
				"scale": 2.4 if big else 1.4}, true)
		"shadow_wolf", "grey_wolf", "wolf", "lava_hound":
			var c := Color("#8C929C")
			if id == "shadow_wolf": c = Color("#34373F")
			if id == "lava_hound": c = Color("#7A2E1C")
			sp.merge({"coat": c, "belly": c.lightened(0.28), "legc": c.darkened(0.15), "bl": 0.62, "bh": 0.28, "bw": 0.2, "legl": 0.5, "legt": 0.055,
				"neck_ang": 0.45, "nl": 0.26, "thigh": 0.85, "hw": 0.12, "hh": 0.125, "hl": 0.3, "sl": 0.2, "ear": "point_tall", "tail": "bushy", "hoof": false, "tail_col": c.darkened(0.2),
				"ruff": c.lightened(0.1), "eye_glow": Color("#FF3030") if id == "shadow_wolf" else Color(0, 0, 0, 0)}, true)
		"river_otter":
			sp.merge({"coat": Color("#7A5A3C"), "belly": Color("#D8C2A0"), "legc": Color("#5A4028"), "bl": 0.95, "bh": 0.3, "bw": 0.22, "legl": 0.28, "legt": 0.07,
				"neck_ang": 0.45, "nl": 0.2, "hw": 0.18, "hh": 0.16, "hl": 0.32, "sl": 0.16, "ear": "side", "tail": "short", "hoof": false, "tail_col": Color("#6A4C32"), "muzzle": Color("#D8C2A0")}, true)
		"gl_fox":
			sp.merge({"coat": Color("#D2762E"), "belly": Color("#F4E6D0"), "legc": Color("#3B2A22"), "bl": 0.4, "bh": 0.2, "bw": 0.14, "legl": 0.3, "legt": 0.04,
				"neck_ang": 0.5, "nl": 0.16, "hw": 0.09, "hh": 0.09, "hl": 0.2, "sl": 0.15, "ear": "point_tall", "tail": "bushy_big", "hoof": false, "tail_col": Color("#D2762E"),
				"tail_tip": Color("#F6EFE2"), "ear_dark": Color("#2E211B"), "muzzle": Color("#F4E6D0")}, true)
		"rabbit":
			sp.merge({"coat": Color("#B7A38A"), "belly": Color("#E3D8C6"), "legc": Color("#A08C74"), "bl": 0.22, "bh": 0.17, "bw": 0.14, "legl": 0.14, "legt": 0.045,
				"neck_ang": 0.9, "nl": 0.08, "hw": 0.08, "hh": 0.08, "hl": 0.15, "sl": 0.06, "ear": "long", "tail": "puff", "hoof": false}, true)
		"cow", "bull":
			var cc := Color("#F2F0EA") if id == "cow" else Color("#4D3A30")
			sp.merge({"coat": cc, "belly": cc.lightened(0.05), "legc": cc.darkened(0.1), "dark": Color("#2B2523"), "bl": 0.85, "bh": 0.5, "bw": 0.42, "legl": 0.55, "legt": 0.1,
				"neck_ang": 0.25, "nl": 0.3, "hw": 0.2, "hh": 0.21, "hl": 0.4, "sl": 0.18, "ear": "side", "tail": "whip", "horns": "curved", "spots": Color("#2B2523") if id == "cow" else Color(0, 0, 0, 0),
				"udder": id == "cow", "hump": 0.6 if id == "bull" else 0.0, "head": cc if id == "cow" else Color("#3A2B24"), "muzzle": Color("#E9B7AD") if id == "cow" else Color("#2E2420"),
				"hoof_col": Color("#2B2523")}, true)
		"brown_horse", "white_horse", "horse":
			var hc := Color("#7B4A2A")
			var mane := Color("#241812")
			if id == "white_horse":
				hc = Color("#EDE8DC"); mane = Color("#CFC7B6")
			elif id == "horse":
				hc = Color("#9A6034"); mane = Color("#3A2616")
			sp.merge({"coat": hc, "belly": hc.lightened(0.08), "legc": hc.darkened(0.1), "mane": mane, "bl": 0.95, "bh": 0.42, "bw": 0.3, "legl": 0.95, "legt": 0.085,
				"neck_ang": 1.0, "nl": 0.62, "nw": 0.17, "thigh": 0.78, "hw": 0.13, "hh": 0.15, "hl": 0.44, "sl": 0.22, "ear": "point_small", "tail": "horse", "head_pitch": -0.95, "tail_col": mane, "hoof_col": Color("#2A211C"),
				"muzzle": hc.darkened(0.08)}, true)
			if id == "brown_horse": sp["blaze"] = Color("#F2EEE6")
		"gl_deer", "sky_stag":
			var dc := Color("#B07C4B") if id == "gl_deer" else Color("#BC9060")
			sp.merge({"coat": dc, "belly": Color("#F0E3CC"), "legc": dc.darkened(0.2), "bl": 0.62, "bh": 0.3, "bw": 0.2, "legl": 0.8, "legt": 0.05,
				"neck_ang": 0.95, "nl": 0.5, "nw": 0.1, "thigh": 0.7, "hw": 0.09, "hh": 0.1, "hl": 0.3, "sl": 0.17, "ear": "side_big", "tail": "tuft", "head_pitch": -0.7,
				"antlers": Color("#E6DAC0") if id == "gl_deer" else Color("#E9F3FF"), "antler_glow": 0.0 if id == "gl_deer" else 0.7, "muzzle": Color("#2D221C"), "hoof_col": Color("#2A211C")}, true)
			if id == "sky_stag": sp["bl"] = 0.72; sp["legl"] = 0.95; sp["bh"] = 0.34; sp["nl"] = 0.58
		"gl_moose":
			sp.merge({"coat": Color("#5C4333"), "belly": Color("#7A5B45"), "legc": Color("#8E7560"), "bl": 0.9, "bh": 0.5, "bw": 0.34, "legl": 1.05, "legt": 0.085,
				"neck_ang": 0.45, "nl": 0.42, "nw": 0.2, "thigh": 0.8, "hw": 0.17, "hh": 0.2, "hl": 0.5, "sl": 0.3, "ear": "side_big", "tail": "short", "head_pitch": -0.55, "antlers_palm": Color("#C9B38A"),
				"hump": 0.8, "dewlap": true, "muzzle": Color("#3A2B22"), "hoof_col": Color("#241C18")}, true)
		"gl_goat":
			sp.merge({"coat": Color("#E2D9C4"), "belly": Color("#F3EEDF"), "legc": Color("#7A6C5A"), "bl": 0.4, "bh": 0.22, "bw": 0.16, "legl": 0.4, "legt": 0.045,
				"neck_ang": 0.8, "nl": 0.22, "hw": 0.09, "hh": 0.11, "hl": 0.22, "sl": 0.12, "ear": "side", "tail": "short_up", "horns": "goat", "beard": Color("#CFC4AC"), "muzzle": Color("#B8AC98")}, true)
		"crag_ram":
			sp.merge({"coat": Color("#B9AE9A"), "belly": Color("#D8CFBD"), "legc": Color("#5E5448"), "bl": 0.62, "bh": 0.34, "bw": 0.26, "legl": 0.5, "legt": 0.06,
				"neck_ang": 0.5, "nl": 0.2, "nw": 0.16, "hw": 0.14, "hh": 0.15, "hl": 0.3, "sl": 0.15, "ear": "side", "tail": "short_up", "horns": "curved",
				"muzzle": Color("#8C8070"), "hoof_col": Color("#2E2822")}, true)
		"brown_bear":
			sp.merge({"coat": Color("#5E3C24"), "belly": Color("#6E4A2F"), "legc": Color("#4B2F1C"), "bl": 0.85, "bh": 0.5, "bw": 0.44, "legl": 0.62, "legt": 0.15,
				"neck_ang": 0.1, "nl": 0.2, "nw": 0.3, "hw": 0.22, "hh": 0.22, "hl": 0.4, "sl": 0.2, "ear": "round", "tail": "stub", "hoof": false, "hump": 0.9, "head_pitch": -0.3,
				"muzzle": Color("#A27A55"), "claws": true}, true)
		"frost_lynx":
			sp.merge({"coat": Color("#C4DDEA"), "belly": Color("#EAF5FA"), "legc": Color("#8FB1C6"), "dark": Color("#4D6E86"), "bl": 0.6, "bh": 0.27, "bw": 0.2, "legl": 0.52, "legt": 0.06,
				"neck_ang": 0.4, "nl": 0.18, "hw": 0.16, "hh": 0.14, "hl": 0.26, "sl": 0.08, "ear": "tufted", "tail": "stub_dark", "hoof": false, "cheek_ruff": Color("#EAF5FA"), "eye_glow": Color("#7FF4FF"),
				"spots": Color("#6C93AB"), "ear_dark": Color("#41627A"), "muzzle": Color("#EAF5FA")}, true)
	return sp

# ---------------------------------------------------------------------------
# Generic quadruped builder
# ---------------------------------------------------------------------------

static func _quadruped(sp: Dictionary, id: String) -> Node3D:
	var coat: Color = sp["coat"]
	var belly: Color = sp.get("belly", coat.lightened(0.15)) as Color
	var dark: Color = sp.get("dark", coat.darkened(0.4)) as Color
	var headc: Color = sp.get("head", coat) as Color
	var legc: Color = sp.get("legc", coat.darkened(0.12)) as Color
	var muzzle: Color = sp.get("muzzle", headc.lightened(0.1)) as Color
	var bl: float = sp["bl"]; var bh: float = sp["bh"]; var bw: float = sp["bw"]
	var legl: float = sp["legl"]; var legt: float = sp["legt"]
	var hump := float(sp.get("hump", 0.0))
	var root := Node3D.new()
	var rig := _pivot(root, "rig", Vector3.ZERO)
	rig.scale = Vector3.ONE * float(sp.get("scale", 1.0))
	var hip_y := legl + bh * 0.1
	var body := _pivot(rig, "body", Vector3(0, hip_y + bh * 0.75, 0))
	# torso: chest, belly, rump blend into one organic mass
	ell(body, Vector3(bw, bh, bl * 0.6), coat, Vector3.ZERO)
	ell(body, Vector3(bw * 1.05, bh * 1.08, bl * 0.46), coat, Vector3(0, bh * 0.04, -bl * 0.42))
	ell(body, Vector3(bw * 1.0, bh * 1.0, bl * 0.46), coat, Vector3(0, 0, bl * 0.44))
	ell(body, Vector3(bw * 0.88, bh * 0.55, bl * 0.72), belly, Vector3(0, -bh * 0.5, 0))
	if hump > 0.0:
		ell(body, Vector3(bw * 0.85, bh * 0.45 * hump, bl * 0.3), coat.darkened(0.03), Vector3(0, bh * 0.82, -bl * 0.34))
	if sp.has("bristles"):
		for i in 6:
			var t := float(i) / 5.0
			cone(body, 0.03, 0.14, sp["bristles"] as Color, Vector3(0, bh * 1.0 + 0.04, -bl * 0.55 + t * bl * 1.0), Vector3(-0.2 + t * 0.4, 0, 0), 0.0, 5)
	if sp.has("wool"):
		var wool: Color = sp["wool"]
		for i in 22:
			var a := float(i) * 2.399
			var yy := cos(a * 0.7) * 0.8
			var pos := Vector3(sin(a) * bw * 0.95, yy * bh * 0.9, (float(i) / 21.0 - 0.5) * bl * 1.5)
			ell(body, Vector3(bw * 0.42, bh * 0.4, bw * 0.42), wool, pos)
	if sp.has("spots"):
		var sc: Color = sp["spots"]
		if sc.a > 0.0:
			var spots := [[0.62, 0.45, -0.25, 0.16], [-0.7, 0.2, 0.15, 0.2], [0.7, 0.0, 0.35, 0.15], [-0.45, 0.6, -0.4, 0.12], [0.2, 0.8, 0.05, 0.17], [-0.2, 0.85, 0.5, 0.12]]
			for s in spots:
				var px: float = float(s[0]) * bw; var py: float = float(s[1]) * bh; var pz: float = float(s[2]) * bl
				var r: float = float(s[3]) * bl
				ell(body, Vector3(r * 0.5, r * 0.6, r * 0.8), sc, Vector3(px * 1.0, py * 1.0, pz), Vector3(0, 0, -px * 1.5))
	if bool(sp.get("udder", false)):
		ell(body, Vector3(bw * 0.4, bh * 0.28, bl * 0.18), Color("#EEA9A0"), Vector3(0, -bh * 0.95, bl * 0.4))
	# neck + head ---------------------------------------------------------------------
	var a := float(sp["neck_ang"]); var nl := float(sp["nl"]); var nw := float(sp.get("nw", bw * 0.55))
	var base := Vector3(0, bh * 0.35, -bl * 0.8)
	var d := Vector3(0, sin(a), -cos(a))
	ell(body, Vector3(nw, nl * 0.6, nw * 0.95), coat, base + d * nl * 0.5, Vector3(a - PI * 0.5, 0, 0))
	if bool(sp.get("dewlap", false)):
		ell(body, Vector3(nw * 0.3, nl * 0.35, nw * 0.3), dark, base + d * nl * 0.55 + Vector3(0, -nw * 1.1, 0))
	if sp.has("mane"):
		for i in 7:
			var t := float(i) / 6.0
			ell(body, Vector3(0.02, 0.07, 0.065), sp["mane"] as Color, base + d * nl * (t * 0.95) + Vector3(0, nw * 0.85, 0.02), Vector3(a - PI * 0.5 + 0.2, 0, 0))
	if sp.has("ruff"):
		ell(body, Vector3(nw * 1.2, nw * 1.0, nw * 1.1), sp["ruff"] as Color, base + d * nl * 0.2)
	var head := _pivot(body, "head", base + d * nl)
	var sk := _pivot(head, "skull", Vector3.ZERO)
	sk.rotation.x = float(sp["head_pitch"])
	var hw := float(sp["hw"]); var hh := float(sp["hh"]); var hl := float(sp["hl"]); var sl := float(sp["sl"])
	ell(sk, Vector3(hw, hh, hl * 0.55), headc, Vector3(0, 0, -hl * 0.3))
	ell(sk, Vector3(hw * 0.64, hh * 0.62, sl * 0.55), muzzle, Vector3(0, -hh * 0.28, -hl * 0.3 - sl * 0.55))
	ell(sk, Vector3(hw * 0.7, hh * 0.35, hw * 0.5), headc, Vector3(0, -hh * 0.7, -hl * 0.38))   # jaw
	if sp.has("snout_disc"):
		ell(sk, Vector3(hw * 0.62, hh * 0.58, 0.03), sp["snout_disc"] as Color, Vector3(0, -hh * 0.25, -hl * 0.3 - sl * 1.05))
		for sx in [-1.0, 1.0]: ell(sk, Vector3(0.012, 0.016, 0.012), Color("#5E3A36"), Vector3(float(sx) * hw * 0.22, -hh * 0.25, -hl * 0.3 - sl * 1.1))
	else:
		ell(sk, Vector3(hw * 0.3, hh * 0.24, hw * 0.28), Color("#17120F"), Vector3(0, -hh * 0.12, -hl * 0.3 - sl * 1.05))
	if sp.has("blaze"):
		ell(sk, Vector3(hw * 0.2, hh * 0.9, 0.02), sp["blaze"] as Color, Vector3(0, hh * 0.1, -hl * 0.3 - sl * 0.35), Vector3(-0.35, 0, 0))
	var eye_col: Color = Color("#15110F")
	var eg := 0.0
	if sp.has("eye_glow") and (sp["eye_glow"] as Color).a > 0.0:
		eye_col = sp["eye_glow"] as Color
		eg = 1.8
	for sx in [-1.0, 1.0]:
		_eye(sk, hw * 0.16, Vector3(float(sx) * hw * 0.86, hh * 0.28, -hl * 0.36), eye_col, eg)
		_ear(sk, str(sp["ear"]), float(sx), hw, hh, hl, headc, sp)
	if sp.has("cheek_ruff"):
		for sx in [-1.0, 1.0]: ell(sk, Vector3(hw * 0.5, hh * 0.55, hw * 0.5), sp["cheek_ruff"] as Color, Vector3(float(sx) * hw * 0.8, -hh * 0.45, -hl * 0.1), Vector3(0, 0.3 * float(sx), 0))
	if bool(sp.get("tusks", false)):
		for sx in [-1.0, 1.0]:
			cone(sk, 0.03, 0.18, Color("#F2ECD6"), Vector3(float(sx) * hw * 0.5, -hh * 0.2, -hl * 0.3 - sl * 0.9), Vector3(-0.5, 0, -float(sx) * 0.35))
	if sp.has("beard"):
		cone(sk, 0.04, 0.16, sp["beard"] as Color, Vector3(0, -hh * 1.0, -hl * 0.5), Vector3(0.1, 0, 0), 0.0, 6)
	if sp.has("horns"):
		_horns(sk, str(sp["horns"]), hw, hh, hl)
	if sp.has("antlers"):
		_antlers(sk, sp["antlers"] as Color, hw, hh, float(sp.get("antler_glow", 0.0)))
	if sp.has("antlers_palm"):
		for sx in [-1.0, 1.0]:
			var pc: Color = sp["antlers_palm"]
			ell(sk, Vector3(0.26, 0.03, 0.17), pc, Vector3(float(sx) * (hw + 0.2), hh * 0.8, -hl * 0.1), Vector3(0, 0.0, float(sx) * 0.25))
			for i in 4:
				cone(sk, 0.025, 0.2, pc, Vector3(float(sx) * (hw + 0.1 + float(i) * 0.1), hh * 0.8 + 0.1, -hl * 0.1 - 0.12), Vector3(-0.3, 0, -float(sx) * 0.3), 0.0, 5)
	# legs -----------------------------------------------------------------------------
	var hoof_col: Color = sp.get("hoof_col", dark) as Color
	var leg_defs := {"leg_l": Vector3(-bw * 0.72, hip_y, -bl * 0.5), "leg_r": Vector3(bw * 0.72, hip_y, -bl * 0.5),
		"leg_bl": Vector3(-bw * 0.72, hip_y, bl * 0.52), "leg_br": Vector3(bw * 0.72, hip_y, bl * 0.52)}
	var parts := {"root": rig, "body": body, "head": head}
	for ln in leg_defs:
		var leg := _pivot(rig, str(ln), leg_defs[ln] as Vector3)
		_leg(leg, hip_y, legt, coat, legc, hoof_col, bool(sp.get("hoof", true)), str(ln).begins_with("leg_b"), bool(sp.get("claws", false)), float(sp.get("thigh", 1.0)))
		parts[ln] = leg
	# tail -----------------------------------------------------------------------------
	var tail := _pivot(body, "tail", Vector3(0, bh * 0.45, bl * 0.9))
	_tail(tail, str(sp.get("tail", "short")), sp, coat, bh, bw)
	parts["tail"] = tail
	root.set_meta("parts", parts)
	return root

static func _ear(sk: Node3D, kind: String, sx: float, hw: float, hh: float, hl: float, headc: Color, sp: Dictionary) -> void:
	var inner := Color("#E9A8A0")
	var edark: Color = sp.get("ear_dark", headc.darkened(0.15)) as Color
	match kind:
		"point", "point_small", "point_tall":
			var h := hh * (1.2 if kind == "point_tall" else (0.7 if kind == "point_small" else 0.95))
			cone(sk, hw * 0.42, h, edark if kind == "point_tall" and sp.has("ear_dark") else headc, Vector3(sx * hw * 0.58, hh * 0.95 + h * 0.3, -hl * 0.08), Vector3(0, 0, -sx * 0.22), 0.0, 4)
			cone(sk, hw * 0.24, h * 0.8, inner, Vector3(sx * hw * 0.58, hh * 0.9 + h * 0.3, -hl * 0.1), Vector3(0, 0, -sx * 0.22), 0.0, 4)
		"tufted":
			cone(sk, hw * 0.4, hh * 1.1, headc, Vector3(sx * hw * 0.62, hh * 1.1, -hl * 0.05), Vector3(0, 0, -sx * 0.2), 0.0, 4)
			cone(sk, hw * 0.08, hh * 0.7, edark, Vector3(sx * hw * 0.72, hh * 1.9, -hl * 0.05), Vector3(0, 0, -sx * 0.2), 0.0, 4)
		"round":
			ell(sk, Vector3(hw * 0.32, hw * 0.34, hw * 0.16), headc, Vector3(sx * hw * 0.68, hh * 0.9, hl * 0.02))
			ell(sk, Vector3(hw * 0.2, hw * 0.2, hw * 0.08), headc.lightened(0.15), Vector3(sx * hw * 0.68, hh * 0.9, -hl * 0.02))
		"side", "side_big":
			var sz := 1.0 if kind == "side" else 1.5
			ell(sk, Vector3(hw * 0.7 * sz, hh * 0.16, hh * 0.3 * sz), headc.darkened(0.05), Vector3(sx * hw * (1.05 + 0.25 * sz), hh * 0.35, hl * 0.02), Vector3(0, 0, sx * 0.35))
		"floppy":
			ell(sk, Vector3(hw * 0.5, hh * 0.1, hh * 0.65), headc.darkened(0.04), Vector3(sx * hw * 0.8, hh * 0.65, -hl * 0.08), Vector3(0.3, 0, sx * 0.6))
		"long":
			ell(sk, Vector3(hw * 0.28, hh * 1.7, hw * 0.1), headc, Vector3(sx * hw * 0.5, hh * 1.9, hl * 0.05), Vector3(0, 0, -sx * 0.15))
			ell(sk, Vector3(hw * 0.16, hh * 1.4, hw * 0.06), inner, Vector3(sx * hw * 0.5, hh * 1.9, hl * 0.0), Vector3(0, 0, -sx * 0.15))

static func _horns(sk: Node3D, kind: String, hw: float, hh: float, hl: float) -> void:
	var bone := Color("#EAE2CC")
	for sx in [-1.0, 1.0]:
		match kind:
			"curved":
				cone(sk, hw * 0.2, hh * 1.0, bone, Vector3(sx * hw * 1.0, hh * 0.85, hl * 0.02), Vector3(0, 0, -sx * 1.1), hw * 0.1, 7)
				cone(sk, hw * 0.1, hh * 0.6, bone, Vector3(sx * hw * 1.55, hh * 1.2, hl * 0.02), Vector3(0, 0, -sx * 0.2), 0.0, 7)
			"goat":
				cone(sk, hw * 0.2, hh * 1.7, Color("#7A6A52"), Vector3(sx * hw * 0.55, hh * 1.3, hl * 0.12), Vector3(0.8, 0, -sx * 0.25), 0.0, 6)

static func _antlers(sk: Node3D, col: Color, hw: float, hh: float, glow: float) -> void:
	for sx in [-1.0, 1.0]:
		var bx: float = float(sx) * hw * 0.55
		cone(sk, hw * 0.14, hh * 2.4, col, Vector3(bx + sx * 0.04, hh * 1.7, -hl_off(hw) ), Vector3(0.2, 0, -sx * 0.3), hw * 0.08, 6, glow)
		for i in 3:
			var t := 0.4 + float(i) * 0.25
			cone(sk, hw * 0.09, hh * 1.0, col, Vector3(bx + sx * (0.04 + t * 0.12), hh * (1.0 + t * 1.8), -hl_off(hw) - 0.03 * float(i)), Vector3(-0.6, 0, -sx * 0.9), 0.0, 5, glow)

static func hl_off(hw: float) -> float:
	return hw * 0.2

static func _leg(leg: Node3D, H: float, legt: float, coat: Color, legc: Color, hoof_col: Color, hoof: bool, back: bool, claws: bool, thigh: float = 1.0) -> void:
	# thigh / shoulder mass (tinted like the coat) tapering into a slim cannon and a hoof or paw
	ell(leg, Vector3(legt * 1.25 * thigh, H * 0.3, legt * (1.45 if back else 1.25) * thigh), coat, Vector3(0, -H * 0.2, 0.0 if not back else 0.02))
	cone(leg, legt * 0.5, H * 0.62, legc, Vector3(0, -H * 0.62, 0.0), Vector3(0.18 if back else 0.0, 0, 0), legt * 0.78, 8)
	if hoof:
		cone(leg, legt * 0.62, H * 0.1, hoof_col, Vector3(0, -H + H * 0.05, -legt * 0.05), Vector3.ZERO, legt * 0.5, 8)
	else:
		ell(leg, Vector3(legt * 0.75, legt * 0.42, legt * 1.15), legc.darkened(0.05), Vector3(0, -H + legt * 0.4, -legt * 0.45))
		if claws:
			for t in [-1.0, 0.0, 1.0]:
				cone(leg, legt * 0.1, legt * 0.5, Color("#E8E0CE"), Vector3(float(t) * legt * 0.35, -H + legt * 0.4, -legt * 1.5), Vector3(-PI * 0.5, 0, 0), 0.0, 4)

static func _tail(tail: Node3D, kind: String, sp: Dictionary, coat: Color, bh: float, bw: float) -> void:
	var tc: Color = sp.get("tail_col", coat.darkened(0.05)) as Color
	match kind:
		"short":
			ell(tail, Vector3(0.05, 0.05, 0.09), tc, Vector3(0, 0, 0.06))
		"short_up":
			cone(tail, 0.05, 0.16, tc, Vector3(0, 0.07, 0.04), Vector3(-0.3, 0, 0), 0.02, 5)
		"stub", "stub_dark":
			ell(tail, Vector3(0.07, 0.07, 0.1), tc, Vector3(0, -0.01, 0.07))
			if kind == "stub_dark": ell(tail, Vector3(0.062, 0.062, 0.05), Color("#2D4357"), Vector3(0, -0.02, 0.15))
		"curl":
			ell(tail, Vector3(0.03, 0.03, 0.06), Color("#EDA59C"), Vector3(0, 0.03, 0.05), Vector3(0.6, 0, 0))
			ell(tail, Vector3(0.025, 0.04, 0.025), Color("#EDA59C"), Vector3(0, 0.1, 0.07))
		"whip":
			cone(tail, 0.03, 0.55, coat.darkened(0.1), Vector3(0, -0.26, 0.05), Vector3(0.12, 0, 0), 0.04, 6)
			ell(tail, Vector3(0.06, 0.1, 0.06), Color("#2B2523"), Vector3(0, -0.58, 0.08))
		"tuft":
			cone(tail, 0.06, 0.18, coat.darkened(0.05), Vector3(0, -0.04, 0.08), Vector3(0.9, 0, 0), 0.02, 6)
			ell(tail, Vector3(0.04, 0.03, 0.06), Color("#F6EEDC"), Vector3(0, -0.01, 0.15))
		"puff":
			ell(tail, Vector3(0.07, 0.07, 0.07), Color("#F4EEE4"), Vector3(0, 0.0, 0.05))
		"bushy", "bushy_big":
			var big := 1.5 if kind == "bushy_big" else 1.0
			ell(tail, Vector3(0.07 * big, 0.07 * big, 0.3 * big), tc, Vector3(0, -0.07, 0.28 * big), Vector3(-0.35, 0, 0))
			if sp.has("tail_tip"): ell(tail, Vector3(0.062 * big, 0.062 * big, 0.12 * big), sp["tail_tip"] as Color, Vector3(0, -0.2 * big, 0.5 * big), Vector3(-0.35, 0, 0))
		"horse":
			for i in 5:
				var t := float(i) / 4.0
				ell(tail, Vector3(0.06 - 0.01 * t, 0.12, 0.05), tc, Vector3(0, -0.08 - t * 0.38, 0.06 + t * 0.04), Vector3(0.1, 0, 0))

# ---------------------------------------------------------------------------
# Birds
# ---------------------------------------------------------------------------

static func _bird(id: String) -> Node3D:
	var coat := Color("#F4EFE6"); var head_c := Color("#F4EFE6"); var beak_c := Color("#E9A72D"); var leg_c := Color("#D9A23A")
	var sc := 1.0; var neck := 0.12; var tail_len := 0.2; var wing_len := 0.2; var long_legs := 0.12
	var raptor := false
	match id:
		"gl_owl": coat = Color("#92704F"); head_c = Color("#A98660"); beak_c = Color("#3A2F22"); leg_c = Color("#6B5A44"); sc = 1.0; neck = 0.02; tail_len = 0.18; wing_len = 0.3; long_legs = 0.1
		"gl_swan": coat = Color("#F6F6F0"); head_c = Color("#F6F6F0"); beak_c = Color("#E9892D"); leg_c = Color("#2E2A28"); sc = 1.0; neck = 0.5; tail_len = 0.15; wing_len = 0.32; long_legs = 0.22
		"cinder_hawk":
			coat = Color("#9C4529"); head_c = Color("#D77A3D"); beak_c = Color("#F5C35B"); leg_c = Color("#F5C35B"); sc = 1.6; neck = 0.1; tail_len = 0.4; wing_len = 0.5; long_legs = 0.12; raptor = true
		_: pass
	var root := Node3D.new()
	var rig := _pivot(root, "rig", Vector3.ZERO)
	rig.scale = Vector3.ONE * sc
	var by := 0.28 + long_legs
	var body := _pivot(rig, "body", Vector3(0, by, 0))
	var upright := id == "gl_owl"
	var br := Vector3(0.17, 0.16, 0.26) if not upright else Vector3(0.17, 0.26, 0.17)
	if id == "chicken": br = Vector3(0.14, 0.15, 0.2); by = 0.24 + long_legs
	ell(body, br, coat, Vector3.ZERO, Vector3(0.25, 0, 0) if not upright else Vector3.ZERO)
	ell(body, br * Vector3(0.9, 0.7, 0.7), coat.lightened(0.2), Vector3(0, -br.y * 0.35, -br.z * 0.25), Vector3(0.25, 0, 0) if not upright else Vector3.ZERO)   # breast
	var neck_dir := Vector3(0, 1, -0.2).normalized()
	var head_base := Vector3(0, br.y * 0.55, -br.z * 0.7) if not upright else Vector3(0, br.y * 0.85, 0)
	if neck > 0.2:
		for i in 11:
			var t := float(i) / 10.0
			var p := head_base + Vector3(0, t * neck * 1.4, -0.07 * sin(t * PI) - t * 0.06)
			ell(body, Vector3(0.058 - 0.014 * t, 0.075, 0.058 - 0.014 * t), coat, p)
		head_base += Vector3(0, neck * 1.4, -0.1)
	elif neck > 0.05:
		ell(body, Vector3(0.065, 0.09, 0.065), coat, head_base + Vector3(0, 0.05, -0.02))
		head_base += Vector3(0, 0.1, -0.04)
	var head := _pivot(body, "head", head_base)
	var hr := 0.09 if id != "gl_owl" else 0.15
	ell(head, Vector3(hr, hr * 0.95, hr), head_c, Vector3(0, 0.04, -0.02))
	match id:
		"chicken":
			cone(head, 0.035, 0.1, beak_c, Vector3(0, 0.02, -0.12), Vector3(-PI * 0.5, 0, 0), 0.0, 5)
			for i in 3: ell(head, Vector3(0.018, 0.04 - 0.005 * float(i), 0.03), Color("#DA3B2E"), Vector3(0, 0.12 + 0.01 * float(i), -0.06 + float(i) * 0.04))
			ell(head, Vector3(0.02, 0.04, 0.02), Color("#DA3B2E"), Vector3(0, -0.05, -0.1))
		"gl_owl":
			ell(head, Vector3(0.12, 0.11, 0.04), Color("#E4D7B8"), Vector3(0, 0.04, -0.12))
			cone(head, 0.025, 0.06, beak_c, Vector3(0, 0.0, -0.15), Vector3(-PI * 0.5 - 0.4, 0, 0), 0.0, 4)
			for sx in [-1.0, 1.0]:
				ell(head, Vector3(0.035, 0.035, 0.02), Color("#F2C44A"), Vector3(float(sx) * 0.055, 0.06, -0.15), Vector3.ZERO, 0.4)
				ell(head, Vector3(0.016, 0.016, 0.015), Color("#15110F"), Vector3(float(sx) * 0.055, 0.06, -0.165))
				cone(head, 0.03, 0.1, coat.darkened(0.15), Vector3(float(sx) * 0.1, 0.18, -0.02), Vector3(0, 0, -float(sx) * 0.3), 0.0, 4)
		"gl_swan":
			cone(head, 0.03, 0.14, beak_c, Vector3(0, 0.0, -0.12), Vector3(-PI * 0.5, 0, 0), 0.015, 6)
			ell(head, Vector3(0.025, 0.02, 0.015), Color("#2E2A28"), Vector3(0, 0.03, -0.1))
			for sx in [-1.0, 1.0]: _eye(head, 0.014, Vector3(float(sx) * 0.055, 0.06, -0.06))
		_:
			var bk := 0.14 if raptor else 0.09
			cone(head, 0.04 if raptor else 0.03, bk, beak_c, Vector3(0, 0.0, -0.1 - bk * 0.4), Vector3(-PI * 0.5 + (0.35 if raptor else 0.0), 0, 0), 0.0, 5)
			for sx in [-1.0, 1.0]: _eye(head, 0.018, Vector3(float(sx) * 0.065, 0.07, -0.06), Color("#15110F") if not raptor else Color("#FFB030"), 0.0)
			if raptor:
				for i in 3: cone(head, 0.03, 0.14, Color("#E8662E"), Vector3(0, 0.13, 0.0 + float(i) * 0.05), Vector3(-0.7 + float(i) * 0.1, 0, 0), 0.0, 4, 0.5)
	if id == "chicken":
		for sx in [-1.0, 1.0]: _eye(head, 0.014, Vector3(float(sx) * 0.07, 0.06, -0.06))
	var parts := {"root": rig, "body": body, "head": head}
	# wings: folded against the body (hawk spreads them half-open)
	for sx in [-1.0, 1.0]:
		var wing := _pivot(body, "wing_l" if sx < 0 else "wing_r", Vector3(float(sx) * br.x * 0.85, br.y * 0.3, -br.z * 0.1))
		var open := 0.28 if raptor else 0.12
		wing.rotation.z = float(sx) * open
		ell(wing, Vector3(0.04, 0.03 + wing_len * 0.08, wing_len), coat.darkened(0.08), Vector3(float(sx) * (0.04 + open * wing_len * 0.9), -0.01, wing_len * 0.45), Vector3(0, float(sx) * -0.15, 0))
		for i in (4 if raptor else 2):
			cone(wing, 0.025, wing_len * 0.9, Color("#E56A32") if raptor else coat.darkened(0.2), Vector3(float(sx) * (0.04 + open * wing_len * 0.9 + 0.03 * float(i)), -0.02, wing_len * (0.7 + 0.1 * float(i))), Vector3(PI * 0.5, 0, float(sx) * 0.1), 0.0, 4, 0.8 if raptor else 0.0)
		parts["wing_l" if sx < 0 else "wing_r"] = wing
	var tail := _pivot(body, "tail", Vector3(0, br.y * 0.1, br.z * 0.85))
	if id == "chicken":
		for i in 4: cone(tail, 0.03, 0.2, Color("#3E4A5C") if i % 2 == 0 else Color("#6A4A33"), Vector3((float(i) - 1.5) * 0.04, 0.12, 0.04), Vector3(-0.6, 0, (float(i) - 1.5) * 0.25), 0.0, 4)
	else:
		for i in 3: cone(tail, 0.05, tail_len, coat.darkened(0.15), Vector3((float(i) - 1.0) * 0.05, 0.0, tail_len * 0.5), Vector3(PI * 0.5 - 0.15, 0, (float(i) - 1.0) * 0.15), 0.0, 4)
	parts["tail"] = tail
	for sx in [-1.0, 1.0]:
		var leg := _pivot(rig, "leg_l" if sx < 0 else "leg_r", Vector3(float(sx) * 0.07, by - br.y * 0.7, 0.0))
		var ll := by - br.y * 0.7
		cone(leg, 0.012, ll, leg_c, Vector3(0, -ll * 0.5, 0), Vector3.ZERO, 0.02, 5)
		for t in [-1.0, 0.0, 1.0]:
			cone(leg, 0.01, 0.07, leg_c, Vector3(float(t) * 0.025, -ll + 0.01, -0.04), Vector3(-PI * 0.5, 0, float(t) * -0.3), 0.0, 4)
		parts["leg_l" if sx < 0 else "leg_r"] = leg
	root.set_meta("parts", parts)
	return root

# ---------------------------------------------------------------------------
# Slime, golems, imp, skeleton, scorpion, turtle
# ---------------------------------------------------------------------------

static func _slime() -> Node3D:
	var root := Node3D.new()
	var rig := _pivot(root, "rig", Vector3.ZERO)
	var body := _pivot(rig, "body", Vector3(0, 0.3, 0))
	ell(body, Vector3(0.42, 0.34, 0.42), Color("#4DDB9A"), Vector3(0, 0, 0))
	ell(body, Vector3(0.3, 0.24, 0.3), Color("#8FF2C4"), Vector3(0, 0.03, 0), Vector3.ZERO, 0.5)
	ell(body, Vector3(0.5, 0.1, 0.5), Color("#38B87E"), Vector3(0, -0.28, 0))
	for sx in [-1.0, 1.0]:
		ell(body, Vector3(0.07, 0.09, 0.05), Color("#FFFFFF"), Vector3(float(sx) * 0.14, 0.08, -0.36))
		ell(body, Vector3(0.035, 0.05, 0.03), Color("#15221C"), Vector3(float(sx) * 0.14, 0.07, -0.4))
	ell(body, Vector3(0.06, 0.02, 0.02), Color("#15221C"), Vector3(0, -0.04, -0.4))
	var head := _pivot(body, "head", Vector3(0, 0.1, -0.3))
	root.set_meta("parts", {"root": rig, "body": body, "head": head})
	return root

static func _golem(id: String) -> Node3D:
	var stone := Color("#7E8188"); var dark := Color("#5D6068"); var glow := Color("#FFB347"); var moss := Color("#5E8A4E"); var sc := 1.7
	if id == "gl_crystal_golem": stone = Color("#6A91AD"); dark = Color("#46657C"); glow = Color("#9FEBFF"); moss = Color("#B9F1FF"); sc = 1.7
	if id == "frost_warden": stone = Color("#A9C7D6"); dark = Color("#6F94A8"); glow = Color("#BFF2FF"); moss = Color("#E6F7FF"); sc = 2.3
	if id == "crystal_sentry": stone = Color("#8B6FB8"); dark = Color("#5A4580"); glow = Color("#E3B8FF"); moss = Color("#C99BFF"); sc = 1.6
	if id == "crystal_colossus": stone = Color("#7A5CB0"); dark = Color("#4B3A78"); glow = Color("#F0C4FF"); moss = Color("#D9A8FF"); sc = 2.6
	if id == "origin_sentinel": stone = Color("#D8C48A"); dark = Color("#8A7A4A"); glow = Color("#FFF2B0"); moss = Color("#FFE27A"); sc = 2.8
	if id == "ancient_golem": stone = Color("#6F6A5E"); dark = Color("#4A463E"); glow = Color("#7CF2A6"); moss = Color("#4E7A3E"); sc = 2.1
	if id == "summit_titan": stone = Color("#8C8F98"); dark = Color("#4E5058"); glow = Color("#FFC24A"); moss = Color("#DDE8F0"); sc = 2.6
	var root := Node3D.new()
	var rig := _pivot(root, "rig", Vector3.ZERO)
	rig.scale = Vector3.ONE * sc
	var body := _pivot(rig, "body", Vector3(0, 0.85, 0))
	ell(body, Vector3(0.36, 0.38, 0.26), stone, Vector3(0, 0.1, 0))
	ell(body, Vector3(0.28, 0.2, 0.22), dark, Vector3(0, -0.22, 0))
	for sx in [-1.0, 1.0]:
		ell(body, Vector3(0.2, 0.15, 0.2), stone.lightened(0.05), Vector3(float(sx) * 0.38, 0.33, 0))
	ell(body, Vector3(0.14, 0.14, 0.05), glow, Vector3(0, 0.12, -0.24), Vector3.ZERO, 1.6)   # core
	if id == "gl_crystal_golem":
		for i in 5: cone(body, 0.06, 0.35, glow, Vector3(-0.2 + float(i) * 0.1, 0.5, 0.12 + (float(i % 2)) * 0.05), Vector3(0.2, 0, (float(i) - 2.0) * 0.18), 0.0, 5, 1.0)
	else:
		for i in 4: ell(body, Vector3(0.12, 0.05, 0.1), moss, Vector3(-0.2 + float(i) * 0.13, 0.46 - float(i % 2) * 0.05, 0.05))
	var head := _pivot(body, "head", Vector3(0, 0.52, -0.06))
	ell(head, Vector3(0.17, 0.15, 0.17), stone.lightened(0.04), Vector3(0, 0.04, 0))
	ell(head, Vector3(0.2, 0.05, 0.14), dark, Vector3(0, 0.15, -0.02))   # brow
	for sx in [-1.0, 1.0]: ell(head, Vector3(0.035, 0.025, 0.02), glow, Vector3(float(sx) * 0.07, 0.07, -0.16), Vector3.ZERO, 2.2)
	var parts := {"root": rig, "body": body, "head": head}
	for sx in [-1.0, 1.0]:
		var arm := _pivot(body, "arm_l" if sx < 0 else "arm_r", Vector3(float(sx) * 0.4, 0.33, 0))
		ell(arm, Vector3(0.12, 0.3, 0.12), stone, Vector3(float(sx) * 0.04, -0.25, 0))
		ell(arm, Vector3(0.17, 0.17, 0.17), dark, Vector3(float(sx) * 0.05, -0.6, 0))
		parts["arm_l" if sx < 0 else "arm_r"] = arm
		var leg := _pivot(rig, "leg_l" if sx < 0 else "leg_r", Vector3(float(sx) * 0.17, 0.62, 0))
		ell(leg, Vector3(0.14, 0.3, 0.14), stone, Vector3(0, -0.28, 0))
		ell(leg, Vector3(0.17, 0.08, 0.2), dark, Vector3(0, -0.58, -0.03))
		parts["leg_l" if sx < 0 else "leg_r"] = leg
	root.set_meta("parts", parts)
	return root

static func _imp() -> Node3D:
	var red := Color("#B8362F"); var dark := Color("#6A1E2C")
	var root := Node3D.new()
	var rig := _pivot(root, "rig", Vector3.ZERO)
	rig.scale = Vector3.ONE * 0.8
	var body := _pivot(rig, "body", Vector3(0, 0.62, 0))
	ell(body, Vector3(0.2, 0.26, 0.17), red, Vector3(0, 0, 0))
	ell(body, Vector3(0.14, 0.16, 0.1), Color("#E27A5C"), Vector3(0, -0.02, -0.1))
	var head := _pivot(body, "head", Vector3(0, 0.34, -0.02))
	ell(head, Vector3(0.17, 0.15, 0.15), red, Vector3(0, 0.0, 0))
	for sx in [-1.0, 1.0]:
		cone(head, 0.05, 0.22, Color("#2B1B1F"), Vector3(float(sx) * 0.1, 0.18, 0.0), Vector3(0, 0, -float(sx) * 0.35), 0.0, 5)
		ell(head, Vector3(0.14, 0.03, 0.06), red.darkened(0.1), Vector3(float(sx) * 0.22, 0.02, 0.02), Vector3(0, 0, float(sx) * 0.3))
		ell(head, Vector3(0.04, 0.035, 0.02), Color("#FFE24A"), Vector3(float(sx) * 0.07, 0.03, -0.14), Vector3.ZERO, 2.0)
	ell(head, Vector3(0.08, 0.025, 0.02), Color("#2B1B1F"), Vector3(0, -0.07, -0.14))
	var parts := {"root": rig, "body": body, "head": head}
	for sx in [-1.0, 1.0]:
		var wing := _pivot(body, "wing_l" if sx < 0 else "wing_r", Vector3(float(sx) * 0.14, 0.12, 0.12))
		ell(wing, Vector3(0.3, 0.02, 0.2), dark, Vector3(float(sx) * 0.2, 0.06, 0.04), Vector3(0, float(sx) * 0.3, float(sx) * 0.4))
		parts["wing_l" if sx < 0 else "wing_r"] = wing
		var arm := _pivot(body, "arm_l" if sx < 0 else "arm_r", Vector3(float(sx) * 0.22, 0.12, 0))
		cone(arm, 0.04, 0.4, red, Vector3(0, -0.18, 0), Vector3.ZERO, 0.06, 6)
		cone(arm, 0.03, 0.1, Color("#2B1B1F"), Vector3(0, -0.4, -0.02), Vector3.ZERO, 0.0, 4)
		parts["arm_l" if sx < 0 else "arm_r"] = arm
		var leg := _pivot(rig, "leg_l" if sx < 0 else "leg_r", Vector3(float(sx) * 0.1, 0.4, 0))
		cone(leg, 0.035, 0.4, red.darkened(0.1), Vector3(0, -0.2, 0), Vector3.ZERO, 0.06, 6)
		ell(leg, Vector3(0.05, 0.03, 0.08), Color("#2B1B1F"), Vector3(0, -0.4, -0.03))
		parts["leg_l" if sx < 0 else "leg_r"] = leg
	var tail := _pivot(body, "tail", Vector3(0, -0.18, 0.14))
	cone(tail, 0.03, 0.5, red, Vector3(0, -0.1, 0.18), Vector3(PI * 0.5 + 0.5, 0, 0), 0.015, 5)
	cone(tail, 0.07, 0.12, Color("#2B1B1F"), Vector3(0, 0.08, 0.4), Vector3(-PI * 0.5, 0, 0), 0.0, 4)
	parts["tail"] = tail
	root.set_meta("parts", parts)
	return root

static func _skeleton() -> Node3D:
	var bone := Color("#E7E1CF"); var shade := Color("#B7AF99")
	var root := Node3D.new()
	var rig := _pivot(root, "rig", Vector3.ZERO)
	rig.scale = Vector3.ONE * 1.05
	var body := _pivot(rig, "body", Vector3(0, 0.95, 0))
	ell(body, Vector3(0.1, 0.07, 0.07), bone, Vector3(0, -0.18, 0))   # pelvis
	cone(body, 0.025, 0.4, shade, Vector3(0, 0.05, 0.02), Vector3.ZERO, 0.025, 6)   # spine
	for i in 5:
		var t := float(i)
		for sx in [-1.0, 1.0]:
			ell(body, Vector3(0.13 - t * 0.008, 0.012, 0.075), bone, Vector3(float(sx) * 0.07, 0.2 - t * 0.065, -0.03), Vector3(0, float(sx) * 0.5, float(sx) * -0.15))
	var head := _pivot(body, "head", Vector3(0, 0.32, 0))
	ell(head, Vector3(0.11, 0.12, 0.115), bone, Vector3(0, 0.05, 0))
	ell(head, Vector3(0.07, 0.04, 0.07), shade, Vector3(0, -0.06, -0.03))
	for sx in [-1.0, 1.0]: ell(head, Vector3(0.03, 0.036, 0.02), Color("#1B1814"), Vector3(float(sx) * 0.045, 0.06, -0.1)); ell(head, Vector3(0.012, 0.012, 0.01), Color("#7CF2A6"), Vector3(float(sx) * 0.045, 0.06, -0.11), Vector3.ZERO, 2.0)
	var parts := {"root": rig, "body": body, "head": head}
	for sx in [-1.0, 1.0]:
		var arm := _pivot(body, "arm_l" if sx < 0 else "arm_r", Vector3(float(sx) * 0.17, 0.2, 0))
		cone(arm, 0.018, 0.5, bone, Vector3(0, -0.22, 0), Vector3.ZERO, 0.025, 6)
		ell(arm, Vector3(0.03, 0.04, 0.03), shade, Vector3(0, -0.5, 0))
		parts["arm_l" if sx < 0 else "arm_r"] = arm
		var leg := _pivot(rig, "leg_l" if sx < 0 else "leg_r", Vector3(float(sx) * 0.07, 0.8, 0))
		cone(leg, 0.02, 0.76, bone, Vector3(0, -0.38, 0), Vector3.ZERO, 0.028, 6)
		ell(leg, Vector3(0.04, 0.025, 0.08), shade, Vector3(0, -0.78, -0.03))
		parts["leg_l" if sx < 0 else "leg_r"] = leg
	# rusty blade in the right hand
	var rarm: Node3D = parts["arm_r"]
	_box(rarm, Vector3(0.025, 0.06, 0.7), Color("#8A8F96"), Vector3(0, -0.52, -0.3))
	root.set_meta("parts", parts)
	return root

static func _scorpion() -> Node3D:
	var shell := Color("#9D6239"); var dark := Color("#55352A")
	var root := Node3D.new()
	var rig := _pivot(root, "rig", Vector3.ZERO)
	rig.scale = Vector3.ONE * 0.9
	var body := _pivot(rig, "body", Vector3(0, 0.2, 0))
	ell(body, Vector3(0.22, 0.1, 0.3), shell, Vector3.ZERO)
	ell(body, Vector3(0.17, 0.08, 0.18), shell.lightened(0.08), Vector3(0, 0.02, -0.28))
	for sx in [-1.0, 1.0]: _eye(body, 0.022, Vector3(float(sx) * 0.07, 0.09, -0.4), Color("#FF4A2A"), 1.0)
	var head := _pivot(body, "head", Vector3(0, 0.0, -0.4))
	var parts := {"root": rig, "body": body, "head": head}
	for sx in [-1.0, 1.0]:
		cone(body, 0.04, 0.34, shell, Vector3(float(sx) * 0.24, 0.02, -0.4), Vector3(PI * 0.5 - 0.2, 0, float(sx) * 0.6), 0.06, 6)
		ell(body, Vector3(0.08, 0.04, 0.12), dark, Vector3(float(sx) * 0.4, 0.02, -0.6), Vector3(0, float(sx) * -0.4, 0))
	var tail := _pivot(body, "tail", Vector3(0, 0.05, 0.28))
	for i in 5:
		var t := float(i)
		ell(tail, Vector3(0.07 - t * 0.006, 0.07 - t * 0.006, 0.1), shell.darkened(0.04 * t), Vector3(0, 0.05 + sin(t * 0.55) * 0.28 * (t / 4.0) * 1.2 + t * 0.07, 0.12 + t * 0.07 - t * t * 0.012))
	cone(tail, 0.045, 0.18, Color("#2B1B16"), Vector3(0, 0.55, -0.02), Vector3(PI * 0.8, 0, 0), 0.0, 5)
	parts["tail"] = tail
	var names := ["leg_l", "leg_r", "leg_bl", "leg_br"]
	var zs := [-0.12, -0.12, 0.1, 0.1]
	for i in 4:
		var sx := -1.0 if i % 2 == 0 else 1.0
		var leg := _pivot(rig, names[i], Vector3(sx * 0.18, 0.2, float(zs[i])))
		cone(leg, 0.015, 0.3, dark, Vector3(sx * 0.1, -0.08, 0), Vector3(0, 0, sx * 1.0), 0.025, 5)
		cone(leg, 0.012, 0.2, dark, Vector3(sx * 0.27, -0.14, 0), Vector3(0, 0, sx * 0.3), 0.018, 5)
		parts[names[i]] = leg
	root.set_meta("parts", parts)
	return root

## Pirate raiders: dark hull, black sails with a red pennant, a bowsprit and a row of gunports.
static func _pirate_ship(id: String) -> Node3D:
	var cutter := id == "pirate_cutter"
	var hull := Color("#3B2A20"); var plank := Color("#5A4030"); var sail := Color("#26262C")
	var root := Node3D.new()
	var rig := _pivot(root, "rig", Vector3.ZERO)
	rig.scale = Vector3.ONE * (1.25 if cutter else 1.0)
	var body := _pivot(rig, "body", Vector3(0, 0.12, 0))
	ell(body, Vector3(0.22, 0.12, 0.52), hull, Vector3.ZERO)
	ell(body, Vector3(0.2, 0.04, 0.46), plank, Vector3(0, 0.1, 0.02))
	ell(body, Vector3(0.1, 0.07, 0.1), hull, Vector3(0, 0.12, 0.4))            # stern castle
	cone(body, 0.02, 0.3, hull, Vector3(0, 0.12, -0.6), Vector3(PI * 0.5 - 0.35, 0, 0), 0.008, 5)   # bowsprit
	for sx in [-1.0, 1.0]:
		for gz in [-0.18, 0.04, 0.26]:
			ell(body, Vector3(0.012, 0.018, 0.022), Color("#0E0E10"), Vector3(float(sx) * 0.215, 0.02, gz))
	var head := _pivot(body, "head", Vector3(0, 0.14, -0.1))
	cone(head, 0.014, 0.75, plank, Vector3(0, 0.38, 0), Vector3.ZERO, 0.01, 5)
	ell(head, Vector3(0.2, 0.2, 0.012), sail, Vector3(0, 0.4, -0.02))
	ell(head, Vector3(0.14, 0.12, 0.012), sail, Vector3(0, 0.7, -0.02))
	ell(head, Vector3(0.07, 0.03, 0.008), Color("#C9302C"), Vector3(0.06, 0.78, 0.0), Vector3.ZERO, 0.4)
	if cutter:
		cone(body, 0.014, 0.55, plank, Vector3(0, 0.3, 0.28), Vector3.ZERO, 0.01, 5)
		ell(body, Vector3(0.14, 0.14, 0.01), sail, Vector3(0, 0.32, 0.27))
	root.set_meta("parts", {"root": rig, "body": body, "head": head})
	return root

static func _turtle(id: String) -> Node3D:
	var moss := id == "mossback_turtle"
	var tide := id == "tide_turtle"
	var shell := Color("#477B56") if moss else (Color("#2F7C8C") if tide else Color("#4C8B61"))
	var skin := Color("#8BAE79") if moss else (Color("#7FB6A8") if tide else Color("#9AA66A"))
	var root := Node3D.new()
	var rig := _pivot(root, "rig", Vector3.ZERO)
	rig.scale = Vector3.ONE * (1.9 if moss else (1.6 if tide else 0.85))
	var body := _pivot(rig, "body", Vector3(0, 0.3, 0))
	ell(body, Vector3(0.55, 0.3, 0.68), shell, Vector3(0, 0.15, 0))
	ell(body, Vector3(0.5, 0.22, 0.62), shell.lightened(0.1), Vector3(0, 0.3, 0))
	ell(body, Vector3(0.58, 0.1, 0.7), shell.darkened(0.3), Vector3(0, 0.02, 0))   # rim
	# shell plates
	for p in [[0, 0.46, 0], [-0.25, 0.4, 0.15], [0.25, 0.4, 0.15], [-0.25, 0.4, -0.2], [0.25, 0.4, -0.2]]:
		ell(body, Vector3(0.13, 0.05, 0.14), shell.darkened(0.12), Vector3(float(p[0]), float(p[1]) * 0.9 - 0.03, float(p[2])))
	if moss:
		for i in 7: ell(body, Vector3(0.12, 0.05, 0.1), Color("#7BAF6B"), Vector3(-0.3 + float(i % 4) * 0.2, 0.44 + float(i % 2) * 0.03, -0.3 + float(i) * 0.1))
		for i in 3: cone(body, 0.03, 0.2, Color("#F1E3A0"), Vector3(-0.2 + float(i) * 0.2, 0.55, 0.1), Vector3.ZERO, 0.0, 5, 0.5)
	var head := _pivot(body, "head", Vector3(0, 0.12, -0.7))
	ell(head, Vector3(0.14, 0.12, 0.17), skin, Vector3(0, 0.02, -0.05))
	ell(head, Vector3(0.08, 0.06, 0.07), skin.darkened(0.05), Vector3(0, -0.03, -0.18))
	for sx in [-1.0, 1.0]: _eye(head, 0.03, Vector3(float(sx) * 0.11, 0.06, -0.1), Color("#1B1A12"))
	var parts := {"root": rig, "body": body, "head": head}
	var names := ["leg_l", "leg_r", "leg_bl", "leg_br"]
	for i in 4:
		var sx := -1.0 if i % 2 == 0 else 1.0
		var z := -0.36 if i < 2 else 0.4
		var leg := _pivot(rig, names[i], Vector3(sx * 0.46, 0.22, z))
		ell(leg, Vector3(0.13, 0.17, 0.17), skin.darkened(0.08), Vector3(sx * 0.04, -0.08, 0))
		ell(leg, Vector3(0.12, 0.04, 0.18), skin.darkened(0.2), Vector3(sx * 0.04, -0.2, -0.02))
		parts[names[i]] = leg
	var tail := _pivot(body, "tail", Vector3(0, 0.1, 0.68))
	cone(tail, 0.05, 0.2, skin, Vector3(0, 0, 0.08), Vector3(PI * 0.5, 0, 0), 0.0, 5)
	parts["tail"] = tail
	root.set_meta("parts", parts)
	return root

# ---------------------------------------------------------------------------
# Dragons
# ---------------------------------------------------------------------------

static func _dragon(id: String) -> Node3D:
	var ice := id == "glacial_wyrm"
	var scale_c := Color("#76BBD6") if ice else Color("#C4472B")
	var belly := Color("#D8F2FA") if ice else Color("#E8A94A")
	var membrane := Color("#3F7FA8") if ice else Color("#8A2A22")
	var horn := Color("#EAF9FF") if ice else Color("#2E1E1A")
	var glow := Color("#BDF7FF") if ice else Color("#FFB347")
	var root := Node3D.new()
	var rig := _pivot(root, "rig", Vector3.ZERO)
	rig.scale = Vector3.ONE * (2.2 if ice else 2.0)
	var body := _pivot(rig, "body", Vector3(0, 1.0, 0))
	ell(body, Vector3(0.38, 0.36, 0.62), scale_c, Vector3.ZERO)
	ell(body, Vector3(0.4, 0.38, 0.4), scale_c, Vector3(0, 0.02, -0.38))
	ell(body, Vector3(0.3, 0.2, 0.62), belly, Vector3(0, -0.2, -0.02))
	for i in 7:   # dorsal plates
		var t := float(i) / 6.0
		cone(body, 0.07 - 0.02 * t, 0.2 - 0.06 * t, horn, Vector3(0, 0.38 + 0.02 * sin(t * PI), -0.45 + t * 0.9), Vector3(-0.25, 0, 0), 0.0, 4, 0.8 if ice else 0.0)
	# neck: arched S-curve of overlapping ellipsoids
	var head_pos := Vector3(0, 0.78, -1.02)
	for i in 5:
		var t := float(i) / 4.0
		ell(body, Vector3(0.2 - 0.04 * t, 0.2 - 0.04 * t, 0.16), scale_c, Vector3(0, 0.12 + t * 0.58, -0.58 - t * 0.38), Vector3(0.3 - t * 0.4, 0, 0))
		ell(body, Vector3(0.12, 0.1, 0.1), belly, Vector3(0, 0.0 + t * 0.55, -0.66 - t * 0.38))
	var head := _pivot(body, "head", head_pos)
	ell(head, Vector3(0.2, 0.17, 0.24), scale_c, Vector3(0, 0, -0.05))
	ell(head, Vector3(0.13, 0.1, 0.22), scale_c.lightened(0.06), Vector3(0, -0.05, -0.3))
	ell(head, Vector3(0.12, 0.05, 0.2), belly, Vector3(0, -0.12, -0.28))
	for sx in [-1.0, 1.0]:
		cone(head, 0.06, 0.5, horn, Vector3(float(sx) * 0.12, 0.2, 0.18), Vector3(1.0, 0, -float(sx) * 0.3), 0.0, 5, 0.6 if ice else 0.0)
		cone(head, 0.03, 0.2, horn, Vector3(float(sx) * 0.2, 0.0, 0.12), Vector3(0.2, 0, -float(sx) * 1.2), 0.0, 4)
		ell(head, Vector3(0.04, 0.035, 0.03), glow, Vector3(float(sx) * 0.13, 0.06, -0.18), Vector3.ZERO, 2.4)
		ell(head, Vector3(0.015, 0.015, 0.01), Color("#1A1210"), Vector3(float(sx) * 0.13, 0.06, -0.2))
		for tcount in 3:
			cone(head, 0.012, 0.05, Color("#F7F2E6"), Vector3(float(sx) * 0.07, -0.1, -0.24 - float(tcount) * 0.07), Vector3(PI, 0, 0), 0.0, 4)
		ell(head, Vector3(0.012, 0.012, 0.012), Color("#1A1210"), Vector3(float(sx) * 0.04, -0.01, -0.5))
	var parts := {"root": rig, "body": body, "head": head}
	# wings: arm bone to a wrist, three finger bones fanning backwards, membrane panels between them
	for sx in [-1.0, 1.0]:
		var sg: float = float(sx)
		var wing := _pivot(body, "wing_l" if sx < 0 else "wing_r", Vector3(sg * 0.3, 0.32, -0.1))
		wing.rotation.z = sg * 0.3
		var wrist := Vector3(sg * 0.9, 0.1, -0.05)
		cone(wing, 0.05, 0.92, scale_c.darkened(0.2), Vector3(sg * 0.45, 0.05, -0.02), Vector3(0, 0, -sg * (PI * 0.5 - 0.1)), 0.07, 6)
		ell(wing, Vector3(0.07, 0.07, 0.07), horn, wrist)
		cone(wing, 0.02, 0.2, horn, wrist + Vector3(sg * 0.02, 0.1, -0.08), Vector3(-0.5, 0, -sg * 0.3), 0.0, 4, 0.8 if ice else 0.0)   # wing claw
		var mags := [0.35, 0.8, 1.25]
		for f in 3:
			var psi: float = sg * float(mags[f])
			var dir := Vector3(sin(psi), 0.0, cos(psi))
			cone(wing, 0.018, 1.0 - 0.1 * float(f), horn, wrist + dir * 0.5 * (1.0 - 0.1 * float(f)), Vector3(PI * 0.5, psi, 0), 0.025, 4)
		for q in [0.1, 0.575, 1.025]:
			var qpsi: float = sg * float(q)
			var qdir := Vector3(sin(qpsi), 0.0, cos(qpsi))
			ell(wing, Vector3(0.33, 0.008, 0.52), membrane, wrist * 0.9 + qdir * 0.46, Vector3(0, qpsi, 0), 0.12)
		ell(wing, Vector3(0.42, 0.008, 0.4), membrane.darkened(0.05), Vector3(sg * 0.42, 0.0, 0.38), Vector3(0, sg * 0.1, 0), 0.1)
		parts["wing_l" if sx < 0 else "wing_r"] = wing
	# legs
	var names := ["leg_l", "leg_r", "leg_bl", "leg_br"]
	for i in 4:
		var sx := -1.0 if i % 2 == 0 else 1.0
		var z := -0.36 if i < 2 else 0.4
		var leg := _pivot(rig, names[i], Vector3(sx * 0.34, 0.95, z))
		ell(leg, Vector3(0.15, 0.28, 0.17), scale_c, Vector3(0, -0.2, 0))
		cone(leg, 0.06, 0.5, scale_c.darkened(0.12), Vector3(0, -0.6, 0.02), Vector3(0.2, 0, 0), 0.1, 6)
		ell(leg, Vector3(0.13, 0.05, 0.2), scale_c.darkened(0.2), Vector3(0, -0.92, -0.06))
		for t in [-1.0, 0.0, 1.0]:
			cone(leg, 0.02, 0.1, horn, Vector3(float(t) * 0.07, -0.94, -0.24), Vector3(-PI * 0.5, 0, 0), 0.0, 4)
		parts[names[i]] = leg
	# long tail with spade tip
	var tail := _pivot(body, "tail", Vector3(0, 0.05, 0.6))
	for i in 7:
		var t := float(i)
		ell(tail, Vector3(0.22 - 0.028 * t, 0.2 - 0.025 * t, 0.2), scale_c.darkened(0.02 * t), Vector3(0, -0.02 - t * 0.02, 0.1 + t * 0.26))
	cone(tail, 0.12, 0.3, horn, Vector3(0, -0.14, 1.92), Vector3(-PI * 0.5, 0, 0), 0.0, 4, 0.8)
	parts["tail"] = tail
	root.set_meta("parts", parts)
	return root


## Chimera: the lion body from the quad table plus a goat head on the spine, bat wings and a snake tail.
static func _chimera(id: String) -> Node3D:
	var root := _quadruped(_quad_spec(id), id)
	var parts: Dictionary = root.get_meta("parts")
	var body: Node3D = parts["body"]
	var goat := Color("#D9D2C0"); var horn := Color("#2F2A26"); var hide := Color("#6B1F18"); var scales := Color("#3E8F3A")
	# goat head rising from the shoulders
	var neck2 := _pivot(body, "head2", Vector3(0, 0.34, -0.18))
	cone(neck2, 0.1, 0.34, goat.darkened(0.1), Vector3(0, 0.14, -0.04), Vector3(-0.25, 0, 0), 0.07, 7)
	ell(neck2, Vector3(0.1, 0.1, 0.13), goat, Vector3(0, 0.34, -0.12))
	ell(neck2, Vector3(0.06, 0.05, 0.08), goat.lightened(0.1), Vector3(0, 0.3, -0.24))
	cone(neck2, 0.025, 0.1, goat.darkened(0.25), Vector3(0, 0.22, -0.19), Vector3(0.2, 0, 0), 0.0, 5)   # beard
	for sx in [-1.0, 1.0]:
		cone(neck2, 0.035, 0.26, horn, Vector3(float(sx) * 0.07, 0.46, -0.08), Vector3(0.9, 0, -float(sx) * 0.55), 0.012, 6)
		_eye(neck2, 0.018, Vector3(float(sx) * 0.07, 0.36, -0.22), Color("#F2C94C"), 1.2)
	parts["head2"] = neck2
	# bat wings: arm bone, three finger spars, red membrane
	for sx in [-1.0, 1.0]:
		var wing := _pivot(body, "wing_l" if sx < 0 else "wing_r", Vector3(float(sx) * 0.2, 0.28, -0.02))
		wing.rotation.z = float(sx) * 0.45
		cone(wing, 0.035, 0.7, horn, Vector3(float(sx) * 0.32, 0.03, 0.0), Vector3(0, 0, -float(sx) * (PI * 0.5 - 0.15)), 0.05, 6)
		for k in 3:
			var kf := float(k)
			cone(wing, 0.012, 0.55 - kf * 0.07, horn, Vector3(float(sx) * (0.52 + kf * 0.04), 0.0, 0.1 + kf * 0.17), Vector3(0.0, float(sx) * (0.1 + kf * 0.25), -float(sx) * (PI * 0.5 - 0.3 + kf * 0.15)), 0.02, 4)
			ell(wing, Vector3(0.22 - kf * 0.02, 0.012, 0.14), hide, Vector3(float(sx) * (0.36 + kf * 0.06), -0.01, 0.1 + kf * 0.16), Vector3(0, float(sx) * 0.3, 0))
		parts["wing_l" if sx < 0 else "wing_r"] = wing
	# snake tail: a chain of scaled segments ending in a small head
	var tail: Node3D = parts["tail"]
	for i in 7:
		var t := float(i)
		ell(tail, Vector3(0.07 - t * 0.006, 0.07 - t * 0.006, 0.1), scales if i % 2 == 0 else scales.darkened(0.15), Vector3(0, 0.05 + sin(t * 0.7) * 0.06 + t * 0.03, 0.15 + t * 0.16))
	ell(tail, Vector3(0.06, 0.05, 0.09), scales.lightened(0.1), Vector3(0, 0.34, 1.32))
	for sx in [-1.0, 1.0]: _eye(tail, 0.012, Vector3(float(sx) * 0.035, 0.37, 1.38), Color("#F2C94C"), 1.0)
	root.set_meta("parts", parts)
	return root

## Hearth Valkyrie: a tall armoured warrior in white and gold with feathered wings, a winged helm and a glowing spear.
static func _valkyrie() -> Node3D:
	var steel := Color("#DCE4EE"); var gold := Color("#E3B64A"); var cloth := Color("#2C4A8A"); var skin := Color("#E8C4A4"); var hair := Color("#E8C86A"); var plume := Color("#F4F8FF")
	var root := Node3D.new()
	var rig := _pivot(root, "rig", Vector3.ZERO)
	rig.scale = Vector3.ONE * 1.9
	var body := _pivot(rig, "body", Vector3(0, 0.95, 0))
	ell(body, Vector3(0.17, 0.24, 0.1), steel, Vector3(0, 0.05, 0))             # cuirass
	ell(body, Vector3(0.15, 0.08, 0.1), gold, Vector3(0, 0.0, -0.01))           # belt plate
	ell(body, Vector3(0.12, 0.16, 0.09), cloth, Vector3(0, -0.2, 0))            # tabard
	cone(body, 0.2, 0.42, cloth, Vector3(0, -0.4, 0.0), Vector3.ZERO, 0.11, 8)   # skirt
	for sx in [-1.0, 1.0]: ell(body, Vector3(0.09, 0.05, 0.09), gold, Vector3(float(sx) * 0.2, 0.26, 0))   # pauldrons
	var head := _pivot(body, "head", Vector3(0, 0.36, 0))
	ell(head, Vector3(0.09, 0.1, 0.09), skin, Vector3(0, 0.04, 0))
	ell(head, Vector3(0.1, 0.07, 0.1), steel, Vector3(0, 0.1, 0.0))              # helm
	cone(head, 0.025, 0.12, gold, Vector3(0, 0.2, 0), Vector3.ZERO, 0.0, 5)       # crest
	for sx in [-1.0, 1.0]:
		ell(head, Vector3(0.015, 0.1, 0.05), plume, Vector3(float(sx) * 0.12, 0.16, 0.0), Vector3(0, 0, float(sx) * 0.5))   # helm wings
		_eye(head, 0.014, Vector3(float(sx) * 0.036, 0.05, -0.085), Color("#6AB8FF"), 1.4)
	cone(head, 0.07, 0.4, hair, Vector3(0, -0.08, 0.1), Vector3(0.25, 0, 0), 0.03, 6)  # long hair down the back
	var parts := {"root": rig, "body": body, "head": head}
	for sx in [-1.0, 1.0]:
		var arm := _pivot(body, "arm_l" if sx < 0 else "arm_r", Vector3(float(sx) * 0.22, 0.24, 0))
		cone(arm, 0.045, 0.5, skin, Vector3(0, -0.22, 0), Vector3.ZERO, 0.035, 6)
		ell(arm, Vector3(0.05, 0.1, 0.05), steel, Vector3(0, -0.4, 0))              # vambrace
		parts["arm_l" if sx < 0 else "arm_r"] = arm
		var leg := _pivot(rig, "leg_l" if sx < 0 else "leg_r", Vector3(float(sx) * 0.08, 0.8, 0))
		cone(leg, 0.055, 0.76, steel.darkened(0.08), Vector3(0, -0.38, 0), Vector3.ZERO, 0.04, 6)
		ell(leg, Vector3(0.05, 0.03, 0.09), gold, Vector3(0, -0.78, -0.03))
		parts["leg_l" if sx < 0 else "leg_r"] = leg
		# feathered wings
		var wing := _pivot(body, "wing_l" if sx < 0 else "wing_r", Vector3(float(sx) * 0.1, 0.2, 0.1))
		wing.rotation.z = float(sx) * 0.35
		for k in 5:
			var kf := float(k)
			ell(wing, Vector3(0.05, 0.015, 0.5 - kf * 0.05), plume if k % 2 == 0 else plume.darkened(0.06), Vector3(float(sx) * (0.14 + kf * 0.09), 0.18 - kf * 0.05, 0.28 - kf * 0.03), Vector3(0, float(sx) * (0.15 + kf * 0.05), float(sx) * (0.35 - kf * 0.1)))
		parts["wing_l" if sx < 0 else "wing_r"] = wing
	var rarm: Node3D = parts["arm_r"]
	cone(rarm, 0.015, 1.5, Color("#6B5A44"), Vector3(0, -0.45, -0.3), Vector3(PI * 0.5, 0, 0), 0.015, 6)    # spear shaft
	cone(rarm, 0.04, 0.26, Color("#EAF4FF"), Vector3(0, -0.45, -1.1), Vector3(-PI * 0.5, 0, 0), 0.0, 4, 1.6)   # glowing tip
	root.set_meta("parts", parts)
	return root

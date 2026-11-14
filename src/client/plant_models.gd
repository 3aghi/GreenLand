# STATUS: DONE
# PHASE: 6
# DEPENDS: client/creature_models.gd (shared primitive helpers)
# SPEC: High-detail procedural plants for gatherable nodes. Uses real curved, tapered, vertex-coloured blade
#   meshes (leaves, grass, petals) instead of cylinders and balls. Rare plants (dragon grass, frost lotus, moonbloom,
#   glimmer mushrooms, sunpetal, crystal clusters) are the showpieces and glow.
# API:
#   static func make(id: String) -> Node3D   # null when the id has no dedicated model
# NOTES: Blade meshes are cached per shape. Every instance has a visibility range for mobile culling.
class_name PlantModels
extends RefCounted

const VIS_END := 70.0
static var _blades: Dictionary = {}
static var _bmats: Dictionary = {}

const IDS := ["dragon_grass_patch", "frost_lotus_patch", "moonbloom_plant", "sunpetal_patch", "glimmer_mushroom_patch",
	"crystal_node", "berry_bush", "reed_patch", "wheat_patch", "carrot_patch"]

static func make(id: String) -> Node3D:
	var n := Node3D.new()
	match id:
		"dragon_grass_patch": _dragon_grass(n)
		"frost_lotus_patch": _frost_lotus(n)
		"moonbloom_plant": _moonbloom(n)
		"sunpetal_patch": _sunpetal(n)
		"glimmer_mushroom_patch": _glimmer(n)
		"crystal_node": _crystal(n)
		"berry_bush": _berry_bush(n)
		"reed_patch": _reeds(n)
		"wheat_patch": _wheat(n)
		"carrot_patch": _carrots(n)
		_:
			n.free()
			return null
	return n

# ---------------------------------------------------------------------------
# Blade mesh: grows along +Y from the origin, width along X, bends toward +Z
# ---------------------------------------------------------------------------

static func _blade_mesh(length: float, width: float, bend: float, base: Color, tip: Color, segs: int = 6, belly: float = 0.5) -> ArrayMesh:
	var key := "%.2f|%.2f|%.2f|%s|%s|%d|%.2f" % [length, width, bend, base.to_html(), tip.to_html(), segs, belly]
	if _blades.has(key): return _blades[key] as ArrayMesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pos := Vector3.ZERO
	var dl := length / float(segs)
	var rows: Array = []
	for i in range(segs + 1):
		var t := float(i) / float(segs)
		var ang := bend * t
		if i > 0:
			pos += Vector3(0, cos(ang), sin(ang)) * dl
		# width profile: widest at `belly`, pointed tip, narrow base
		var w := width * 0.5 * (sin(clampf(t / belly, 0.0, 1.0) * PI * 0.5) if t < belly else cos((t - belly) / (1.0 - belly) * PI * 0.5))
		if i == 0: w = width * 0.18
		var col := base.lerp(tip, t)
		rows.append([pos + Vector3(-w, 0, 0), pos + Vector3(w, 0, 0), col])
	for i in range(segs):
		var a: Array = rows[i]; var b: Array = rows[i + 1]
		var v0: Vector3 = a[0]; var v1: Vector3 = a[1]; var v2: Vector3 = b[0]; var v3: Vector3 = b[1]
		var c0: Color = a[2]; var c1: Color = b[2]
		for tri in [[v0, v2, v1, c0, c1, c0], [v1, v2, v3, c0, c1, c1]]:
			for k in 3:
				st.set_color(tri[3 + k] as Color)
				st.add_vertex(tri[k] as Vector3)
	st.generate_normals()
	var mesh := st.commit()
	_blades[key] = mesh
	return mesh

static func _bmat(glow: float, shiny: float) -> StandardMaterial3D:
	var key := "%.2f|%.2f" % [glow, shiny]
	if _bmats.has(key): return _bmats[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.62 - shiny * 0.4
	m.metallic_specular = 0.4 + shiny * 0.4
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = Color.WHITE
		m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		m.emission_energy_multiplier = glow
		# multiply operator needs an emission colour source: use the vertex colours through albedo texture-less trick
		m.emission = Color(0.9, 0.9, 0.9)
	_bmats[key] = m
	return m

## Places one blade. lean tilts it away from vertical (toward +Z before yaw), yaw spins it around Y.
static func blade(parent: Node3D, length: float, width: float, bend: float, base: Color, tip: Color, pos: Vector3, yaw: float, lean: float, glow: float = 0.0, shiny: float = 0.0, segs: int = 6, belly: float = 0.5) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _blade_mesh(length, width, bend, base, tip, segs, belly)
	mi.material_override = _bmat(glow, shiny)
	mi.position = pos
	mi.rotation = Vector3(lean, yaw, 0)
	mi.visibility_range_end = VIS_END
	parent.add_child(mi)
	return mi

static func _e(parent: Node3D, radii: Vector3, col: Color, pos: Vector3, rot: Vector3 = Vector3.ZERO, glow: float = 0.0) -> MeshInstance3D:
	var mi := CreatureModels.ell(parent, radii, col, pos, rot, glow)
	mi.visibility_range_end = VIS_END
	return mi

static func _c(parent: Node3D, r_bot: float, h: float, col: Color, pos: Vector3, rot: Vector3 = Vector3.ZERO, r_top: float = 0.0, segs: int = 8, glow: float = 0.0) -> MeshInstance3D:
	var mi := CreatureModels.cone(parent, r_bot, h, col, pos, rot, r_top, segs, glow)
	mi.visibility_range_end = VIS_END
	return mi

static func _rng(seed_text: String) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash(seed_text)
	return r

# ---------------------------------------------------------------------------
# Rare plants
# ---------------------------------------------------------------------------

static func _dragon_grass(n: Node3D) -> void:
	var r := _rng("dragon_grass")
	# scorched, scaly mound the grass grows out of
	_e(n, Vector3(0.55, 0.2, 0.5), Color("#3A1F1B"), Vector3(0, 0.1, 0))
	for i in 5:
		var a := float(i) * 1.26
		_e(n, Vector3(0.16, 0.09, 0.14), Color("#5C2A22").lerp(Color("#8A3A28"), r.randf()), Vector3(cos(a) * 0.42, 0.08, sin(a) * 0.4), Vector3(0, a, 0.3))
	# tall crimson-to-ember blades
	for i in 16:
		var a := float(i) * 2.399
		var d := 0.08 + r.randf() * 0.34
		var h := 0.8 + r.randf() * 0.8
		blade(n, h, 0.13, 0.55 + r.randf() * 0.4, Color("#5E1414"), Color("#FF9A2E"), Vector3(cos(a) * d, 0.12, sin(a) * d), a, 0.1 + r.randf() * 0.35, 0.35, 0.3, 7, 0.4)
	# flame-shaped blooms in the centre
	for i in 5:
		var a := float(i) / 5.0 * TAU
		blade(n, 0.55, 0.17, 0.35, Color("#FF5A1F"), Color("#FFE27A"), Vector3(cos(a) * 0.06, 0.45, sin(a) * 0.06), a, 0.35, 1.5, 0.2, 6, 0.35)
	_e(n, Vector3(0.09, 0.09, 0.09), Color("#FFB347"), Vector3(0, 0.6, 0), Vector3.ZERO, 2.4)
	# drifting embers
	for i in 6:
		var a := float(i) * 1.1
		_e(n, Vector3(0.025, 0.025, 0.025), Color("#FFB347"), Vector3(cos(a) * 0.32, 0.9 + r.randf() * 0.7, sin(a) * 0.32), Vector3.ZERO, 3.0)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.45, 0.15)
	light.light_energy = 0.7
	light.omni_range = 3.5
	light.position = Vector3(0, 0.9, 0)
	n.add_child(light)

static func _frost_lotus(n: Node3D) -> void:
	_e(n, Vector3(0.62, 0.04, 0.62), Color("#2F6F6A"), Vector3(0, 0.05, 0))   # lily pad
	_e(n, Vector3(0.5, 0.03, 0.5), Color("#4C9A8E"), Vector3(0, 0.08, 0))
	for layer in 3:
		var cnt := 8 - layer
		for i in cnt:
			var a := float(i) / float(cnt) * TAU + float(layer) * 0.4
			var lean := 0.55 - float(layer) * 0.17
			blade(n, 0.66 - float(layer) * 0.1, 0.3, 0.85, Color("#BFEFFF").lerp(Color("#FFFFFF"), float(layer) * 0.3), Color("#7FC8F2"), Vector3(cos(a) * 0.05, 0.1 + float(layer) * 0.07, sin(a) * 0.05), a, lean, 1.1, 0.5, 7, 0.45)
	_e(n, Vector3(0.1, 0.1, 0.1), Color("#C8FBFF"), Vector3(0, 0.3, 0), Vector3.ZERO, 3.0)
	for i in 6:
		var a := float(i) / 6.0 * TAU
		_c(n, 0.05, 0.4 + float(i % 3) * 0.12, Color("#9FE6FF"), Vector3(cos(a) * 0.72, 0.22, sin(a) * 0.72), Vector3(sin(a) * 0.2, 0, -cos(a) * 0.2), 0.0, 5, 1.2)   # ice shards
	var light := OmniLight3D.new()
	light.light_color = Color(0.6, 0.9, 1.0)
	light.light_energy = 0.5
	light.omni_range = 3.0
	light.position = Vector3(0, 0.5, 0)
	n.add_child(light)

static func _moonbloom(n: Node3D) -> void:
	var r := _rng("moonbloom")
	for i in 7:   # broad dark leaves
		var a := float(i) / 7.0 * TAU
		blade(n, 0.7, 0.3, 0.9, Color("#1F5E52"), Color("#4FA089"), Vector3(cos(a) * 0.12, 0.0, sin(a) * 0.12), a + PI, 0.8, 0.0, 0.25, 6, 0.5)
	for i in 3:
		var a := float(i) / 3.0 * TAU + 0.5
		var h := 0.85 + float(i) * 0.15
		var bx := cos(a) * 0.22; var bz := sin(a) * 0.22
		_c(n, 0.03, h, Color("#2E7C68"), Vector3(bx, h * 0.5, bz), Vector3(sin(a) * 0.12, 0, -cos(a) * 0.12), 0.02, 5)
		var top := Vector3(bx + sin(a) * 0.05, h, bz - cos(a) * 0.05)
		for p in 7:
			var pa := float(p) / 7.0 * TAU
			blade(n, 0.46, 0.24, 0.0, Color("#C4D0FF"), Color("#7C86FF"), top, pa, 0.35, 1.1, 0.5, 6, 0.5).rotation.x = 0.35
		_e(n, Vector3(0.05, 0.05, 0.05), Color("#F4F7FF"), top + Vector3(0, 0.1, 0), Vector3.ZERO, 3.0)
	for i in 8:   # floating spores
		var a := float(i) * 0.8
		_e(n, Vector3(0.02, 0.02, 0.02), Color("#BFD0FF"), Vector3(cos(a) * 0.5, 0.5 + r.randf() * 1.0, sin(a) * 0.5), Vector3.ZERO, 3.0)
	var light := OmniLight3D.new()
	light.light_color = Color(0.6, 0.65, 1.0)
	light.light_energy = 0.5
	light.omni_range = 3.0
	light.position = Vector3(0, 1.1, 0)
	n.add_child(light)

static func _sunpetal(n: Node3D) -> void:
	var r := _rng("sunpetal")
	var spots := [Vector3(-0.35, 0, 0.1), Vector3(0.3, 0, -0.1), Vector3(0.0, 0, 0.4)]
	for k in 3:
		var base: Vector3 = spots[k]
		var h := 0.75 + float(k) * 0.1
		for l in 3:
			blade(n, 0.4, 0.16, 0.8, Color("#2E7A32"), Color("#6DC454"), base + Vector3(0, 0.02, 0), float(l) * 2.1 + float(k), 0.85, 0.0, 0.3, 5, 0.5)
		_c(n, 0.03, h, Color("#3F8F3A"), base + Vector3(0, h * 0.5, 0), Vector3.ZERO, 0.025, 6)
		var head := _pivot_at(n, base + Vector3(0, h, 0), Vector3(-0.55, float(k) * 1.3, 0))
		_e(head, Vector3(0.12, 0.12, 0.04), Color("#5B3418"), Vector3.ZERO)
		for p in 14:
			var a := float(p) / 14.0 * TAU
			var petal := blade(head, 0.2, 0.09, 0.0, Color("#F9B91B"), Color("#FFE15A"), Vector3(cos(a) * 0.1, sin(a) * 0.1, 0.0), 0.0, 0.0, 0.5, 0.3, 4, 0.5)
			petal.basis = Basis(Vector3(0, 0, 1), a - PI * 0.5) * Basis(Vector3(1, 0, 0), 0.22)
		_e(head, Vector3(0.07, 0.07, 0.03), Color("#7A4A22"), Vector3(0, 0, 0.03))

static func _pivot_at(parent: Node3D, pos: Vector3, rot: Vector3) -> Node3D:
	var p := Node3D.new()
	p.position = pos
	p.rotation = rot
	parent.add_child(p)
	return p

static func _glimmer(n: Node3D) -> void:
	var r := _rng("glimmer")
	_e(n, Vector3(0.6, 0.05, 0.6), Color("#3C5E52"), Vector3(0, 0.03, 0))
	_e(n, Vector3(0.5, 0.02, 0.5), Color("#83F0C6"), Vector3(0, 0.06, 0), Vector3.ZERO, 0.9)
	var specs := [[0.0, 0.0, 0.5, 0.26], [0.3, 0.12, 0.3, 0.17], [-0.28, 0.1, 0.34, 0.2], [0.12, -0.3, 0.22, 0.14], [-0.15, -0.25, 0.16, 0.1], [0.4, -0.2, 0.14, 0.09]]
	for s in specs:
		var x: float = s[0]; var z: float = s[1]; var h: float = s[2]; var cr: float = s[3]
		_c(n, cr * 0.28, h, Color("#E8DDCB"), Vector3(x, h * 0.5, z), Vector3(r.randf_range(-0.12, 0.12), 0, r.randf_range(-0.12, 0.12)), cr * 0.2, 8)
		_e(n, Vector3(cr, cr * 0.55, cr), Color("#2FBF9A"), Vector3(x, h + cr * 0.1, z), Vector3.ZERO, 0.55)
		_e(n, Vector3(cr * 0.8, cr * 0.25, cr * 0.8), Color("#7CE8C8"), Vector3(x, h + cr * 0.02, z), Vector3.ZERO, 0.4)   # gill rim
		for k in 4:
			var a := float(k) * 1.7
			_e(n, Vector3(cr * 0.14, cr * 0.1, cr * 0.14), Color("#E9FFF7"), Vector3(x + cos(a) * cr * 0.55, h + cr * 0.45, z + sin(a) * cr * 0.55), Vector3.ZERO, 1.5)
	var light := OmniLight3D.new()
	light.light_color = Color(0.5, 1.0, 0.8)
	light.light_energy = 0.5
	light.omni_range = 3.0
	light.position = Vector3(0, 0.6, 0)
	n.add_child(light)

static func _crystal(n: Node3D) -> void:
	_e(n, Vector3(0.8, 0.38, 0.7), Color("#5E6068"), Vector3(0, 0.25, 0))
	_e(n, Vector3(0.45, 0.28, 0.4), Color("#73757D"), Vector3(0.5, 0.2, -0.2))
	_e(n, Vector3(0.38, 0.24, 0.35), Color("#686A72"), Vector3(-0.45, 0.18, 0.25))
	var cols := [Color("#7FD8FF"), Color("#A58BFF"), Color("#6AF0E0")]
	var spec := [[0.0, 0.0, 1.25, 0.2, 0.0, 0.0], [0.3, 0.1, 0.9, 0.15, 0.35, 0.2], [-0.3, 0.05, 0.85, 0.14, -0.4, -0.15], [0.1, -0.3, 0.7, 0.13, 0.15, -0.5],
		[-0.15, 0.3, 0.65, 0.12, -0.2, 0.5], [0.5, -0.1, 0.5, 0.1, 0.7, -0.1], [-0.52, 0.2, 0.45, 0.1, -0.7, 0.1]]
	for i in spec.size():
		var s: Array = spec[i]
		var col: Color = cols[i % 3]
		var h: float = s[2]; var rad: float = s[3]
		var tilt := Vector3(float(s[5]) * 0.5, 0, -float(s[4]) * 0.5)
		var holder := _pivot_at(n, Vector3(float(s[0]), 0.35, float(s[1])), tilt)
		_c(holder, rad, h * 0.62, col, Vector3(0, h * 0.31, 0), Vector3.ZERO, rad, 6, 0.9)
		_c(holder, rad, h * 0.38, col.lightened(0.25), Vector3(0, h * 0.62 + h * 0.19, 0), Vector3.ZERO, 0.0, 6, 1.6)
	var light := OmniLight3D.new()
	light.light_color = Color(0.6, 0.85, 1.0)
	light.light_energy = 0.6
	light.omni_range = 3.5
	light.position = Vector3(0, 1.0, 0)
	n.add_child(light)

# ---------------------------------------------------------------------------
# Common plants (upgraded)
# ---------------------------------------------------------------------------

static func _berry_bush(n: Node3D) -> void:
	var r := _rng("berry")
	_e(n, Vector3(0.7, 0.4, 0.65), Color("#2C6A2E"), Vector3(0, 0.4, 0))
	for i in 26:
		var a := float(i) * 2.399
		var d := 0.12 + r.randf() * 0.55
		var h := 0.15 + r.randf() * 0.65
		blade(n, 0.32, 0.2, 0.7, Color("#2A6A2E"), Color("#5DB554").lerp(Color("#3F9A44"), r.randf()), Vector3(cos(a) * d, h, sin(a) * d), a, 0.9 - r.randf() * 0.5, 0.0, 0.35, 5, 0.5)
	for i in 14:
		var a := float(i) * 1.9 + 0.4
		var d := 0.45 + r.randf() * 0.25
		_e(n, Vector3(0.05, 0.05, 0.05), Color("#C9213B") if i % 3 else Color("#7B1FA2"), Vector3(cos(a) * d, 0.3 + r.randf() * 0.55, sin(a) * d), Vector3.ZERO, 0.0)
		_e(n, Vector3(0.012, 0.012, 0.012), Color("#FFFFFF"), Vector3(cos(a) * d - 0.02, 0.34 + r.randf() * 0.55, sin(a) * d - 0.02), Vector3.ZERO, 0.4)

static func _reeds(n: Node3D) -> void:
	var r := _rng("reeds")
	for i in 14:
		var a := float(i) * 2.399
		var d := 0.05 + r.randf() * 0.4
		var h := 1.2 + r.randf() * 0.7
		blade(n, h, 0.1, 0.35 + r.randf() * 0.3, Color("#6A8238"), Color("#B8C66A"), Vector3(cos(a) * d, 0, sin(a) * d), a, 0.05 + r.randf() * 0.2, 0.0, 0.2, 7, 0.3)
		if i % 4 == 0:
			_c(n, 0.05, 0.3, Color("#6B3F20"), Vector3(cos(a) * d, h * 0.82, sin(a) * d), Vector3.ZERO, 0.05, 6)

static func _wheat(n: Node3D) -> void:
	var r := _rng("wheat")
	for i in 22:
		var a := float(i) * 2.399
		var d := 0.05 + r.randf() * 0.5
		var h := 0.75 + r.randf() * 0.25
		var lean := 0.05 + r.randf() * 0.25
		var pos := Vector3(cos(a) * d, 0, sin(a) * d)
		blade(n, h, 0.07, 0.4, Color("#9A8F30"), Color("#E7C94A"), pos, a, lean, 0.0, 0.1, 5, 0.3)
		# grain head sits exactly at the bent blade tip
		var tp := _tip(h, 0.4, lean, a)
		var head := _pivot_at(n, pos + tp, Vector3(lean + 0.3, a, 0))
		_e(head, Vector3(0.03, 0.12, 0.03), Color("#E8C84A"), Vector3(0, 0.07, 0))
		_e(head, Vector3(0.028, 0.09, 0.028), Color("#F3D966"), Vector3(0.015, 0.11, 0.0))

## Tip position of a blade after bend, lean and yaw (matches _blade_mesh).
static func _tip(length: float, bend: float, lean: float, yaw: float) -> Vector3:
	var y := length * (sin(bend) / bend) if bend > 0.001 else length
	var z := length * ((1.0 - cos(bend)) / bend) if bend > 0.001 else 0.0
	return Basis(Vector3.UP, yaw) * (Basis(Vector3.RIGHT, lean) * Vector3(0, y, z))

static func _carrots(n: Node3D) -> void:
	var r := _rng("carrot")
	_e(n, Vector3(0.55, 0.05, 0.55), Color("#5B3A22"), Vector3(0, 0.03, 0))
	for k in 5:
		var a := float(k) / 5.0 * TAU
		var base := Vector3(cos(a) * 0.28, 0, sin(a) * 0.28)
		_c(n, 0.06, 0.18, Color("#E7762A"), base + Vector3(0, 0.02, 0), Vector3(PI, 0, 0), 0.0, 8)
		for l in 6:
			var la := float(l) / 6.0 * TAU + float(k)
			blade(n, 0.5, 0.07, 0.6, Color("#2F7D32"), Color("#69C255"), base + Vector3(0, 0.1, 0), la, 0.25 + r.randf() * 0.4, 0.0, 0.2, 5, 0.4)

# STATUS: DONE
# PHASE: 1
# DEPENDS: 
# SPEC: Builds primitive-mesh stand-ins for every content id so the whole game is playable with zero
#   imported art: low-poly trees, rocks, bushes, creatures made of spheres/capsules, simple
#   huts, an original stylised character. Colours derived from the id hash and biome colours.
#   Uses StandardMaterial3D without textures.
# API:
#   static func make(kind: String, id: String) -> Node3D
#   static func parts_of(n: Node3D) -> Dictionary     # animation parts for AnimationDriver.bind()
#   static func color_for(id: String, sat: float = 0.5, val: float = 0.8) -> Color
# NOTES: kind is "node" (resource node id), "creature", "structure" (building id) or "player".
#   Unknown ids still return a coloured box, so new data never breaks the game. The returned Node3D
#   has its origin on the ground and its front toward -Z. Animated kinds (creature, player) contain
#   an inner pivot tree; the animation parts are stored in node meta "parts".
class_name PlaceholderFactory
extends RefCounted

static var _mat_cache: Dictionary = {}

const SIGNATURE_COLORS := {"sky_ore_vein": "#9FE3FF", "frost_salt_deposit": "#E8F6FF", "glow_oyster": "#FFE9A8", "ember_crystal_node": "#FF6A2E", "star_shard_node": "#C8A6FF", "storm_glass_cluster": "#5E9BFF", "frostfang_ice_node": "#7FFFE8", "origin_core_node": "#FFD86B"}

static func make(kind: String, id: String) -> Node3D:
	var n: Node3D = null
	match kind:
		"node":
			n = _make_node(id)
		"creature":
			n = _make_creature(id)
		"structure":
			n = _make_structure(id)
		"player":
			n = _make_player(id)
		_:
			n = Node3D.new()
			n.add_child(_box(Vector3(0.8, 0.8, 0.8), color_for(id), Vector3(0, 0.4, 0)))
	n = ModelOverride.wrap(kind, id, n)   # drop-in .glb from assets/models/ replaces the procedural model
	n.name = "%s_%s" % [kind, id]
	return n

static func make_player(id: String, gender: String = "male", outfit_id: String = "starter") -> Node3D:
	# outfit_id may carry the look code: "royalty#h1c4s0e6r1" (see CharacterLook)
	var decoded := CharacterLook.decode(outfit_id)
	return CharacterBuilder.build(gender, str(decoded["outfit"]), decoded["look"] as Dictionary)

static func parts_of(n: Node3D) -> Dictionary:
	if n != null and n.has_meta("parts"):
		return n.get_meta("parts") as Dictionary
	return {}

static func color_for(id: String, sat: float = 0.5, val: float = 0.8) -> Color:
	var h := float(id.hash() % 360) / 360.0
	return Color.from_hsv(h, sat, val)

# ---------------------------------------------------------------------------
# Primitive helpers
# ---------------------------------------------------------------------------

static func _mat(c: Color, emissive: bool = false) -> StandardMaterial3D:
	var key := c.to_html() + ("e" if emissive else "")
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.78
	m.metallic = 0.05
	m.metallic_specular = 0.35
	if emissive:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = 1.6
	_mat_cache[key] = m
	return m

static func _inst(mesh: Mesh, c: Color, pos: Vector3, emissive: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat(c, emissive)
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return mi

static func _box(size: Vector3, c: Color, pos: Vector3) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	return _inst(m, c, pos)

static func _sphere(r: float, c: Color, pos: Vector3, emissive: bool = false) -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 16
	m.rings = 8
	return _inst(m, c, pos, emissive)

static func _cyl(r_top: float, r_bottom: float, h: float, c: Color, pos: Vector3, segments: int = 6, emissive: bool = false) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = r_top
	m.bottom_radius = r_bottom
	m.height = h
	m.radial_segments = segments
	m.rings = 1
	return _inst(m, c, pos, emissive)

static func _capsule(r: float, h: float, c: Color, pos: Vector3) -> MeshInstance3D:
	var m := CapsuleMesh.new()
	m.radius = r
	m.height = maxf(h, r * 2.0)
	m.radial_segments = 12
	m.rings = 5
	return _inst(m, c, pos)

static func _pivot(parent: Node3D, pivot_name: String, pos: Vector3) -> Node3D:
	var p := Node3D.new()
	p.name = pivot_name
	p.position = pos
	parent.add_child(p)
	return p

# ---------------------------------------------------------------------------
# Resource nodes
# ---------------------------------------------------------------------------

static func _make_node(id: String) -> Node3D:
	var plant := PlantModels.make(id)
	if plant != null:
		return plant
	var flower := FloraKit.node_model(id)
	if flower != null:
		return flower
	var bespoke := NodeModels.make(id)
	if bespoke != null:
		return bespoke
	var n := Node3D.new()
	match id:
		"oak_tree":
			n.add_child(_cyl(0.28, 0.38, 2.55, Color("#5C3E24"), Vector3(0, 1.28, 0), 10))
			for branch_data in [[-0.62, 2.25, 0.05, -0.58], [0.58, 2.35, 0.12, 0.65], [0.05, 2.65, -0.55, 0.22], [-0.35, 2.9, 0.35, -0.35]]:
				var branch := _cyl(0.06, 0.10, 1.05, Color("#6A4A30"), Vector3(float(branch_data[0]) * 0.5, float(branch_data[1]), float(branch_data[2])), 7)
				branch.rotation.z = float(branch_data[3]); n.add_child(branch)
			n.add_child(_sphere(1.25, Color("#2F7A35"), Vector3(0, 3.25, 0)))
			n.add_child(_sphere(0.95, Color("#3F8F3A"), Vector3(0.85, 2.95, 0.35)))
			n.add_child(_sphere(0.90, Color("#348A38"), Vector3(-0.85, 2.90, -0.25)))
			n.add_child(_sphere(0.85, Color("#4A9A42"), Vector3(0.15, 3.85, 0.15)))
			n.add_child(_sphere(0.70, Color("#45A048"), Vector3(-0.45, 3.55, 0.55)))
			n.add_child(_sphere(0.65, Color("#3B8C3A"), Vector3(0.55, 3.50, -0.45)))
		"pine_tree":
			n.add_child(_cyl(0.18, 0.28, 1.8, Color("#4A3220"), Vector3(0, 0.9, 0), 8))
			n.add_child(_cyl(0.0, 1.35, 1.5, Color("#1A5F3C"), Vector3(0, 2.15, 0), 8))
			n.add_child(_cyl(0.0, 1.15, 1.35, Color("#217550"), Vector3(0, 3.05, 0), 8))
			n.add_child(_cyl(0.0, 0.90, 1.2, Color("#2A8A60"), Vector3(0, 3.9, 0), 8))
			n.add_child(_cyl(0.0, 0.55, 0.95, Color("#349E70"), Vector3(0, 4.6, 0), 7))
			# small root flare
			n.add_child(_cyl(0.32, 0.22, 0.25, Color("#3E2A1A"), Vector3(0, 0.12, 0), 6))
		"boulder":
			var rock_main := _sphere(1.05, Color("#777E86"), Vector3(0, 0.68, 0))
			rock_main.scale = Vector3(1.0, 0.78, 0.88); rock_main.rotation = Vector3(0.08, 0.22, -0.12); n.add_child(rock_main)
			var rock_side := _sphere(0.62, Color("#92999E"), Vector3(0.78, 0.36, 0.32))
			rock_side.scale = Vector3(1.0, 0.72, 0.84); rock_side.rotation.z = 0.2; n.add_child(rock_side)
			var rock_chip := _sphere(0.48, Color("#686F78"), Vector3(-0.58, 0.28, -0.34))
			rock_chip.scale = Vector3(0.9, 0.62, 0.8); n.add_child(rock_chip)
		"iron_vein":
			n.add_child(_sphere(1.0, Color("#6E7077"), Vector3(0, 0.6, 0)))
			(n.get_child(0) as Node3D).scale = Vector3(1.0, 0.7, 0.9)
			n.add_child(_box(Vector3(0.3, 0.3, 0.3), Color("#B5643C"), Vector3(0.5, 0.9, 0.5)))
			n.add_child(_box(Vector3(0.25, 0.4, 0.25), Color("#C2724A"), Vector3(-0.4, 0.8, 0.6)))
			n.add_child(_box(Vector3(0.3, 0.25, 0.3), Color("#B5643C"), Vector3(0.0, 1.1, -0.3)))
		"berry_bush":
			n.add_child(_sphere(0.8, Color("#357A35"), Vector3(0, 0.6, 0)))
			for p in [Vector3(0.5, 0.8, 0.4), Vector3(-0.4, 0.9, 0.5), Vector3(0.1, 1.1, -0.5), Vector3(-0.6, 0.6, -0.2)]:
				n.add_child(_sphere(0.12, Color("#C8283C"), p))
		"sunpetal_patch":
			for i in 5:
				var a := float(i) / 5.0 * TAU
				var base := Vector3(cos(a) * 0.5, 0, sin(a) * 0.5)
				n.add_child(_cyl(0.03, 0.03, 0.6, Color("#3F8F3A"), base + Vector3(0, 0.3, 0), 5))
				var leaf := _sphere(0.13, Color("#4EAA4B"), base + Vector3(-0.12, 0.31, 0.02)); leaf.scale = Vector3(1.6, 0.24, 0.62); leaf.rotation.z = -0.35; n.add_child(leaf)
				n.add_child(_cyl(0.22, 0.22, 0.05, Color("#F5C518"), base + Vector3(0, 0.62, 0), 10))
		"moonbloom_plant":
			for i in 4:
				var a := float(i) / 4.0 * TAU
				var base := Vector3(cos(a) * 0.4, 0, sin(a) * 0.4)
				n.add_child(_cyl(0.03, 0.03, 0.7, Color("#3A7F6A"), base + Vector3(0, 0.35, 0), 5))
				var leaf := _sphere(0.16, Color("#4E9D76"), base + Vector3(-0.13, 0.28, 0.0)); leaf.scale = Vector3(1.7, 0.2, 0.62); leaf.rotation.z = -0.42; n.add_child(leaf)
				var bloom := _sphere(0.17, Color("#9FB8FF"), base + Vector3(0, 0.75, 0), true); bloom.scale = Vector3(1.0, 0.7, 1.0); n.add_child(bloom)
		"reed_patch":
			for i in 8:
				var a := float(i) / 8.0 * TAU
				var base := Vector3(cos(a) * 0.35, 0, sin(a) * 0.35)
				n.add_child(_cyl(0.03, 0.04, 1.3 + float(i % 3) * 0.2, Color("#9BAA4F"), base + Vector3(0, 0.7, 0), 4))
		"clay_bank":
			n.add_child(_cyl(1.0, 1.3, 0.5, Color("#B87A4A"), Vector3(0, 0.25, 0), 8))
			n.add_child(_cyl(0.6, 0.9, 0.35, Color("#C58A58"), Vector3(0, 0.65, 0), 8))
		"frost_lotus_patch":
			n.add_child(_sphere(0.22, Color("#5D9D91"), Vector3(0, 0.18, 0)))
			for i in 5:
				var a := float(i) / 5.0 * TAU
				var petal := _sphere(0.18, Color("#BDEEFF"), Vector3(cos(a) * 0.24, 0.35, sin(a) * 0.24), true)
				petal.scale = Vector3(1.0, 0.35, 1.7); n.add_child(petal)
		"glimmer_mushroom_patch":
			for i in 4:
				var a := float(i) / 4.0 * TAU
				var pos := Vector3(cos(a) * 0.28, 0, sin(a) * 0.28)
				n.add_child(_cyl(0.06, 0.09, 0.34, Color("#E6D9C6"), pos + Vector3(0, 0.17, 0), 6))
				n.add_child(_sphere(0.19, Color("#83F0C6"), pos + Vector3(0, 0.38, 0), true))
		"mossback_shell":
			n.add_child(_sphere(0.8, Color("#477B56"), Vector3(0, 0.45, 0)))
			n.add_child(_sphere(0.62, Color("#8DBB70"), Vector3(0, 0.8, 0)))
		"seaweed_patch":
			for i in 7:
				var a := float(i) / 7.0 * TAU
				var blade := _capsule(0.045, 1.0 + float(i % 3) * 0.25, Color("#347D68"), Vector3(cos(a) * 0.22, 0.48, sin(a) * 0.22))
				blade.rotation.z = cos(a) * 0.3; blade.rotation.x = sin(a) * 0.3; n.add_child(blade)
		"moss_patch":
			n.add_child(_sphere(0.42, Color("#538F55"), Vector3(0, 0.18, 0)))
			n.add_child(_sphere(0.28, Color("#79B96B"), Vector3(0.22, 0.22, 0.1), true))
		"hawk_nest":
			for i in 8:
				var a := float(i) / 8.0 * TAU
				var branch := _cyl(0.035, 0.045, 0.9, Color("#765038"), Vector3(cos(a) * 0.42, 0.12, sin(a) * 0.42), 4)
				branch.rotation.z = cos(a) * 0.5; branch.rotation.x = sin(a) * 0.5; n.add_child(branch)
			n.add_child(_sphere(0.25, Color("#D17A42"), Vector3(0, 0.22, 0)))
		"kelp_forest":
			for i in 9:
				var a := float(i) / 9.0 * TAU
				var h := 1.8 + float(i % 4) * 0.7
				var blade := _capsule(0.07, h, Color("#5E7F2A").lerp(Color("#9BB440"), float(i % 3) / 3.0), Vector3(cos(a) * 0.35, h * 0.5, sin(a) * 0.35))
				blade.rotation.z = cos(a) * 0.14; blade.rotation.x = sin(a) * 0.14; n.add_child(blade)
		"pearl_oyster":
			var lower := _sphere(0.5, Color("#B79F86"), Vector3(0, 0.18, 0)); lower.scale = Vector3(1.0, 0.45, 0.85); n.add_child(lower)
			var upper := _sphere(0.5, Color("#CDB79C"), Vector3(0, 0.4, -0.08)); upper.scale = Vector3(1.0, 0.3, 0.85); upper.rotation.x = -0.35; n.add_child(upper)
			n.add_child(_sphere(0.17, Color("#FFF6EC"), Vector3(0, 0.32, 0.12), true))
		"sunken_chest":
			n.add_child(_box(Vector3(0.95, 0.5, 0.6), Color("#5A4030"), Vector3(0, 0.25, 0)))
			var lid := _cyl(0.3, 0.3, 0.95, Color("#6E4F3A"), Vector3(0, 0.55, 0), 8); lid.rotation.z = PI * 0.5; n.add_child(lid)
			n.add_child(_box(Vector3(0.12, 0.62, 0.64), Color("#B79A4A"), Vector3(0.28, 0.3, 0)))
			n.add_child(_box(Vector3(0.12, 0.62, 0.64), Color("#B79A4A"), Vector3(-0.28, 0.3, 0)))
			n.add_child(_sphere(0.09, Color("#F2D060"), Vector3(0, 0.5, 0.32), true))
		"coral_cluster":
			for i in 5:
				var a := float(i) / 5.0 * TAU
				var base := Vector3(cos(a) * 0.4, 0.0, sin(a) * 0.4)
				n.add_child(_capsule(0.12, 0.8 + float(i % 2) * 0.4, Color("#F06A8C").lerp(Color("#FFB06A"), float(i) / 5.0), base + Vector3(0, 0.5, 0)))
		"copper_vein":
			n.add_child(_sphere(1.0, Color("#6E7077"), Vector3(0, 0.6, 0)))
			(n.get_child(0) as Node3D).scale = Vector3(1.0, 0.7, 0.9)
			for p in [Vector3(0.5, 0.9, 0.4), Vector3(-0.4, 0.8, 0.6), Vector3(0.0, 1.1, -0.3)]:
				n.add_child(_box(Vector3(0.28, 0.28, 0.28), Color("#C9763A"), p))
		"gold_vein":
			n.add_child(_sphere(1.0, Color("#5F6168"), Vector3(0, 0.6, 0)))
			(n.get_child(0) as Node3D).scale = Vector3(1.0, 0.7, 0.9)
			for p in [Vector3(0.5, 0.9, 0.4), Vector3(-0.4, 0.8, 0.6), Vector3(0.0, 1.1, -0.3)]:
				n.add_child(_box(Vector3(0.26, 0.26, 0.26), Color("#F2C230"), p))
		"crystal_node":
			n.add_child(_sphere(0.7, Color("#6E7077"), Vector3(0, 0.3, 0)))
			for i in 4:
				var a := float(i) / 4.0 * TAU
				n.add_child(_cyl(0.0, 0.18, 0.9 + float(i % 2) * 0.4, Color("#7FD8FF"), Vector3(cos(a) * 0.3, 0.9, sin(a) * 0.3), 5, true))
		"wheat_patch":
			for i in 9:
				var a := float(i) / 9.0 * TAU
				var base := Vector3(cos(a) * 0.4, 0, sin(a) * 0.4)
				n.add_child(_cyl(0.03, 0.03, 0.8, Color("#C9A93B"), base + Vector3(0, 0.4, 0), 4))
				n.add_child(_cyl(0.07, 0.05, 0.22, Color("#E5C75A"), base + Vector3(0, 0.85, 0), 5))
		"carrot_patch":
			for i in 5:
				var a := float(i) / 5.0 * TAU
				var base := Vector3(cos(a) * 0.4, 0, sin(a) * 0.4)
				n.add_child(_cyl(0.1, 0.02, 0.3, Color("#F08A24"), base + Vector3(0, 0.1, 0), 5))
				n.add_child(_cyl(0.02, 0.1, 0.3, Color("#3FA044"), base + Vector3(0, 0.4, 0), 4))
		"apple_tree":
			n.add_child(_cyl(0.25, 0.35, 2.0, Color("#6B4A2B"), Vector3(0, 1.0, 0)))
			n.add_child(_sphere(1.3, Color("#4BA043"), Vector3(0, 2.8, 0)))
			for p in [Vector3(0.7, 2.6, 0.7), Vector3(-0.8, 2.9, 0.4), Vector3(0.1, 2.3, -0.9)]:
				n.add_child(_sphere(0.14, Color("#D8302F"), p))
		"mushroom_patch":
			for i in 4:
				var a := float(i) / 4.0 * TAU
				var base := Vector3(cos(a) * 0.35, 0, sin(a) * 0.35)
				n.add_child(_cyl(0.06, 0.07, 0.3, Color("#EFE6D2"), base + Vector3(0, 0.15, 0), 5))
				n.add_child(_sphere(0.2, Color("#B5472F"), base + Vector3(0, 0.34, 0)))
		"gl_blueberry_bush":
			n.add_child(_sphere(0.55, Color("#347A42"), Vector3(0, 0.55, 0)))
			for p in [Vector3(0.35, 0.7, 0.2), Vector3(-0.3, 0.65, 0.25), Vector3(0.1, 0.9, -0.25), Vector3(-0.2, 0.4, -0.3)]:
				n.add_child(_sphere(0.11, Color("#466BD2"), p))
		"gl_honey_hive":
			n.add_child(_cyl(0.38, 0.48, 0.85, Color("#C98A36"), Vector3(0, 0.48, 0), 8))
			n.add_child(_sphere(0.37, Color("#E4B34E"), Vector3(0, 0.9, 0)))
			n.add_child(_sphere(0.075, Color("#2D241A"), Vector3(0, 0.42, -0.42)))
		"gl_cotton_patch":
			for i in 5:
				var a := float(i) / 5.0 * TAU
				var base := Vector3(cos(a) * 0.38, 0, sin(a) * 0.38)
				n.add_child(_cyl(0.025, 0.035, 0.65, Color("#4B8B43"), base + Vector3(0, 0.32, 0), 4))
				n.add_child(_sphere(0.16, Color("#F0EBDD"), base + Vector3(0, 0.68, 0)))
		"gl_copper_cluster", "gl_silver_cluster", "gl_obsidian_cluster":
			var ore_col := Color("#C87942")
			if id == "gl_silver_cluster": ore_col = Color("#D3D8E0")
			elif id == "gl_obsidian_cluster": ore_col = Color("#514B68")
			n.add_child(_sphere(0.85, Color("#62666E"), Vector3(0, 0.48, 0)))
			for p in [Vector3(0.35, 0.85, 0.25), Vector3(-0.35, 0.72, 0.3), Vector3(0.05, 0.95, -0.3)]:
				n.add_child(_cyl(0.0, 0.18, 0.5, ore_col, p, 5, true))
		"sky_ore_vein", "frost_salt_deposit", "glow_oyster", "ember_crystal_node", "star_shard_node", "storm_glass_cluster", "frostfang_ice_node", "origin_core_node":
			# regional signature materials (docs/team/OWNER_INTERCONNECTED_WORLD.md): same rock base, a distinct glowing crystal colour per island
			var sig_col := Color(str(SIGNATURE_COLORS.get(id, "#FFFFFF")))
			n.add_child(_sphere(0.8, Color("#575B63"), Vector3(0, 0.45, 0)))
			for p in [Vector3(0.35, 0.8, 0.25), Vector3(-0.35, 0.7, 0.3), Vector3(0.05, 0.95, -0.3), Vector3(-0.1, 0.65, 0.45)]:
				n.add_child(_cyl(0.0, 0.2, 0.7, sig_col, p, 6, true))
		"gl_herb_patch":
			for i in 6:
				var a := float(i) / 6.0 * TAU
				var base := Vector3(cos(a) * 0.32, 0, sin(a) * 0.32)
				var stem := _cyl(0.025, 0.035, 0.62, Color("#397E43"), base + Vector3(0, 0.31, 0), 5)
				stem.rotation.z = cos(a) * 0.18
				n.add_child(stem)
				var leaf := _sphere(0.12, Color("#92C66A"), base + Vector3(cos(a) * 0.12, 0.46, sin(a) * 0.12))
				leaf.scale = Vector3(1.0, 0.32, 1.8); leaf.rotation.y = a; n.add_child(leaf)
			var bloom := _sphere(0.11, Color("#F2D36B"), Vector3(0, 0.72, 0), true); bloom.scale = Vector3(1.0, 0.7, 1.0); n.add_child(bloom)
		"gl_ancient_tree":
			n.add_child(_cyl(0.32, 0.5, 2.8, Color("#60432D"), Vector3(0, 1.4, 0), 7))
			n.add_child(_sphere(1.45, Color("#315E3A"), Vector3(0, 3.2, 0)))
			n.add_child(_sphere(0.9, Color("#477E49"), Vector3(0.8, 2.7, 0.3)))
		"corn_patch", "soybean_patch", "sugar_cane_patch", "potato_patch":
			var leaf_col := Color("#3F9B45")
			var fruit_col := Color("#E8C34A")
			if id == "soybean_patch": fruit_col = Color("#A9C66B")
			elif id == "sugar_cane_patch": leaf_col = Color("#79B64B"); fruit_col = Color("#D8D2A4")
			elif id == "potato_patch": fruit_col = Color("#B98B55")
			for i in 7:
				var a := float(i) / 7.0 * TAU
				var base := Vector3(cos(a) * 0.38, 0, sin(a) * 0.38)
				n.add_child(_cyl(0.035, 0.05, 0.48 if id != "sugar_cane_patch" else 1.25, leaf_col, base + Vector3(0, 0.24 if id != "sugar_cane_patch" else 0.62, 0), 4))
				n.add_child(_sphere(0.12, fruit_col, base + Vector3(0, 0.42 if id != "sugar_cane_patch" else 1.2, 0)))
		"beehive":
			n.add_child(_cyl(0.42, 0.52, 0.9, Color("#B97A35"), Vector3(0, 0.55, 0), 8))
			n.add_child(_sphere(0.42, Color("#D99C43"), Vector3(0, 1.0, 0)))
			n.add_child(_sphere(0.08, Color("#30251B"), Vector3(0, 0.48, -0.48)))
		_:
			n.add_child(_box(Vector3(0.9, 0.9, 0.9), color_for(id), Vector3(0, 0.45, 0)))
	return n

# ---------------------------------------------------------------------------
# Player avatar (original stylised character)
# ---------------------------------------------------------------------------

static func _make_player(id: String, gender: String = "male", outfit_id: String = "starter") -> Node3D:
	var n := Node3D.new()
	var palette := _outfit_palette(outfit_id)
	var shirt: Color = palette.get("shirt", color_for(id, 0.55, 0.85))
	var pants: Color = palette.get("pants", Color("#4A4F6B"))
	var trim: Color = palette.get("trim", Color("#D6C18A"))
	var female := gender == "female"
	var skin := Color("#E3B08A")
	var rig := _pivot(n, "rig", Vector3.ZERO)
	var body := _pivot(rig, "body", Vector3(0, 0.95, 0))
	# Replace the old blocky mannequin with a more readable stylised adventurer silhouette.
	var torso := _capsule(0.245 if female else 0.28, 0.82, shirt, Vector3(0, 0.40, 0))
	torso.scale = Vector3(1.0, 1.0, 0.78)
	body.add_child(torso)
	body.add_child(_sphere(0.28 if female else 0.32, shirt, Vector3(0, 0.69, 0)))
	body.add_child(_box(Vector3(0.53, 0.11, 0.30), trim, Vector3(0, 0.04, -0.015)))
	var neck := _cyl(0.09, 0.105, 0.17, skin, Vector3(0, 0.83, 0), 10)
	body.add_child(neck)
	var head := _pivot(body, "head", Vector3(0, 0.88, 0))
	head.add_child(_sphere(0.205, skin, Vector3(0, 0.18, 0)))
	head.add_child(_sphere(0.17, skin, Vector3(0, 0.075, -0.045))) # jaw
	head.add_child(_sphere(0.22, Color("#5B3A1E") if not female else Color("#75452E"), Vector3(0, 0.34, 0.015)))
	# Hairline, outer ears with inner detail, readable eyes and nose (front is -Z).
	for side in [-1.0, 1.0]:
		var ear := _sphere(0.055, skin, Vector3(side * 0.205, 0.16, 0.0))
		ear.scale = Vector3(0.8, 1.25, 0.55); head.add_child(ear)
		var inner_ear := _sphere(0.022, Color("#C98278"), Vector3(side * 0.211, 0.16, -0.025))
		inner_ear.scale = Vector3(0.8, 1.2, 0.45); head.add_child(inner_ear)
	for side in [-1.0, 1.0]:
		head.add_child(_sphere(0.025, Color("#F5F2E8"), Vector3(side * 0.075, 0.20, -0.176)))
		head.add_child(_sphere(0.012, Color("#263B52"), Vector3(side * 0.075, 0.20, -0.198)))
	head.add_child(_sphere(0.028, skin.darkened(0.08), Vector3(0, 0.135, -0.19)))
	# hair locks add volume beyond the old smooth cap
	for side in [-1.0, 1.0]:
		var lock := _capsule(0.055, 0.30, Color("#5B3A1E") if not female else Color("#75452E"), Vector3(side * 0.17, 0.08, 0.06))
		lock.rotation.z = side * -0.18
		head.add_child(lock)
	if female:
		head.add_child(_capsule(0.065, 0.48, Color("#75452E"), Vector3(0, -0.10, 0.16)))
	var arm_l := _pivot(body, "arm_l", Vector3(-0.31, 0.66, 0))
	arm_l.add_child(_sphere(0.115, shirt, Vector3(0, -0.04, 0)))
	arm_l.add_child(_capsule(0.075, 0.53, shirt, Vector3(0, -0.29, 0)))
	arm_l.add_child(_sphere(0.07, skin, Vector3(0, -0.57, -0.015)))
	var arm_r := _pivot(body, "arm_r", Vector3(0.31, 0.66, 0))
	arm_r.add_child(_sphere(0.115, shirt, Vector3(0, -0.04, 0)))
	arm_r.add_child(_capsule(0.075, 0.53, shirt, Vector3(0, -0.29, 0)))
	arm_r.add_child(_sphere(0.07, skin, Vector3(0, -0.57, -0.015)))
	var leg_l := _pivot(rig, "leg_l", Vector3(-0.145 if female else -0.17, 0.94, 0))
	leg_l.add_child(_capsule(0.105, 0.76, pants, Vector3(0, -0.38, 0)))
	leg_l.add_child(_box(Vector3(0.16, 0.11, 0.25), trim.darkened(0.35), Vector3(0, -0.78, -0.045)))
	var leg_r := _pivot(rig, "leg_r", Vector3(0.145 if female else 0.17, 0.94, 0))
	leg_r.add_child(_capsule(0.105, 0.76, pants, Vector3(0, -0.38, 0)))
	leg_r.add_child(_box(Vector3(0.16, 0.11, 0.25), trim.darkened(0.35), Vector3(0, -0.78, -0.045)))
	# Starter utility belt and small shoulder guards give depth without high polygon cost.
	body.add_child(_box(Vector3(0.48, 0.09, 0.30), trim.darkened(0.12), Vector3(0, 0.13, 0)))	
	body.add_child(_box(Vector3(0.28, 0.34, 0.18), pants.darkened(0.12), Vector3(0, 0.42, 0.22)))	
	for side in [-1.0, 1.0]: body.add_child(_sphere(0.13, trim.darkened(0.08), Vector3(side * 0.31, 0.66, 0)))
	n.set_meta("parts", {"root": rig, "body": body, "head": head, "arm_l": arm_l, "arm_r": arm_r, "leg_l": leg_l, "leg_r": leg_r})
	n.set_meta("gender", "female" if female else "male")
	n.set_meta("outfit_id", outfit_id)
	return n

static func _outfit_palette(outfit_id: String) -> Dictionary:
	match outfit_id:
		"royalty": return {"shirt": Color("#641D2B"), "pants": Color("#321B20"), "trim": Color("#D9B65B")}
		"celestial_guard": return {"shirt": Color("#D9E8F4"), "pants": Color("#9BAFC3"), "trim": Color("#77C9E8")}
		"elite_ops": return {"shirt": Color("#20242B"), "pants": Color("#15191F"), "trim": Color("#69737F")}
		"cyber_chrome": return {"shirt": Color("#245B75"), "pants": Color("#182D3C"), "trim": Color("#56DDF2")}
		"desert_explorer": return {"shirt": Color("#806348"), "pants": Color("#574532"), "trim": Color("#C6A77C")}
		"urban_tech": return {"shirt": Color("#292B35"), "pants": Color("#171922"), "trim": Color("#A2A7B5")}
		"nightlife": return {"shirt": Color("#4A214F"), "pants": Color("#24152A"), "trim": Color("#D68BCF")}
		"wilderness_hunter": return {"shirt": Color("#45523A"), "pants": Color("#343B2D"), "trim": Color("#9AA36C")}
		"sports_tech": return {"shirt": Color("#63B94B"), "pants": Color("#252D35"), "trim": Color("#C7F0A2")}
		_: return {"shirt": Color("#3C7890"), "pants": Color("#35465A"), "trim": Color("#D5DDE6")}

# ---------------------------------------------------------------------------
# Creatures
# ---------------------------------------------------------------------------

static func _make_creature(id: String) -> Node3D:
	# Species-specific models first; the generic template below is only the fallback for new ids.
	var dedicated := CreatureModels.make(id)
	if dedicated != null:
		return dedicated
	if id == "reef_ray":
		return _make_ray()
	if id == "ember_drake":
		return _make_ember_drake()
	if id == "glacial_wyrm":
		return _make_glacial_wyrm()
	if id == "frost_lynx":
		return _make_frost_lynx()
	if id == "mossback_turtle":
		return _make_mossback_turtle()
	if id == "cinder_hawk":
		return _make_cinder_hawk()
	var body_col := color_for(id, 0.35, 0.7)
	var head_col := body_col.darkened(0.15)
	var s := 1.0
	match id:
		"woolpuff":
			body_col = Color("#F2EEDC")
			head_col = Color("#CDBA96")
			s = 0.9
		"tusk_boar":
			body_col = Color("#7A5230")
			head_col = Color("#5E3E24")
			s = 1.0
		"shadow_wolf":
			body_col = Color("#3B3F4A")
			head_col = Color("#2C2F38")
			s = 1.05
		"chicken":
			body_col = Color("#F4EFE6"); head_col = Color("#E5483B"); s = 0.45
		"pig":
			body_col = Color("#F0A9A0"); head_col = Color("#E2918A"); s = 0.8
		"cow":
			body_col = Color("#F2F0EA"); head_col = Color("#3A3330"); s = 1.25
		"rabbit":
			body_col = Color("#B9A58C"); head_col = Color("#A08D75"); s = 0.4
		"brown_bear":
			body_col = Color("#6A4428"); head_col = Color("#573620"); s = 1.5
		"night_slime":
			body_col = Color("#4DDB9A"); head_col = Color("#38B87E"); s = 0.7
		"rock_golem":
			body_col = Color("#7C7F86"); head_col = Color("#5F6268"); s = 1.9
		"sky_stag":
			body_col = Color("#B88A55")
			head_col = Color("#9C7040")
			s = 1.3
		"brown_horse":
			body_col = Color("#87512F"); head_col = Color("#5A3828"); s = 1.25
		"white_horse":
			body_col = Color("#E9E4D8"); head_col = Color("#BDB6A8"); s = 1.25
		"bull":
			body_col = Color("#55463D"); head_col = Color("#D8D0C5"); s = 1.5
		"grey_wolf":
			body_col = Color("#858B96"); head_col = Color("#626A75"); s = 1.05
		"gl_fox":
			body_col = Color("#C97835"); head_col = Color("#F0C18D"); s = 0.7
		"gl_turtle":
			body_col = Color("#4C8B61"); head_col = Color("#9AA66A"); s = 0.85
		"gl_deer":
			body_col = Color("#A8794B"); head_col = Color("#D5B78B"); s = 1.0
		"gl_moose":
			body_col = Color("#6B4C35"); head_col = Color("#8B684C"); s = 1.45
		"gl_owl":
			body_col = Color("#92704F"); head_col = Color("#E4D7B8"); s = 0.6
		"gl_scorpion":
			body_col = Color("#9D6239"); head_col = Color("#55352A"); s = 0.85
		"gl_crystal_golem":
			body_col = Color("#688EA9"); head_col = Color("#A5E7FF"); s = 1.7
		"gl_forest_boar":
			body_col = Color("#765038"); head_col = Color("#4B3022"); s = 1.0
		"gl_goat":
			body_col = Color("#D8D0BC"); head_col = Color("#786C5B"); s = 0.8
		"gl_swan":
			body_col = Color("#F0F0E8"); head_col = Color("#D5A94A"); s = 0.75
	var n := Node3D.new()
	var rig := _pivot(n, "rig", Vector3.ZERO)
	rig.scale = Vector3.ONE * s
	var body := _pivot(rig, "body", Vector3(0, 0.75, 0))
	var torso := _capsule(0.38, 1.1, body_col, Vector3.ZERO)
	torso.rotation = Vector3(PI * 0.5, 0, 0)
	body.add_child(torso)
	var chest_mass := _sphere(0.31, body_col.lightened(0.06), Vector3(0, -0.02, -0.3))
	chest_mass.scale = Vector3(1.0, 0.9, 0.9); body.add_child(chest_mass)
	# Shoulder and haunch masses break the generic capsule silhouette into a body shape.
	for sx in [-1.0, 1.0]:
		var shoulder := _sphere(0.22, body_col.lightened(0.04), Vector3(sx * 0.24, 0.02, -0.25))
		shoulder.scale = Vector3(0.9, 1.0, 1.0); body.add_child(shoulder)
	var hip_mass := _sphere(0.34, body_col.darkened(0.04), Vector3(0, -0.02, 0.34))
	hip_mass.scale = Vector3(1.0, 0.92, 1.0); body.add_child(hip_mass)
	for sx in [-1.0, 1.0]:
		var haunch := _sphere(0.22, body_col.darkened(0.03), Vector3(sx * 0.2, -0.08, 0.36))
		haunch.scale = Vector3(0.95, 1.0, 1.15); body.add_child(haunch)
	if id == "woolpuff":
		body.add_child(_sphere(0.5, body_col, Vector3(0, 0.1, 0.1)))
	var head := _pivot(body, "head", Vector3(0, 0.2, -0.62))
	head.add_child(_sphere(0.26, head_col, Vector3(0, 0, -0.1)))
	head.add_child(_sphere(0.05, Color("#111111"), Vector3(-0.12, 0.07, -0.3)))
	head.add_child(_sphere(0.05, Color("#111111"), Vector3(0.12, 0.07, -0.3)))
	# Muzzle, cheek and ear geometry prevents the common wildlife from reading as
	# identical spheres; all silhouettes stay deliberately low-poly for mobile.
	if id in ["pig", "tusk_boar", "gl_forest_boar"]:
		var snout := _sphere(0.14 if id == "pig" else 0.18, Color("#D98C83") if id == "pig" else head_col.lightened(0.1), Vector3(0, -0.08, -0.36))
		snout.scale = Vector3(1.0, 0.72, 0.72); head.add_child(snout)
		for sx in [-1.0, 1.0]: head.add_child(_sphere(0.045, Color("#392B2A"), Vector3(sx * 0.055, -0.08, -0.48)))
	elif id in ["rabbit", "gl_fox", "gl_owl"]:
		for sx in [-1.0, 1.0]:
			var ear := _capsule(0.055 if id == "rabbit" else 0.075, 0.38 if id == "rabbit" else 0.2, head_col, Vector3(sx * 0.16, 0.22, 0.02))
			ear.rotation.z = sx * -0.22; head.add_child(ear)
	elif id in ["chicken", "woolpuff"]:
		head.add_child(_cyl(0.0, 0.07, 0.14, Color("#E34A38"), Vector3(0, 0.22, -0.1), 5))
		if id == "chicken": head.add_child(_cyl(0.0, 0.075, 0.16, Color("#E9A72D"), Vector3(0, -0.04, -0.37), 5))
	elif id in ["cow", "bull"]:
		for sx in [-1.0, 1.0]:
			var horn := _cyl(0.0, 0.045, 0.22, Color("#E7E0C9"), Vector3(sx * 0.18, 0.2, -0.02), 5)
			horn.rotation.z = sx * -0.7; head.add_child(horn)
	match id:
		"tusk_boar":
			for sx in [-1.0, 1.0]:
				var tusk := _cyl(0.0, 0.05, 0.22, Color("#F4EFD8"), Vector3(sx * 0.12, -0.08, -0.33), 5)
				tusk.rotation = Vector3(-PI * 0.4, 0, 0)
				head.add_child(tusk)
		"shadow_wolf":
			for sx in [-1.0, 1.0]:
				head.add_child(_cyl(0.0, 0.07, 0.2, head_col, Vector3(sx * 0.14, 0.27, -0.05), 4))
				head.add_child(_sphere(0.04, Color("#FF3B3B"), Vector3(sx * 0.12, 0.07, -0.31), true))
		"sky_stag":
			for sx in [-1.0, 1.0]:
				head.add_child(_cyl(0.02, 0.03, 0.5, Color("#E8DCC0"), Vector3(sx * 0.12, 0.45, -0.05), 4))
	# Clear species silhouette: muzzle, ears, cheek fur and paw-shaped feet.
	head.add_child(_sphere(0.14, head_col.lightened(0.12), Vector3(0, -0.10, -0.30)))
	head.add_child(_sphere(0.045, Color("#17191C"), Vector3(0, -0.07, -0.43)))
	for sx in [-1.0, 1.0]:
		var ear := _sphere(0.105, head_col, Vector3(sx * 0.19, 0.20, 0.02))
		ear.scale = Vector3(0.75, 1.25, 0.65)
		head.add_child(ear)
		if id in ["shadow_wolf", "grey_wolf", "gl_fox", "rabbit", "tusk_boar"]:
			head.add_child(_sphere(0.055, Color("#E8B1A0"), Vector3(sx * 0.19, 0.20, -0.015)))
	var neck_ruff := _sphere(0.24, body_col.lightened(0.08), Vector3(0, 0.04, -0.43))
	neck_ruff.scale = Vector3(1.05, 1.1, 0.8)
	body.add_child(neck_ruff)
	var tail := _pivot(body, "tail", Vector3(0, 0.1, 0.6))
	var tail_size := 0.12
	if id in ["gl_fox", "rabbit"]: tail_size = 0.19
	tail.add_child(_sphere(tail_size, head_col.lightened(0.12), Vector3(0, 0, 0.1)))
	var parts := {"root": rig, "body": body, "head": head, "tail": tail}
	var leg_defs := {"leg_l": Vector3(-0.2, 0.55, -0.35), "leg_r": Vector3(0.2, 0.55, -0.35), "leg_bl": Vector3(-0.2, 0.55, 0.35), "leg_br": Vector3(0.2, 0.55, 0.35)}
	for ln in leg_defs:
		var leg := _pivot(rig, str(ln), leg_defs[ln] as Vector3)
		leg.add_child(_capsule(0.075, 0.58, head_col.darkened(0.08), Vector3(0, -0.28, 0)))
		leg.add_child(_sphere(0.085, head_col, Vector3(0, -0.56, -0.035)))
		# Small toes/paws and a joint bulge make feet legible on the low-poly animals.
		leg.add_child(_sphere(0.07, head_col.darkened(0.04), Vector3(0, -0.39, -0.01)))
		for toe in [-1.0, 0.0, 1.0]:
			leg.add_child(_sphere(0.026, head_col, Vector3(toe * 0.045, -0.57, -0.105)))
		parts[ln] = leg
	n.set_meta("parts", parts)
	return n


static func _make_frost_lynx() -> Node3D:
	var root := Node3D.new()
	var rig := _pivot(root, "rig", Vector3.ZERO)
	rig.scale = Vector3(1.25, 1.25, 1.25)
	var fur := Color("#B9D9E8")
	var shade := Color("#5E829B")
	var body := _pivot(rig, "body", Vector3(0, 0.72, 0))
	var torso := _sphere(0.42, fur, Vector3(0, 0, 0)); torso.scale = Vector3(0.9, 0.8, 1.45); body.add_child(torso)
	var head := _pivot(body, "head", Vector3(0, 0.22, -0.55))
	head.add_child(_sphere(0.28, fur, Vector3(0, 0, -0.12)))
	for sx in [-1.0, 1.0]:
		var ear := _cyl(0.0, 0.10, 0.32, shade, Vector3(sx * 0.18, 0.25, -0.02), 5); ear.rotation.z = sx * -0.22; head.add_child(ear)
		head.add_child(_sphere(0.045, Color("#7FF4FF"), Vector3(sx * 0.12, 0.04, -0.37), true))
	var tail := _pivot(body, "tail", Vector3(0, 0.12, 0.55)); tail.add_child(_capsule(0.10, 0.62, shade, Vector3(0, 0.05, 0.26)))
	var parts := {"root":rig,"body":body,"head":head,"tail":tail}
	var leg_defs := {"leg_l":Vector3(-0.22,0.48,-0.32),"leg_r":Vector3(0.22,0.48,-0.32),"leg_bl":Vector3(-0.22,0.48,0.32),"leg_br":Vector3(0.22,0.48,0.32)}
	for leg_name in leg_defs:
		var leg := _pivot(rig, str(leg_name), leg_defs[leg_name]); leg.add_child(_capsule(0.09,0.58,shade,Vector3(0,-0.22,0))); parts[str(leg_name)] = leg
	root.set_meta("parts", parts); return root

static func _make_mossback_turtle() -> Node3D:
	var root := Node3D.new(); var rig := _pivot(root,"rig",Vector3.ZERO); rig.scale = Vector3(1.75,1.75,1.75)
	var body := _pivot(rig,"body",Vector3(0,0.48,0))
	var shell := _sphere(0.62,Color("#477B56"),Vector3(0,0.24,0)); shell.scale = Vector3(1.0,0.72,1.18); body.add_child(shell)
	var moss := _sphere(0.48,Color("#78A86A"),Vector3(0,0.48,0)); moss.scale = Vector3(1.0,0.18,1.1); body.add_child(moss)
	var head := _pivot(body,"head",Vector3(0,0.05,-0.66)); head.add_child(_sphere(0.25,Color("#8BAE79"),Vector3(0,0,-0.18)))
	for sx in [-1.0,1.0]: head.add_child(_sphere(0.045,Color("#F2D46F"),Vector3(sx*0.12,0.07,-0.39),true))
	var parts := {"root":rig,"body":body,"head":head}
	var leg_defs := {"leg_l":Vector3(-0.42,0.26,-0.35),"leg_r":Vector3(0.42,0.26,-0.35),"leg_bl":Vector3(-0.42,0.26,0.35),"leg_br":Vector3(0.42,0.26,0.35)}
	for leg_name in leg_defs:
		var leg := _pivot(rig,str(leg_name),leg_defs[leg_name]); leg.add_child(_sphere(0.18,Color("#70936A"),Vector3.ZERO)); parts[str(leg_name)] = leg
	root.set_meta("parts",parts); return root

static func _make_cinder_hawk() -> Node3D:
	var root := Node3D.new(); var rig := _pivot(root,"rig",Vector3.ZERO); rig.scale = Vector3(1.45,1.45,1.45)
	var body := _pivot(rig,"body",Vector3(0,1.05,0)); body.add_child(_sphere(0.38,Color("#A84C2D"),Vector3.ZERO))
	var head := _pivot(body,"head",Vector3(0,0.18,-0.36)); head.add_child(_sphere(0.22,Color("#D77A3D"),Vector3(0,0,-0.12))); head.add_child(_cyl(0.0,0.12,0.3,Color("#F5C35B"),Vector3(0,-0.08,-0.34),5))
	for sx in [-1.0,1.0]:
		var wing := _pivot(body,"wing_%s" % str(sx),Vector3(sx*0.28,0.05,0)); var w := _sphere(0.34,Color("#6C3028"),Vector3(sx*0.35,0,0)); w.scale = Vector3(1.8,0.12,0.65); wing.add_child(w)
		for i in 3: wing.add_child(_cyl(0.0,0.06,0.42,Color("#E56A32"),Vector3(sx*(0.45+float(i)*0.12),-0.02,float(i)*0.14),4))
	var tail := _pivot(body,"tail",Vector3(0,0.0,0.35)); tail.add_child(_cyl(0.0,0.10,0.6,Color("#733328"),Vector3(0,0,0.28),5))
	var parts := {"root":rig,"body":body,"head":head,"tail":tail}; root.set_meta("parts",parts); return root


static func _make_glacial_wyrm() -> Node3D:
	# Original ice dragon silhouette: broad frost wings, crown horns and glowing icy plates.
	var root := Node3D.new(); var rig := _pivot(root, "rig", Vector3.ZERO); rig.scale = Vector3(2.35, 2.35, 2.35)
	var ice := Color("#76BBD6"); var deep := Color("#315F86"); var glow := Color("#BDF7FF")
	var body := _pivot(rig, "body", Vector3(0, 0.98, 0))
	var torso := _sphere(0.52, ice, Vector3.ZERO); torso.scale = Vector3(0.95, 0.85, 1.55); body.add_child(torso)
	var chest := _sphere(0.36, Color("#C8F4F2"), Vector3(0, -0.1, -0.3)); chest.scale = Vector3(0.85, 0.9, 1.0); body.add_child(chest)
	var head := _pivot(body, "head", Vector3(0, 0.26, -0.76)); head.add_child(_sphere(0.3, ice, Vector3(0, 0, -0.18)))
	for sx in [-1.0, 1.0]:
		var horn := _cyl(0.0, 0.075, 0.48, deep, Vector3(sx * 0.2, 0.28, -0.04), 5); horn.rotation.z = sx * -0.35; head.add_child(horn)
		head.add_child(_sphere(0.055, glow, Vector3(sx * 0.13, 0.08, -0.43), true))
	var wing_left: Node3D = null
	var wing_right: Node3D = null
	for sx in [-1.0, 1.0]:
		var wing := _pivot(body, "wing_%s" % str(sx), Vector3(sx * 0.35, 0.12, 0.08))
		var membrane := _sphere(0.42, deep, Vector3(sx * 0.55, 0, 0)); membrane.scale = Vector3(2.0, 0.12, 1.05); wing.add_child(membrane)
		for i in 3:
			var spar := _cyl(0.025, 0.045, 1.05, ice, Vector3(sx * (0.42 + float(i) * 0.22), 0.02, float(i) * 0.18), 5); spar.rotation.y = sx * -0.35; wing.add_child(spar)
		if sx < 0.0: wing_left = wing
		else: wing_right = wing
	var tail := _pivot(body, "tail", Vector3(0, 0.05, 0.65)); tail.add_child(_cyl(0.04, 0.16, 0.95, deep, Vector3(0, 0, 0.42), 6)); tail.add_child(_sphere(0.16, glow, Vector3(0, 0, 0.92), true))
	for i in 4: body.add_child(_cyl(0.0, 0.11, 0.32, glow, Vector3(0, 0.2, -0.25 + float(i) * 0.28), 5, true))
	var parts := {"root": rig, "body": body, "head": head, "tail": tail, "wing_l": wing_left, "wing_r": wing_right}
	root.set_meta("parts", parts); return root


static func _make_ember_drake() -> Node3D:
	# Original low-poly fantasy dragon assembled from primitive meshes; no external asset required.
	var root := Node3D.new()
	var rig := _pivot(root, "rig", Vector3.ZERO)
	rig.scale = Vector3(2.15, 2.15, 2.15)
	var ember := Color("#A94322")
	var dark := Color("#49251F")
	var glow := Color("#FFB347")
	var body := _pivot(rig, "body", Vector3(0, 0.95, 0))
	var torso := _sphere(0.52, ember, Vector3(0, 0, 0))
	torso.scale = Vector3(0.9, 0.82, 1.55)
	body.add_child(torso)
	var chest := _sphere(0.36, Color("#D97836"), Vector3(0, -0.12, -0.28))
	chest.scale = Vector3(0.85, 0.85, 1.1)
	body.add_child(chest)
	var head := _pivot(body, "head", Vector3(0, 0.25, -0.72))
	head.add_child(_sphere(0.3, ember, Vector3(0, 0, -0.18)))
	head.add_child(_sphere(0.16, dark, Vector3(0, -0.08, -0.43)))
	for side in [-1.0, 1.0]:
		head.add_child(_sphere(0.055, glow, Vector3(side * 0.19, 0.09, -0.31)))
		var horn := _cyl(0.015, 0.075, 0.42, dark, Vector3(side * 0.19, 0.3, 0.02), 5)
		horn.rotation = Vector3(0, 0, side * -0.38)
		head.add_child(horn)
		var wing := _pivot(body, "wing_%s" % str(side), Vector3(side * 0.38, 0.22, 0.05))
		var spar := _cyl(0.035, 0.018, 1.15, dark, Vector3(side * 0.43, 0.18, 0.05), 5)
		spar.rotation = Vector3(0, 0, side * -0.8)
		wing.add_child(spar)
		var membrane := _sphere(0.42, Color("#7D3028"), Vector3(side * 0.62, 0.22, 0.0))
		membrane.scale = Vector3(1.65, 0.08, 0.82)
		membrane.rotation.z = side * -0.45
		wing.add_child(membrane)
	var tail := _pivot(body, "tail", Vector3(0, 0.05, 0.72))
	var tail_mesh := _cyl(0.025, 0.16, 1.0, ember, Vector3(0, 0, 0.48), 6)
	tail_mesh.rotation.x = PI * 0.5
	tail.add_child(tail_mesh)
	tail.add_child(_cyl(0.0, 0.16, 0.28, dark, Vector3(0, 0, 1.0), 4))
	var parts := {"root": rig, "body": body, "head": head, "tail": tail}
	for side in [-1.0, 1.0]:
		var leg := _pivot(rig, "leg_%s" % str(side), Vector3(side * 0.27, 0.55, 0.34))
		leg.add_child(_cyl(0.1, 0.075, 0.55, dark, Vector3(0, -0.2, 0), 5))
		parts["leg_%s" % str(side)] = leg
	root.set_meta("parts", parts)
	return root

static func _make_ray() -> Node3D:
	var n := Node3D.new()
	var rig := _pivot(n, "rig", Vector3(0, 0.6, 0))
	var body := _pivot(rig, "body", Vector3.ZERO)
	var disc := _sphere(0.8, Color("#3F7FC4"), Vector3.ZERO)
	disc.scale = Vector3(1.3, 0.18, 1.0)
	body.add_child(disc)
	body.add_child(_sphere(0.06, Color("#111111"), Vector3(-0.2, 0.1, -0.7)))
	body.add_child(_sphere(0.06, Color("#111111"), Vector3(0.2, 0.1, -0.7)))
	var tail := _pivot(body, "tail", Vector3(0, 0, 0.8))
	var tcyl := _cyl(0.02, 0.06, 1.0, Color("#2E5F98"), Vector3(0, 0, 0.5), 5)
	tcyl.rotation = Vector3(PI * 0.5, 0, 0)
	tail.add_child(tcyl)
	n.set_meta("parts", {"root": rig, "body": body, "tail": tail})
	return n

# ---------------------------------------------------------------------------
# Structures (building ids from data/buildings.json)
# ---------------------------------------------------------------------------

static func _make_structure(id: String) -> Node3D:
	var n := Node3D.new()
	var wood := Color("#9A6B3F")
	var dark_wood := Color("#6F4A2A")
	var stone := Color("#8A8D93")
	# House tiers: floor/wall/door/roof/stairs _stone / _royal reuse the wooden shapes with a richer palette.
	for tier in ["stone", "royal"]:
		if id.ends_with("_" + tier) and id.begins_with(id.get_slice("_", 0)) and id.get_slice("_", 0) in ["floor", "wall", "door", "roof", "stairs"]:
			wood = Color("#B9BCC2") if tier == "stone" else Color("#E8D9A8")
			dark_wood = Color("#6A6D74") if tier == "stone" else Color("#B8963A")
			id = id.get_slice("_", 0) + "_wood"
	match id:
		"campfire":
			# stone ring
			for i in 8:
				var a := float(i) / 8.0 * TAU
				n.add_child(_sphere(0.13, stone, Vector3(cos(a) * 0.55, 0.08, sin(a) * 0.55)))
			# crossed logs
			n.add_child(_cyl(0.06, 0.07, 0.85, dark_wood, Vector3(0.0, 0.22, 0.0), 5))
			var log2 = _cyl(0.05, 0.06, 0.75, Color("#5A3A20"), Vector3(0.0, 0.28, 0.0), 5)
			log2.rotation = Vector3(0, PI * 0.5, 0.15)
			n.add_child(log2)
			# layered flame
			n.add_child(_cyl(0.0, 0.22, 0.55, Color("#FF6A10"), Vector3(0, 0.50, 0), 6, true))
			n.add_child(_cyl(0.0, 0.14, 0.45, Color("#FFC030"), Vector3(0, 0.62, 0), 6, true))
			n.add_child(_sphere(0.12, Color("#FFE080"), Vector3(0, 0.78, 0), true))
		"workbench":
			n.add_child(_box(Vector3(1.6, 0.15, 0.8), wood, Vector3(0, 0.95, 0)))
			for p in [Vector3(-0.7, 0.45, -0.3), Vector3(0.7, 0.45, -0.3), Vector3(-0.7, 0.45, 0.3), Vector3(0.7, 0.45, 0.3)]:
				n.add_child(_box(Vector3(0.12, 0.9, 0.12), dark_wood, p))
			n.add_child(_box(Vector3(0.3, 0.1, 0.5), Color("#B0B4BA"), Vector3(0.3, 1.07, 0)))
		"furnace":
			n.add_child(_box(Vector3(1.2, 1.2, 1.2), stone.darkened(0.15), Vector3(0, 0.6, 0)))
			n.add_child(_box(Vector3(0.5, 0.4, 0.1), Color("#FF6A1F"), Vector3(0, 0.5, -0.6)))
			n.add_child(_cyl(0.2, 0.25, 0.8, stone.darkened(0.3), Vector3(0.3, 1.6, 0.2), 6))
		"garden":
			n.add_child(_box(Vector3(2.0, 0.25, 2.0), Color("#5A3E26"), Vector3(0, 0.125, 0)))
			for ix in 3:
				for iz in 3:
					n.add_child(_sphere(0.15, Color("#4BA043"), Vector3(-0.6 + ix * 0.6, 0.35, -0.6 + iz * 0.6)))
		"well":
			n.add_child(_cyl(0.7, 0.7, 0.7, stone, Vector3(0, 0.35, 0), 8))
			n.add_child(_cyl(0.5, 0.5, 0.05, Color("#2B6FA8"), Vector3(0, 0.62, 0), 8))
			n.add_child(_box(Vector3(0.1, 1.6, 0.1), dark_wood, Vector3(-0.65, 1.1, 0)))
			n.add_child(_box(Vector3(0.1, 1.6, 0.1), dark_wood, Vector3(0.65, 1.1, 0)))
			n.add_child(_cyl(0.0, 1.0, 0.5, Color("#A0522D"), Vector3(0, 2.1, 0), 4))
		"rune_table":
			n.add_child(_box(Vector3(1.4, 0.8, 1.4), Color("#4C505A"), Vector3(0, 0.4, 0)))
			n.add_child(_box(Vector3(1.6, 0.12, 1.6), Color("#6A6F7A"), Vector3(0, 0.86, 0)))
			n.add_child(_cyl(0.32, 0.32, 0.04, Color("#9B7BFF"), Vector3(0, 0.94, 0), 6))
			n.add_child(_box(Vector3(0.12, 0.5, 0.12), Color("#9B7BFF"), Vector3(0, 1.25, 0)))
		"kitchen_range":
			n.add_child(_box(Vector3(1.6, 0.9, 1.0), Color("#5E6168"), Vector3(0, 0.45, 0)))
			n.add_child(_box(Vector3(1.6, 0.08, 1.0), Color("#2A2B30"), Vector3(0, 0.94, 0)))
			n.add_child(_cyl(0.2, 0.2, 0.06, Color("#C9484E"), Vector3(-0.35, 1.0, 0), 8))
			n.add_child(_cyl(0.2, 0.2, 0.06, Color("#C9484E"), Vector3(0.35, 1.0, 0), 8))
			n.add_child(_box(Vector3(0.3, 1.0, 0.3), Color("#686861"), Vector3(0.55, 1.5, -0.3)))
		"water_pump":
			n.add_child(_box(Vector3(0.9, 0.5, 0.9), stone, Vector3(0, 0.25, 0)))
			n.add_child(_cyl(0.18, 0.18, 1.4, Color("#6E7378"), Vector3(0, 1.2, 0), 8))
			n.add_child(_box(Vector3(0.9, 0.16, 0.16), Color("#8A8F94"), Vector3(0.4, 1.8, 0)))
			n.add_child(_cyl(0.07, 0.07, 0.8, Color("#4A9BD9"), Vector3(0.8, 1.4, 0), 6))
		"hut":
			n.add_child(_box(Vector3(3.0, 2.2, 3.0), wood, Vector3(0, 1.1, 0)))
			var roof := _cyl(0.0, 2.6, 1.4, Color("#B5533C"), Vector3(0, 2.9, 0), 4)
			roof.rotation = Vector3(0, PI * 0.25, 0)
			n.add_child(roof)
			n.add_child(_box(Vector3(0.8, 1.5, 0.1), dark_wood, Vector3(0, 0.75, -1.52)))
		"aquarium":
			var glass := StandardMaterial3D.new()
			glass.albedo_color = Color(0.48, 0.82, 0.92, 0.28)
			glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			glass.roughness = 0.12
			glass.metallic = 0.08
			glass.cull_mode = BaseMaterial3D.CULL_DISABLED
			n.add_child(_box(Vector3(1.55, 0.08, 0.82), dark_wood, Vector3(0, 0.48, 0)))
			var tank := _box(Vector3(1.42, 0.82, 0.7), Color("#74C6D9"), Vector3(0, 0.94, 0))
			tank.material_override = glass; n.add_child(tank)
			n.add_child(_box(Vector3(1.45, 0.07, 0.74), wood, Vector3(0, 1.39, 0)))
			var water := _box(Vector3(1.3, 0.42, 0.58), Color("#287FAD"), Vector3(0, 0.78, 0))
			water.material_override = _mat(Color("#3A9EC2"), true); n.add_child(water)
			for i in 4:
				var plant := _cyl(0.025, 0.04, 0.35 + float(i % 2) * 0.12, Color("#4B9A65"), Vector3(-0.48 + float(i) * 0.3, 0.83, 0.2), 5)
				n.add_child(plant)

		"storage_chest":
			n.add_child(_box(Vector3(0.9, 0.5, 0.6), wood, Vector3(0, 0.25, 0)))
			n.add_child(_box(Vector3(0.95, 0.2, 0.65), dark_wood, Vector3(0, 0.6, 0)))
			n.add_child(_box(Vector3(0.12, 0.15, 0.05), Color("#D6B84A"), Vector3(0, 0.45, -0.32)))
		"animal_pen":
			for i in 8:
				var a := float(i) / 8.0 * TAU
				var p := Vector3(cos(a) * 2.2, 0, sin(a) * 2.2)
				n.add_child(_box(Vector3(0.14, 1.0, 0.14), dark_wood, p + Vector3(0, 0.5, 0)))
				var rail := _box(Vector3(1.8, 0.08, 0.08), wood, Vector3(cos(a + TAU / 16.0) * 2.15, 0.7, sin(a + TAU / 16.0) * 2.15))
				rail.rotation = Vector3(0, -(a + TAU / 16.0) + PI * 0.5, 0)
				n.add_child(rail)
		"dock":
			n.add_child(_box(Vector3(2.0, 0.15, 5.0), wood, Vector3(0, 0.3, 0)))
			for p in [Vector3(-0.9, 0.0, -2.2), Vector3(0.9, 0.0, -2.2), Vector3(-0.9, 0.0, 2.2), Vector3(0.9, 0.0, 2.2)]:
				n.add_child(_cyl(0.1, 0.1, 1.0, dark_wood, p + Vector3(0, 0.3, 0), 5))
		"wood_foundation":
			n.add_child(_box(Vector3(4.0, 0.3, 4.0), wood, Vector3(0, 0.15, 0)))
		"wood_wall":
			n.add_child(_box(Vector3(4.0, 2.8, 0.2), wood, Vector3(0, 1.4, 0)))
		"wood_roof":
			var slab := _box(Vector3(4.2, 0.2, 4.6), Color("#B5533C"), Vector3(0, 0.0, 0))
			slab.rotation = Vector3(0.45, 0, 0)
			n.add_child(slab)
		"wood_door":
			n.add_child(_box(Vector3(1.1, 2.2, 0.12), dark_wood, Vector3(0, 1.1, 0)))
			n.add_child(_sphere(0.06, Color("#D6B84A"), Vector3(0.4, 1.1, -0.1)))
		"crop_field":
			n.add_child(_box(Vector3(3.6, 0.2, 3.6), Color("#5A3E26"), Vector3(0, 0.1, 0)))
			n.add_child(_box(Vector3(3.8, 0.1, 0.12), dark_wood, Vector3(0, 0.22, -1.85)))
			n.add_child(_box(Vector3(3.8, 0.1, 0.12), dark_wood, Vector3(0, 0.22, 1.85)))
			n.add_child(_box(Vector3(0.12, 0.1, 3.8), dark_wood, Vector3(-1.85, 0.22, 0)))
			n.add_child(_box(Vector3(0.12, 0.1, 3.8), dark_wood, Vector3(1.85, 0.22, 0)))
		"beacon":
			n.add_child(_cyl(0.9, 1.2, 0.5, stone, Vector3(0, 0.25, 0), 8))
			n.add_child(_cyl(0.45, 0.7, 3.6, stone.lightened(0.1), Vector3(0, 2.3, 0), 8))
			n.add_child(_cyl(0.8, 0.5, 0.35, stone.darkened(0.2), Vector3(0, 4.2, 0), 8))
			n.add_child(_sphere(0.45, Color("#7FE8FF"), Vector3(0, 4.7, 0)))
			n.add_child(_cyl(0.0, 0.3, 1.4, Color("#9FF0FF"), Vector3(0, 5.6, 0), 6, true))
		"hearth_cornerstone":
			n.add_child(_box(Vector3(1.6, 0.4, 1.6), stone.darkened(0.2), Vector3(0, 0.2, 0)))
			n.add_child(_box(Vector3(1.1, 1.3, 1.1), stone, Vector3(0, 1.05, 0)))
			n.add_child(_sphere(0.28, Color("#FF9A3C"), Vector3(0, 1.9, 0)))
		"anvil":
			n.add_child(_box(Vector3(0.7, 0.5, 0.7), dark_wood, Vector3(0, 0.25, 0)))
			n.add_child(_box(Vector3(1.0, 0.25, 0.5), Color("#4A4E57"), Vector3(0, 0.62, 0)))
			n.add_child(_box(Vector3(0.4, 0.2, 0.4), Color("#4A4E57"), Vector3(0.65, 0.6, 0)))
		"mill":
			n.add_child(_cyl(0.9, 1.2, 2.6, stone, Vector3(0, 1.3, 0), 8))
			n.add_child(_cyl(0.0, 1.3, 0.9, Color("#B5533C"), Vector3(0, 3.0, 0), 8))
			for i in 4:
				var blade := _box(Vector3(0.25, 2.4, 0.06), wood, Vector3(0, 2.4, -1.0))
				blade.rotation = Vector3(0, 0, float(i) * PI * 0.5)
				n.add_child(blade)
		"alchemy_table":
			n.add_child(_box(Vector3(1.4, 0.12, 0.8), dark_wood, Vector3(0, 0.9, 0)))
			for p in [Vector3(-0.6, 0.45, -0.3), Vector3(0.6, 0.45, -0.3), Vector3(-0.6, 0.45, 0.3), Vector3(0.6, 0.45, 0.3)]:
				n.add_child(_box(Vector3(0.1, 0.9, 0.1), wood, p))
			n.add_child(_sphere(0.16, Color("#6FD0FF"), Vector3(-0.3, 1.1, 0)))
			n.add_child(_sphere(0.14, Color("#C46BFF"), Vector3(0.2, 1.08, 0.1)))
		"bed":
			n.add_child(_box(Vector3(1.0, 0.3, 2.0), wood, Vector3(0, 0.25, 0)))
			n.add_child(_box(Vector3(0.9, 0.18, 1.5), Color("#D9D2C0"), Vector3(0, 0.46, 0.2)))
			n.add_child(_box(Vector3(0.6, 0.14, 0.35), Color("#F4EFE6"), Vector3(0, 0.6, -0.65)))
		"fence":
			n.add_child(_box(Vector3(0.12, 1.0, 0.12), dark_wood, Vector3(-0.7, 0.5, 0)))
			n.add_child(_box(Vector3(0.12, 1.0, 0.12), dark_wood, Vector3(0.7, 0.5, 0)))
			n.add_child(_box(Vector3(1.5, 0.08, 0.06), wood, Vector3(0, 0.8, 0)))
			n.add_child(_box(Vector3(1.5, 0.08, 0.06), wood, Vector3(0, 0.45, 0)))
		"stone_wall":
			n.add_child(_box(Vector3(4.0, 2.4, 0.5), stone, Vector3(0, 1.2, 0)))
		"sleeping_bag":
			n.add_child(_box(Vector3(0.95, 0.12, 1.8), Color("#3A6B4A"), Vector3(0, 0.08, 0)))
			n.add_child(_box(Vector3(0.85, 0.16, 1.5), Color("#4F8A5E"), Vector3(0, 0.18, 0.05)))
			n.add_child(_box(Vector3(0.55, 0.12, 0.35), Color("#D9E8D5"), Vector3(0, 0.22, -0.7)))
		"home_sign":
			n.add_child(_cyl(0.05, 0.05, 1.4, dark_wood, Vector3(0, 0.7, 0), 6))
			n.add_child(_box(Vector3(0.9, 0.55, 0.08), wood, Vector3(0, 1.35, 0)))
			n.add_child(_box(Vector3(0.7, 0.12, 0.04), Color("#E8C04A"), Vector3(0, 1.35, -0.05)))
		"floor_wood":
			n.add_child(_box(Vector3(2.0, 0.12, 2.0), wood, Vector3(0, 0.06, 0)))
		"wall_wood":
			n.add_child(_box(Vector3(2.0, 2.0, 0.15), wood, Vector3(0, 1.0, 0)))
		"door_wood":
			n.add_child(_box(Vector3(1.2, 2.0, 0.12), dark_wood, Vector3(0, 1.0, 0)))
		"roof_wood":
			n.add_child(_box(Vector3(2.4, 0.12, 2.4), Color("#A0522D"), Vector3(0, 0.2, 0)))
		"stairs_wood":
			for i in 4:
				n.add_child(_box(Vector3(1.2, 0.12, 0.4), wood, Vector3(0, 0.15 + float(i) * 0.35, -0.6 + float(i) * 0.35)))
		"dungeon_entrance":
			n.add_child(_box(Vector3(2.8, 0.3, 1.2), stone, Vector3(0, 0.15, 0)))
			n.add_child(_box(Vector3(0.5, 2.4, 0.5), stone, Vector3(-1.2, 1.2, 0)))
			n.add_child(_box(Vector3(0.5, 2.4, 0.5), stone, Vector3(1.2, 1.2, 0)))
			n.add_child(_box(Vector3(3.0, 0.4, 0.5), stone, Vector3(0, 2.5, 0)))
			n.add_child(_box(Vector3(1.4, 1.8, 0.2), Color("#1a1020"), Vector3(0, 1.0, 0.1)))
		"cave_mouth":
			var rock := Color("#6E6A66")
			var rock2 := Color("#57534F")
			n.add_child(_box(Vector3(4.6, 3.4, 1.6), rock2, Vector3(0, 1.7, -0.6)))
			n.add_child(_box(Vector3(1.5, 3.6, 1.5), rock, Vector3(-2.2, 1.8, 0.1)))
			n.add_child(_box(Vector3(1.4, 3.0, 1.4), rock, Vector3(2.2, 1.5, 0.1)))
			n.add_child(_box(Vector3(3.6, 1.1, 1.6), rock, Vector3(0, 3.5, 0.1)))
			n.add_child(_box(Vector3(1.8, 2.6, 0.3), Color("#0B0810"), Vector3(0, 1.3, 0.55)))
			n.add_child(_box(Vector3(2.6, 0.35, 1.0), Color("#4F6B3A"), Vector3(0, 4.1, 0.1)))     # moss on the lintel
			n.add_child(_box(Vector3(0.6, 0.5, 0.6), Color("#8E86C8"), Vector3(-1.5, 0.3, 1.1)))   # a glowing crystal at the foot
		"dungeon_door":
			n.add_child(_box(Vector3(0.6, 3.0, 0.6), stone, Vector3(-1.3, 1.5, 0)))
			n.add_child(_box(Vector3(0.6, 3.0, 0.6), stone, Vector3(1.3, 1.5, 0)))
			n.add_child(_box(Vector3(3.2, 0.5, 0.6), stone, Vector3(0, 3.1, 0)))
			n.add_child(_box(Vector3(2.0, 2.8, 0.3), Color("#3a2a55"), Vector3(0, 1.4, 0)))
			n.add_child(_box(Vector3(0.4, 0.4, 0.34), Color("#d8b24a"), Vector3(0, 1.4, 0)))
		"boat_hull":
			n.add_child(_box(Vector3(1.6, 0.35, 3.4), wood, Vector3(0, 0.05, 0)))
			n.add_child(_box(Vector3(1.9, 0.12, 3.0), dark_wood, Vector3(0, 0.3, 0)))
			n.add_child(_box(Vector3(0.12, 1.8, 0.12), dark_wood, Vector3(0, 1.0, -0.6)))
			n.add_child(_box(Vector3(1.1, 1.3, 0.04), Color("#E8E2CF"), Vector3(0, 1.2, -0.45)))
		"vessel_skiff", "vessel_sloop", "vessel_galleon":
			var big := 1.0 if id == "vessel_skiff" else (1.7 if id == "vessel_sloop" else 2.8)
			n.add_child(_box(Vector3(1.5 * big, 0.5 * big, 3.4 * big), wood, Vector3(0, 0.25 * big, 0)))
			n.add_child(_box(Vector3(1.7 * big, 0.12, 3.0 * big), dark_wood, Vector3(0, 0.55 * big, 0)))
			n.add_child(_box(Vector3(0.12 * big, 2.6 * big, 0.12 * big), dark_wood, Vector3(0, 1.8 * big, -0.3 * big)))
			n.add_child(_box(Vector3(1.2 * big, 1.7 * big, 0.05), Color("#E8E2CF"), Vector3(0, 2.0 * big, -0.2 * big)))
		"vessel_steam_car":
			var steel := Color("#7B8290")
			n.add_child(_box(Vector3(1.6, 0.55, 3.0), steel, Vector3(0, 0.75, 0)))
			n.add_child(_box(Vector3(1.4, 0.7, 1.2), Color("#9A6B3F"), Vector3(0, 1.3, 0.5)))
			n.add_child(_cyl(0.4, 0.4, 1.3, Color("#B5603E"), Vector3(0, 1.2, -0.9), 12))
			n.add_child(_cyl(0.12, 0.16, 0.9, Color("#33363D"), Vector3(0, 2.1, -1.1), 8))
			for wx in [-0.9, 0.9]:
				for wz in [-0.95, 0.95]:
					var wheel := _cyl(0.42, 0.42, 0.22, Color("#2B2D33"), Vector3(wx, 0.42, wz), 12)
					wheel.rotation.z = PI * 0.5
					n.add_child(wheel)
		"vessel_airship":
			var env := _sphere(1.0, Color("#C9484E"), Vector3(0, 4.6, 0))
			env.scale = Vector3(1.8, 1.5, 4.2)
			n.add_child(env)
			var gondola: PackedScene = load("res://assets/models/structures/vessel_skiff.glb") as PackedScene if ResourceLoader.exists("res://assets/models/structures/vessel_skiff.glb") else null
			if gondola != null:
				# A real boat hull as the gondola (library pirate kit), hung under the envelope.
				var hull := gondola.instantiate() as Node3D
				hull.scale = Vector3.ONE * 0.62
				hull.position = Vector3(0, 0.95, 0)
				n.add_child(hull)
			else:
				n.add_child(_box(Vector3(1.5, 0.7, 3.2), wood, Vector3(0, 1.4, 0)))
			n.add_child(_box(Vector3(2.4, 0.08, 3.6), dark_wood, Vector3(0, 1.75, 0)))   # rigging ring the ropes tie to
			n.add_child(_box(Vector3(0.1, 1.6, 1.4), Color("#8A2E34"), Vector3(0, 4.8, 4.3)))
			n.add_child(_box(Vector3(2.6, 0.1, 1.0), Color("#8A2E34"), Vector3(0, 4.6, 4.2)))
			n.add_child(_cyl(0.15, 0.15, 0.9, Color("#33363D"), Vector3(0, 1.5, 1.9), 8))
			for sx in [-0.6, 0.6]:
				for sz in [-1.2, 1.2]:
					n.add_child(_cyl(0.05, 0.05, 2.0, dark_wood, Vector3(sx, 2.8, sz), 5))   # rigging up to the envelope
		"boat_dock":
			for k in 6:
				n.add_child(_box(Vector3(1.6, 0.14, 0.5), wood, Vector3(0, 0.45, float(k) * 0.55 - 1.4)))
			for px in [-0.8, 0.8]:
				for pz in [-1.4, 0.0, 1.4]:
					n.add_child(_box(Vector3(0.16, 1.0, 0.16), dark_wood, Vector3(px, 0.2, pz)))
		"dungeon_exit":
			n.add_child(_box(Vector3(2.0, 0.2, 2.0), stone, Vector3(0, 0.1, 0)))
			n.add_child(_cyl(0.0, 0.7, 2.2, Color("#7fd6ff"), Vector3(0, 1.3, 0), 8, true))
		"boss_altar":
			n.add_child(_box(Vector3(2.5, 0.4, 2.5), stone, Vector3(0, 0.2, 0)))
			n.add_child(_cyl(0.0, 0.6, 1.5, Color("#8B1E1E"), Vector3(0, 1.2, 0), 6, true))
		"map_portal":
			n.add_child(_cyl(0.35, 0.55, 0.2, stone, Vector3(0, 0.1, 0), 10))
			n.add_child(_cyl(0.0, 0.9, 2.4, Color("#5BC0EB"), Vector3(0, 1.3, 0), 8, true))
			n.add_child(_sphere(0.35, Color("#9BE7FF"), Vector3(0, 2.5, 0), true))
		"portal_shop":
			n.add_child(_box(Vector3(2.4, 0.15, 1.6), wood, Vector3(0, 0.9, 0)))
			for p in [Vector3(-1.0, 0.45, -0.6), Vector3(1.0, 0.45, -0.6), Vector3(-1.0, 0.45, 0.6), Vector3(1.0, 0.45, 0.6)]:
				n.add_child(_box(Vector3(0.12, 0.9, 0.12), dark_wood, p))
			n.add_child(_box(Vector3(2.5, 0.08, 1.7), Color("#C4A574"), Vector3(0, 1.55, 0)))
			n.add_child(_box(Vector3(0.5, 0.6, 0.4), Color("#6B8F71"), Vector3(-0.6, 1.2, 0)))
			n.add_child(_box(Vector3(0.4, 0.5, 0.35), Color("#8B5A3C"), Vector3(0.5, 1.15, 0.1)))
			n.add_child(_cyl(0.0, 0.35, 0.8, Color("#5BC0EB"), Vector3(0, 2.0, -0.5), 6, true))
		_:
			n.add_child(_box(Vector3(1.0, 1.0, 1.0), color_for(id), Vector3(0, 0.5, 0)))
	return n

## Adds visible crop plants to a crop_field view. plots = structure["plots"], stage 1..3 by growth.
static func decorate_crop_field(view: Node3D, plots: Array, world_pos: Vector3, yaw: float) -> void:
	var old := view.get_node_or_null("Plants")
	if old != null: old.queue_free()
	var root := Node3D.new()
	root.name = "Plants"
	root.position = world_pos
	root.rotation.y = yaw
	view.add_child(root)
	var corners := [Vector3(-0.9, 0, -0.9), Vector3(0.9, 0, -0.9), Vector3(-0.9, 0, 0.9), Vector3(0.9, 0, 0.9)]
	for i in mini(plots.size(), 4):
		var plot: Dictionary = plots[i]
		if plot.is_empty(): continue
		var stage := clampi(int(plot.get("stage", 1)), 1, 3)
		var green := Color("#4BA043") if stage < 3 else Color("#D9B93A")
		for j in 5:
			var off := Vector3(float(j % 3) * 0.35 - 0.35, 0, float(j / 3) * 0.4 - 0.2)
			root.add_child(_cyl(0.03, 0.05, 0.15 + 0.25 * float(stage), green, corners[i] + off + Vector3(0, 0.3 + 0.12 * float(stage), 0), 4))
			if stage == 3: root.add_child(_sphere(0.1, Color("#F0B030"), corners[i] + off + Vector3(0, 0.75, 0)))

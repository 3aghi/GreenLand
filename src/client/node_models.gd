# STATUS: DONE
# PHASE: 6
# DEPENDS: client/plant_models.gd (blade / ellipsoid / cone helpers), client/creature_models.gd
# SPEC: Dedicated procedural models for the crop and mineral resource nodes that used to fall back to the generic
#   placeholder blob: corn, soybean, sugar cane, potato, meteor fragment, event chest, copper/silver/obsidian
#   clusters, sky ore, frost salt, glow oyster, ember/star/storm/frostfang/origin crystal nodes.
# API:
#   static func make(id: String) -> Node3D   # null when the id has no dedicated model
class_name NodeModels
extends RefCounted

const IDS := ["corn_patch", "soybean_patch", "sugar_cane_patch", "potato_patch", "meteor_fragment", "event_chest", "gl_copper_cluster",
	"gl_silver_cluster", "gl_obsidian_cluster", "sky_ore_vein", "frost_salt_deposit", "glow_oyster", "ember_crystal_node", "star_shard_node",
	"storm_glass_cluster", "frostfang_ice_node", "origin_core_node",
	"snow_pine_tree", "charred_tree", "snow_boulder", "ruined_cache", "abandoned_pack", "rune_stone", "whisper_resin_node", "amber_gourd_patch", "pearl_reed_patch", "glacier_moss_patch", "sand_rose_patch", "cinder_bloom_patch", "prism_geode_node", "ghost_cap_patch"]

static func make(id: String) -> Node3D:
	if not (id in IDS): return null
	var n := Node3D.new()
	match id:
		"corn_patch": _corn(n)
		"soybean_patch": _soy(n)
		"sugar_cane_patch": _cane(n)
		"potato_patch": _potato(n)
		"meteor_fragment": _meteor(n)
		"event_chest": _chest(n)
		"gl_copper_cluster": _ore(n, id, Color("#6E6258"), Color("#D9803A"), 0.0, 7)
		"gl_silver_cluster": _ore(n, id, Color("#6A6F78"), Color("#DDE6F2"), 0.1, 7)
		"gl_obsidian_cluster": _ore(n, id, Color("#1B1824"), Color("#3A2F5C"), 0.6, 6)
		"sky_ore_vein": _ore(n, id, Color("#8DA2B8"), Color("#8FE8FF"), 1.0, 8)
		"snow_pine_tree": _snow_pine(n)
		"charred_tree": _charred(n)
		"snow_boulder": _snow_boulder(n)
		"ruined_cache": _old_chest(n)
		"abandoned_pack": _pack(n)
		"rune_stone": _ore(n, id, Color("#6A6E78"), Color("#6FE3FF"), 0.8, 1)
		"whisper_resin_node": _ore(n, id, Color("#5C3E24"), Color("#E0A030"), 0.3, 5)
		"prism_geode_node": _ore(n, id, Color("#5E5A78"), Color("#B8A8FF"), 0.9, 8)
		"amber_gourd_patch": _patch(n, id, Color("#3F8F3A"), Color("#6DC454"), Color("#E8892B"), 4, 0.4, true)
		"pearl_reed_patch": _patch(n, id, Color("#2E7C68"), Color("#7FD1B5"), Color("#F6F2EA"), 5, 0.9, false)
		"glacier_moss_patch": _patch(n, id, Color("#6FA7A3"), Color("#C8F0EC"), Color("#E6FBFF"), 7, 0.25, false)
		"sand_rose_patch": _patch(n, id, Color("#C9A35E"), Color("#E8CD8F"), Color("#E9A9A0"), 5, 0.35, false)
		"cinder_bloom_patch": _patch(n, id, Color("#4A3A34"), Color("#8A5A44"), Color("#FF6A2E"), 4, 0.7, false, 1.0)
		"ghost_cap_patch": _patch(n, id, Color("#8D93A0"), Color("#C9CEDA"), Color("#EEF0F8"), 6, 0.3, true, 0.5)
		"frost_salt_deposit": _ore(n, id, Color("#C9D6DE"), Color("#F2FAFF"), 0.15, 9)
		"glow_oyster":
			_oyster(n)
			n.scale = Vector3(1.8, 1.8, 1.8)
		"ember_crystal_node": _ore(n, id, Color("#2A1A16"), Color("#FF5A2A"), 1.3, 7)
		"star_shard_node": _ore(n, id, Color("#2A2740"), Color("#FFD866"), 1.2, 6)
		"storm_glass_cluster": _ore(n, id, Color("#4B5360"), Color("#9FB4E8"), 0.8, 7)
		"frostfang_ice_node": _ore(n, id, Color("#9DB8C8"), Color("#BFEFFF"), 0.5, 8)
		"origin_core_node": _core(n)
	return n

static func _e(p: Node3D, r: Vector3, c: Color, pos: Vector3, rot := Vector3.ZERO, glow := 0.0) -> MeshInstance3D:
	return PlantModels._e(p, r, c, pos, rot, glow)

static func _c(p: Node3D, rb: float, h: float, c: Color, pos: Vector3, rot := Vector3.ZERO, rt := 0.0, segs := 8, glow := 0.0) -> MeshInstance3D:
	return PlantModels._c(p, rb, h, c, pos, rot, rt, segs, glow)

static func _rock(n: Node3D, col: Color, r: float, seed_text: String) -> void:
	var rg := PlantModels._rng(seed_text + "rock")
	_e(n, Vector3(r, r * 0.55, r * 0.9), col, Vector3(0, r * 0.4, 0))
	for i in 3:
		var a := rg.randf() * TAU
		_e(n, Vector3(r * 0.5, r * 0.32, r * 0.45), col.lightened(0.06 * float(i)), Vector3(cos(a) * r * 0.7, r * 0.2, sin(a) * r * 0.7), Vector3(0, a, 0))

## Rock base with crystal / ore spikes growing out of it.
static func _ore(n: Node3D, id: String, rock: Color, ore: Color, glow: float, spikes: int) -> void:
	var rg := PlantModels._rng(id)
	_rock(n, rock, 0.75, id)
	for i in spikes:
		var a := float(i) * 2.399 + rg.randf() * 0.4
		var d := 0.12 + rg.randf() * 0.5
		var h := 0.45 + rg.randf() * 0.7
		var lean := (rg.randf() - 0.5) * 0.7
		var pos := Vector3(cos(a) * d, 0.4, sin(a) * d)
		var tilt := Vector3(lean * cos(a + 1.57), 0, lean * sin(a + 1.57))
		_c(n, 0.1 + rg.randf() * 0.07, h, ore, pos + Vector3(0, h * 0.5, 0), tilt, 0.0, 5 if i % 2 == 0 else 6, glow)
	if id in ["gl_copper_cluster", "gl_silver_cluster"]:
		for i in 4:                                              # nuggets in the rock face
			var a2 := rg.randf() * TAU
			_e(n, Vector3(0.1, 0.08, 0.1), ore, Vector3(cos(a2) * 0.68, 0.3 + rg.randf() * 0.25, sin(a2) * 0.68), Vector3.ZERO, glow)
	if id == "frost_salt_deposit":
		_e(n, Vector3(0.95, 0.04, 0.95), Color("#E8F2F6"), Vector3(0, 0.03, 0))

static func _corn(n: Node3D) -> void:
	var r := PlantModels._rng("corn")
	for i in 6:
		var a := float(i) * 2.399
		var d := 0.12 + r.randf() * 0.42
		var h := 1.5 + r.randf() * 0.5
		var base := Vector3(cos(a) * d, 0, sin(a) * d)
		_c(n, 0.035, h, Color("#5F9A3C"), base + Vector3(0, h * 0.5, 0), Vector3.ZERO, 0.025, 5)
		for l in 4:
			PlantModels.blade(n, 0.5, 0.07, 0.7, Color("#3F8A30"), Color("#8CC94F"), base + Vector3(0, 0.4 + float(l) * 0.3, 0), a + float(l) * 1.9, 0.8, 0.0, 0.2, 5, 0.4)
		_e(n, Vector3(0.05, 0.16, 0.05), Color("#F0CB44"), base + Vector3(0.05, h * 0.62, 0), Vector3(0, 0, -0.3))
		_e(n, Vector3(0.025, 0.1, 0.025), Color("#7FB04A"), base + Vector3(0.07, h * 0.66, 0), Vector3(0, 0, -0.3))

static func _soy(n: Node3D) -> void:
	var r := PlantModels._rng("soy")
	_e(n, Vector3(0.6, 0.05, 0.6), Color("#4C3320"), Vector3(0, 0.03, 0))
	for i in 12:
		var a := float(i) * 2.399
		var d := 0.08 + r.randf() * 0.45
		PlantModels.blade(n, 0.45 + r.randf() * 0.15, 0.2, 0.5, Color("#3C7A2C"), Color("#79B843"), Vector3(cos(a) * d, 0.02, sin(a) * d), a, 0.3 + r.randf() * 0.5, 0.0, 0.2, 4, 0.5)
		if i % 2 == 0: _e(n, Vector3(0.025, 0.07, 0.025), Color("#C2B35A"), Vector3(cos(a) * d * 0.8, 0.28 + r.randf() * 0.12, sin(a) * d * 0.8), Vector3(0, 0, 0.5))

static func _cane(n: Node3D) -> void:
	var r := PlantModels._rng("cane")
	for i in 7:
		var a := float(i) * 2.399
		var d := 0.08 + r.randf() * 0.35
		var h := 1.3 + r.randf() * 0.6
		var base := Vector3(cos(a) * d, 0, sin(a) * d)
		var segs := 4
		for s in segs:
			var col := Color("#8BB04A") if s % 2 == 0 else Color("#A7C860")
			_c(n, 0.045, h / float(segs), col, base + Vector3(0, h / float(segs) * (float(s) + 0.5), 0), Vector3.ZERO, 0.043, 6)
		for l in 5:
			PlantModels.blade(n, 0.75, 0.12, 0.9, Color("#4C8B34"), Color("#9AD05B"), base + Vector3(0, h - 0.05, 0), a + float(l) * 1.3, 0.8, 0.0, 0.2, 5, 0.35)

static func _potato(n: Node3D) -> void:
	var r := PlantModels._rng("potato")
	_e(n, Vector3(0.6, 0.12, 0.6), Color("#5B3A22"), Vector3(0, 0.06, 0))
	for i in 9:
		var a := float(i) * 2.399
		var d := 0.05 + r.randf() * 0.3
		PlantModels.blade(n, 0.4, 0.2, 0.6, Color("#2F6F2A"), Color("#6DB84A"), Vector3(cos(a) * d, 0.1, sin(a) * d), a, 0.5 + r.randf() * 0.4, 0.0, 0.1, 4, 0.5)
	for k in 3:
		var a2 := float(k) * 2.1 + 0.5
		_e(n, Vector3(0.11, 0.08, 0.09), Color("#C9A56B"), Vector3(cos(a2) * 0.38, 0.1, sin(a2) * 0.38), Vector3(0, a2, 0))

static func _meteor(n: Node3D) -> void:
	_e(n, Vector3(1.0, 0.1, 1.0), Color("#1C1512"), Vector3(0, 0.04, 0))             # scorched ground
	_e(n, Vector3(0.7, 0.5, 0.62), Color("#2A2522"), Vector3(0, 0.35, 0), Vector3(0.1, 0.4, 0.2))
	_e(n, Vector3(0.4, 0.3, 0.35), Color("#37302C"), Vector3(0.45, 0.2, 0.2), Vector3(0, 1.0, 0))
	for i in 5:                                                                        # glowing cracks
		var a := float(i) * 1.26
		_e(n, Vector3(0.03, 0.2, 0.03), Color("#FF7A2A"), Vector3(cos(a) * 0.42, 0.45, sin(a) * 0.38), Vector3(0.4, a, 0.5), 1.4)

static func _chest(n: Node3D) -> void:
	_e(n, Vector3(0.55, 0.28, 0.38), Color("#4A3A62"), Vector3(0, 0.28, 0))
	_c(n, 0.38, 0.9, Color("#5A4878"), Vector3(0, 0.56, 0), Vector3(0, 0, PI * 0.5), 0.38, 10)
	for sx in [-0.3, 0.3]:
		_e(n, Vector3(0.06, 0.36, 0.4), Color("#E6C35A"), Vector3(sx, 0.38, 0), Vector3.ZERO, 0.4)
	_e(n, Vector3(0.09, 0.09, 0.05), Color("#FFE680"), Vector3(0, 0.46, 0.38), Vector3.ZERO, 1.0)
	_e(n, Vector3(0.9, 0.03, 0.9), Color("#8E6BFF"), Vector3(0, 0.02, 0), Vector3.ZERO, 0.8)       # magical glow ring on the floor

static func _oyster(n: Node3D) -> void:
	_e(n, Vector3(0.45, 0.14, 0.38), Color("#8A7C70"), Vector3(0, 0.12, 0))
	_e(n, Vector3(0.45, 0.1, 0.38), Color("#A59586"), Vector3(0, 0.34, -0.12), Vector3(-0.9, 0, 0))
	_e(n, Vector3(0.14, 0.14, 0.14), Color("#7FF0FF"), Vector3(0, 0.26, 0.02), Vector3.ZERO, 1.6)
	for i in 3:
		_e(n, Vector3(0.05, 0.05, 0.05), Color("#CFFFFF"), Vector3(float(i - 1) * 0.12, 0.2, 0.18), Vector3.ZERO, 1.2)

static func _core(n: Node3D) -> void:
	_rock(n, Color("#26232E"), 0.9, "origin")
	_e(n, Vector3(0.38, 0.38, 0.38), Color("#C8A2FF"), Vector3(0, 1.15, 0), Vector3.ZERO, 2.0)
	for i in 6:
		var a := float(i) / 6.0 * TAU
		_e(n, Vector3(0.05, 0.05, 0.05), Color("#FFFFFF"), Vector3(cos(a) * 0.62, 1.15 + sin(a * 2.0) * 0.12, sin(a) * 0.62), Vector3.ZERO, 1.8)
	_c(n, 0.55, 0.05, Color("#7B5FD6"), Vector3(0, 1.15, 0), Vector3(0.35, 0, 0.2), 0.55, 20, 0.8)


## Small flowering/fruiting patch: a few leaf blades and `count` heads (round fruit when `round_heads`, petal tufts otherwise) at height `h`.
static func _patch(n: Node3D, id: String, leaf_a: Color, leaf_b: Color, head: Color, count: int, h: float, round_heads: bool, glow: float = 0.0) -> void:
	var rg := PlantModels._rng(id)
	for i in 8:
		PlantModels.blade(n, 0.45 + rg.randf() * 0.25, 0.16, 0.7, leaf_a, leaf_b, Vector3(cos(float(i)) * 0.18, 0.0, sin(float(i)) * 0.18), float(i) * 0.8, 0.8, 0.0, 0.2, 5, 0.5)
	for i in count:
		var a := float(i) * 2.399 + rg.randf() * 0.3
		var d := 0.12 + rg.randf() * 0.4
		var p := Vector3(cos(a) * d, 0.0, sin(a) * d)
		var hh := h * (0.7 + rg.randf() * 0.6)
		if round_heads:
			PlantModels._e(n, Vector3(0.11, 0.1, 0.11), head, p + Vector3(0, 0.1, 0), Vector3.ZERO, glow)
		else:
			PlantModels._c(n, 0.015, hh, leaf_a, p + Vector3(0, hh * 0.5, 0), Vector3.ZERO, 0.012, 5)
			PlantModels._e(n, Vector3(0.07, 0.05, 0.07), head, p + Vector3(0, hh, 0), Vector3.ZERO, glow)


## A weathered wooden chest with iron bands, half buried, flanked by two broken pillar stumps.
static func _old_chest(n: Node3D) -> void:
	_e(n, Vector3(0.5, 0.24, 0.34), Color("#6B4A2E"), Vector3(0, 0.22, 0))
	_c(n, 0.34, 0.8, Color("#7A5535"), Vector3(0, 0.44, 0), Vector3(0, 0, PI * 0.5), 0.34, 10)
	for sx in [-0.28, 0.28]:
		_e(n, Vector3(0.05, 0.32, 0.36), Color("#3F4147"), Vector3(sx, 0.32, 0))
	_e(n, Vector3(0.07, 0.08, 0.04), Color("#B8B4A8"), Vector3(0, 0.38, 0.34))
	_e(n, Vector3(0.6, 0.12, 0.45), Color("#4F6B3A"), Vector3(0.05, 0.08, 0.05))          # moss
	for side in [-1.0, 1.0]:
		_c(n, 0.2, 0.55 if side < 0.0 else 0.3, Color("#8A867A"), Vector3(side * 0.95, 0.25, -0.2), Vector3.ZERO, 0.17, 8)

## A dropped traveller's sack with a bedroll strapped on top.
static func _pack(n: Node3D) -> void:
	_e(n, Vector3(0.32, 0.36, 0.26), Color("#8A6A42"), Vector3(0, 0.34, 0))
	_e(n, Vector3(0.22, 0.12, 0.2), Color("#9C7C50"), Vector3(0, 0.66, 0))
	_c(n, 0.1, 0.55, Color("#9A4A3A"), Vector3(0, 0.55, 0.22), Vector3(0, 0, PI * 0.5), 0.1, 8)
	_e(n, Vector3(0.05, 0.05, 0.03), Color("#D8C890"), Vector3(0.0, 0.42, 0.26))


## Pine dusted with snow: dark cold-green tiers, each topped with a white cap, snow banked at the foot.
static func _snow_pine(n: Node3D) -> void:
	_c(n, 0.28, 1.8, Color("#4A3A30"), Vector3(0, 0.9, 0), Vector3.ZERO, 0.18, 8)
	var tiers := [[1.35, 1.5, 2.15], [1.15, 1.35, 3.05], [0.9, 1.2, 3.9], [0.55, 0.95, 4.6]]
	for t in tiers:
		_c(n, float(t[0]), float(t[1]), Color("#2C5A4E"), Vector3(0, float(t[2]), 0), Vector3.ZERO, 0.0, 8)
		_c(n, float(t[0]) * 0.8, float(t[1]) * 0.55, Color("#F2F7FA"), Vector3(0, float(t[2]) + float(t[1]) * 0.24, 0), Vector3.ZERO, 0.0, 8)
	_e(n, Vector3(0.7, 0.18, 0.7), Color("#F2F7FA"), Vector3(0, 0.1, 0))

## Burnt, leafless trunk with snapped limbs for ash and lava country.
static func _charred(n: Node3D) -> void:
	_c(n, 0.3, 2.9, Color("#26211F"), Vector3(0, 1.45, 0), Vector3.ZERO, 0.14, 8)
	_c(n, 0.1, 1.2, Color("#2E2724"), Vector3(0.4, 2.3, 0.0), Vector3(0, 0, -0.9), 0.04, 6)
	_c(n, 0.08, 0.9, Color("#2E2724"), Vector3(-0.35, 2.55, 0.1), Vector3(0, 0, 0.8), 0.03, 6)
	_c(n, 0.06, 0.6, Color("#2E2724"), Vector3(0.05, 3.0, -0.25), Vector3(0.6, 0, 0.1), 0.02, 6)
	_e(n, Vector3(0.55, 0.12, 0.55), Color("#4A4542"), Vector3(0, 0.06, 0))
	_e(n, Vector3(0.12, 0.18, 0.12), Color("#E2552A"), Vector3(0.05, 0.9, 0.28), Vector3.ZERO, 0.8)       # a last ember in the bark

## Grey boulder under a cap of snow.
static func _snow_boulder(n: Node3D) -> void:
	_e(n, Vector3(1.05, 0.8, 0.92), Color("#737C86"), Vector3(0, 0.62, 0), Vector3(0.08, 0.22, -0.12))
	_e(n, Vector3(0.62, 0.45, 0.55), Color("#8C949C"), Vector3(0.78, 0.34, 0.32))
	_e(n, Vector3(0.85, 0.28, 0.75), Color("#F2F7FA"), Vector3(0, 1.25, 0), Vector3(0.08, 0.22, -0.12))
	_e(n, Vector3(0.45, 0.16, 0.4), Color("#F2F7FA"), Vector3(0.78, 0.72, 0.32))

# STATUS: DONE
# PHASE: 9
# DEPENDS: ui/item_icon_shapes.gd, client/placeholder_factory.gd
# SPEC: One dedicated multi-colour icon per creature (pet list, codex). A silhouette family chosen from the creature id
#   (quadruped, horned, bird, fish, ray, wyrm, turtle, humanoid, slime, scorpion, hound, chimera) tinted with the creature's own
#   colour; "_maiden" variants carry a ribbon. UiIcons.draw understands the kind string "creature:<id>".
class_name CreatureIcons
extends RefCounted

const S := preload("res://src/ui/item_icon_shapes.gd")

static func family(id: String) -> String:
	var base := id.trim_suffix("_maiden")
	if base == "pet": return "quad"
	for k in [["clownfish", "fish"], ["tang", "fish"], ["butterfly_fish", "fish"], ["ray", "ray"], ["chicken", "bird"], ["hawk", "bird"],
			["drake", "wyrm"], ["wyrm", "wyrm"], ["turtle", "turtle"], ["imp", "humanoid"], ["skeleton", "humanoid"], ["golem", "humanoid"],
			["valkyrie", "humanoid"], ["slime", "slime"], ["scorpion", "scorpion"], ["hound", "hound"], ["chimera", "chimera"], ["pirate", "humanoid"],
			["cow", "horned"], ["bull", "horned"], ["stag", "horned"], ["sheep", "wool"], ["woolpuff", "wool"], ["boar", "tusk"], ["pig", "tusk"],
			["horse", "horse"], ["rabbit", "rabbit"], ["lynx", "cat"], ["wolf", "hound"], ["bear", "quad"],
			["fox", "hound"], ["deer", "horned"], ["moose", "horned"], ["goat", "horned"], ["owl", "bird"], ["swan", "bird"], ["dolphin", "fish"],
			["octopus", "slime"], ["serpent", "wyrm"], ["kraken", "slime"], ["otter", "cat"], ["revenant", "humanoid"], ["sentry", "humanoid"],
			["warden", "humanoid"], ["colossus", "humanoid"], ["keeper", "humanoid"], ["sentinel", "humanoid"]]:
		if base.contains(k[0]): return k[1]
	return "quad"

static func has_icon(id: String) -> bool:
	return id != ""

static func colours(id: String) -> Array:
	var base := id.trim_suffix("_maiden")
	var main := _tint(base)
	return [main, main.darkened(0.35), main.lightened(0.4)]

static func _tint(base: String) -> Color:
	for p in [["black_alpha", Color("#2E2E36")], ["black", Color("#3A3A44")], ["brown_alpha", Color("#6B4A2B")], ["brown", Color("#8A5E34")], ["white", Color("#ECECE6")],
			["grey", Color("#8E949B")], ["shadow", Color("#43385E")], ["ember", Color("#E2562B")], ["frost", Color("#9EDCF0")], ["glacial", Color("#8CC9EE")],
			["cinder", Color("#C4552A")], ["mossback", Color("#5E8F4A")], ["lava", Color("#D8461E")], ["skeleton", Color("#E4E0D2")], ["golem", Color("#8A857A")],
			["clownfish", Color("#F2802B")], ["blue_tang", Color("#2F7BE0")], ["butterfly_fish", Color("#F4D03F")], ["night_slime", Color("#5A3E9A")],
			["woolpuff", Color("#F2EFE6")], ["sheep", Color("#F0EDE4")], ["pig", Color("#F0A6B4")], ["chicken", Color("#F5F1E8")], ["cow", Color("#EFEFEF")],
			["boar", Color("#7B5A3C")], ["stag", Color("#B58B5A")], ["deer", Color("#B58B5A")], ["moose", Color("#6E5238")], ["goat", Color("#D9D2C0")], ["horse", Color("#A06B3C")],
			["bull", Color("#6B3F2A")], ["rabbit", Color("#CDBBA4")], ["fox", Color("#E0792C")], ["owl", Color("#9C7A52")], ["swan", Color("#F4F4F8")], ["otter", Color("#7A5A44")],
			["dolphin", Color("#7FA6C8")], ["octopus", Color("#C0457A")], ["serpent", Color("#2F9C8C")], ["kraken", Color("#5A2E7A")], ["turtle", Color("#5E8F4A")],
			["scorpion", Color("#C9A24A")], ["crystal", Color("#8AD8F0")], ["revenant", Color("#A8D8F0")], ["sentinel", Color("#D8B04A")], ["warden", Color("#6AA8D8")],
			["keeper", Color("#B58AE0")], ["bear", Color("#7A4E2E")], ["lynx", Color("#C8D0D8")]]:
		if base.contains(p[0]): return p[1]
	return PlaceholderFactory.color_for(base, 0.45, 0.85)

static func draw(ci: CanvasItem, id: String, centre: Vector2, half: float, al: float = 1.0) -> void:
	ci.draw_set_transform(centre, 0.0, Vector2.ONE * half)
	var col := colours(id)
	var a: Color = col[0]; var b: Color = col[1]; var c: Color = col[2]
	var f := family(id)
	if id.begins_with("alpha") or id.contains("alpha"): c = Color("#F2C94C")
	match f:
		"fish": _fish(ci, a, b, c, al, id)
		"ray": _ray(ci, a, b, c, al)
		"bird": _bird(ci, a, b, c, al, id)
		"wyrm": _wyrm(ci, a, b, c, al)
		"turtle": _turtle(ci, a, b, c, al)
		"humanoid": _humanoid(ci, a, b, c, al, id)
		"slime": _slime(ci, a, b, c, al)
		"scorpion": _scorpion(ci, a, b, c, al)
		"chimera": _chimera(ci, a, b, c, al, id)
		_: _quad(ci, a, b, c, al, f)
	if id.ends_with("_maiden"):
		S._poly(ci, [Vector2(0.45, -0.85), Vector2(0.8, -0.95), Vector2(0.62, -0.62)], Color("#FF7AB6"), al)
		S._poly(ci, [Vector2(0.45, -0.85), Vector2(0.1, -0.95), Vector2(0.28, -0.62)], Color("#FF7AB6"), al)
		S._circ(ci, Vector2(0.45, -0.82), 0.09, Color("#FFD1E6"), al)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

static func _quad(ci, a, b, c, al, f: String) -> void:
	for x in [-0.45, -0.2, 0.25, 0.5]: S._rect(ci, Rect2(x - 0.07, 0.25, 0.14, 0.5), b, al)
	S._poly(ci, S._ell(Vector2(-0.05, 0.1), 0.62, 0.38), a, al)
	var wool := f == "wool"
	if wool:
		for p in [Vector2(-0.4, -0.05), Vector2(-0.05, -0.15), Vector2(0.3, -0.05), Vector2(-0.2, 0.25), Vector2(0.15, 0.25)]: S._circ(ci, p, 0.24, c, al)
	S._poly(ci, S._ell(Vector2(0.6, -0.12), 0.27, 0.24), b if wool else a, al)
	S._circ(ci, Vector2(0.68, -0.17), 0.05, Color.BLACK, al, false)
	match f:
		"horned":
			S._ln(ci, Vector2(0.52, -0.3), Vector2(0.42, -0.62), c, 0.08, al, true); S._ln(ci, Vector2(0.72, -0.3), Vector2(0.82, -0.62), c, 0.08, al, true)
			S._circ(ci, Vector2(0.78, -0.02), 0.07, b, al, false)
		"tusk": S._poly(ci, [Vector2(0.78, -0.02), Vector2(0.98, -0.2), Vector2(0.88, 0.05)], c, al); S._poly(ci, S._ell(Vector2(-0.68, 0.05), 0.07, 0.07), b, al)
		"horse":
			S._poly(ci, [Vector2(0.4, -0.3), Vector2(0.55, -0.55), Vector2(0.65, -0.3)], b, al)
			S._ln(ci, Vector2(0.38, -0.3), Vector2(0.15, -0.05), c, 0.12, al); S._ln(ci, Vector2(-0.65, 0.05), Vector2(-0.85, 0.4), c, 0.1, al)
		"rabbit":
			S._poly(ci, S._ell(Vector2(0.52, -0.52), 0.07, 0.24), a, al); S._poly(ci, S._ell(Vector2(0.7, -0.5), 0.07, 0.24), a, al); S._circ(ci, Vector2(-0.68, 0.05), 0.14, c, al)
		"cat":
			S._poly(ci, [Vector2(0.45, -0.3), Vector2(0.5, -0.55), Vector2(0.62, -0.32)], b, al); S._poly(ci, [Vector2(0.66, -0.3), Vector2(0.78, -0.55), Vector2(0.8, -0.28)], b, al)
			S._ln(ci, Vector2(-0.65, 0.0), Vector2(-0.95, -0.35), a, 0.1, al, true)
		"hound":
			S._poly(ci, [Vector2(0.47, -0.3), Vector2(0.52, -0.58), Vector2(0.64, -0.32)], b, al); S._poly(ci, [Vector2(0.66, -0.3), Vector2(0.78, -0.56), Vector2(0.8, -0.28)], b, al)
			S._poly(ci, [Vector2(0.8, -0.12), Vector2(1.0, -0.06), Vector2(0.8, 0.02)], c, al); S._ln(ci, Vector2(-0.65, 0.0), Vector2(-0.9, 0.3), a, 0.1, al, true)
		_:
			S._circ(ci, Vector2(0.5, -0.33), 0.08, b, al); S._circ(ci, Vector2(0.74, -0.33), 0.08, b, al)

static func _fish(ci, a, b, c, al, id: String) -> void:
	S._poly(ci, [Vector2(-0.5, 0.0), Vector2(-0.95, -0.4), Vector2(-0.95, 0.4)], b, al)
	S._poly(ci, S._ell(Vector2(0.0, 0.0), 0.62, 0.4), a, al)
	S._poly(ci, [Vector2(-0.1, -0.35), Vector2(0.1, -0.7), Vector2(0.3, -0.33)], b, al)
	if id.contains("clown"):
		for x in [-0.15, 0.25]: S._rect(ci, Rect2(x, -0.36, 0.14, 0.72), Color.WHITE, al, false)
	elif id.contains("tang"): S._ln(ci, Vector2(-0.4, 0.05), Vector2(0.4, -0.15), Color("#F4D03F"), 0.1, al)
	else:
		for x in [-0.3, 0.0, 0.3]: S._ln(ci, Vector2(x, -0.3), Vector2(x, 0.3), c, 0.07, al)
	S._circ(ci, Vector2(0.38, -0.08), 0.07, Color.WHITE, al); S._circ(ci, Vector2(0.4, -0.08), 0.035, Color.BLACK, al, false)

static func _ray(ci, a, b, c, al) -> void:
	S._poly(ci, [Vector2(0, -0.55), Vector2(0.95, 0.05), Vector2(0.0, 0.45), Vector2(-0.95, 0.05)], a, al)
	S._ln(ci, Vector2(0, 0.4), Vector2(0.05, 0.95), b, 0.07, al, true)
	S._circ(ci, Vector2(-0.18, -0.1), 0.06, c, al, false); S._circ(ci, Vector2(0.18, -0.1), 0.06, c, al, false)

static func _bird(ci, a, b, c, al, id: String) -> void:
	S._poly(ci, [Vector2(-0.5, 0.1), Vector2(-0.95, -0.15), Vector2(-0.8, 0.3)], b, al)
	S._poly(ci, S._ell(Vector2(-0.05, 0.15), 0.52, 0.42), a, al)
	S._poly(ci, S._ell(Vector2(0.1, 0.15), 0.3, 0.2), b, al)
	S._circ(ci, Vector2(0.45, -0.35), 0.24, a, al)
	S._poly(ci, [Vector2(0.65, -0.38), Vector2(0.95, -0.28), Vector2(0.65, -0.2)], Color("#F2C94C"), al)
	S._circ(ci, Vector2(0.5, -0.42), 0.05, Color.BLACK, al, false)
	if id.contains("chicken"): S._poly(ci, [Vector2(0.3, -0.58), Vector2(0.42, -0.78), Vector2(0.5, -0.58)], Color("#E04A3A"), al)
	else: S._poly(ci, [Vector2(-0.1, -0.1), Vector2(0.15, -0.8), Vector2(0.3, -0.05)], c, al)
	S._ln(ci, Vector2(-0.1, 0.55), Vector2(-0.1, 0.85), Color("#F2C94C"), 0.06, al); S._ln(ci, Vector2(0.15, 0.55), Vector2(0.15, 0.85), Color("#F2C94C"), 0.06, al)

static func _wyrm(ci, a, b, c, al) -> void:
	S._poly(ci, [Vector2(-0.2, -0.05), Vector2(-0.6, -0.85), Vector2(0.2, -0.3)], c, al)
	S._poly(ci, S._ell(Vector2(-0.1, 0.2), 0.55, 0.32), a, al)
	S._ln(ci, Vector2(-0.6, 0.25), Vector2(-0.95, 0.55), a, 0.14, al, true)
	S._ln(ci, Vector2(0.3, 0.0), Vector2(0.5, -0.35), a, 0.2, al, true)
	S._poly(ci, S._ell(Vector2(0.62, -0.42), 0.28, 0.2), a, al)
	S._poly(ci, [Vector2(0.5, -0.58), Vector2(0.42, -0.9), Vector2(0.62, -0.62)], c, al)
	S._circ(ci, Vector2(0.68, -0.46), 0.05, Color("#FFE066"), al, false)
	for x in [-0.3, 0.1]: S._rect(ci, Rect2(x, 0.4, 0.12, 0.35), b, al)

static func _turtle(ci, a, b, c, al) -> void:
	S._poly(ci, S._ell(Vector2(0.62, 0.05), 0.2, 0.17), c, al)
	for x in [-0.45, 0.25]: S._rect(ci, Rect2(x, 0.3, 0.2, 0.35), c, al)
	S._poly(ci, S._ell(Vector2(-0.05, 0.1), 0.65, 0.5), a, al)
	S._ln(ci, Vector2(-0.45, 0.1), Vector2(0.35, 0.1), b, 0.06, al); S._ln(ci, Vector2(-0.05, -0.3), Vector2(-0.05, 0.45), b, 0.06, al)
	S._circ(ci, Vector2(0.68, 0.02), 0.04, Color.BLACK, al, false)

static func _humanoid(ci, a, b, c, al, id: String) -> void:
	S._rect(ci, Rect2(-0.2, 0.3, 0.16, 0.5), b, al); S._rect(ci, Rect2(0.05, 0.3, 0.16, 0.5), b, al)
	S._poly(ci, [Vector2(-0.4, -0.2), Vector2(0.4, -0.2), Vector2(0.3, 0.35), Vector2(-0.3, 0.35)], a, al)
	S._ln(ci, Vector2(-0.4, -0.1), Vector2(-0.65, 0.3), a, 0.13, al, true); S._ln(ci, Vector2(0.4, -0.1), Vector2(0.65, 0.3), a, 0.13, al, true)
	S._circ(ci, Vector2(0, -0.5), 0.26, a if not id.contains("skeleton") else c, al)
	S._circ(ci, Vector2(-0.1, -0.52), 0.05, Color.BLACK, al, false); S._circ(ci, Vector2(0.1, -0.52), 0.05, Color.BLACK, al, false)
	if id.contains("imp"): S._poly(ci, [Vector2(-0.2, -0.7), Vector2(-0.3, -0.98), Vector2(-0.08, -0.74)], c, al); S._poly(ci, [Vector2(0.2, -0.7), Vector2(0.3, -0.98), Vector2(0.08, -0.74)], c, al)
	elif id.contains("valkyrie"): S._poly(ci, [Vector2(-0.4, -0.1), Vector2(-0.95, -0.55), Vector2(-0.5, 0.2)], c, al); S._poly(ci, [Vector2(0.4, -0.1), Vector2(0.95, -0.55), Vector2(0.5, 0.2)], c, al)
	elif id.contains("golem"):
		S._rect(ci, Rect2(-0.12, -0.12, 0.24, 0.16), c, al)
	else:
		for y in [-0.05, 0.1, 0.25]: S._ln(ci, Vector2(-0.25, y), Vector2(0.25, y), c, 0.05, al)

static func _slime(ci, a, b, c, al) -> void:
	S._poly(ci, [Vector2(-0.8, 0.6), Vector2(-0.7, -0.05)] + S._ell(Vector2(0, -0.05), 0.7, 0.6, 14).slice(7, 14) + [Vector2(0.7, -0.05), Vector2(0.8, 0.6)], a, al)
	S._circ(ci, Vector2(-0.25, -0.1), 0.1, Color.WHITE, al); S._circ(ci, Vector2(0.25, -0.1), 0.1, Color.WHITE, al)
	S._circ(ci, Vector2(-0.25, -0.08), 0.045, Color.BLACK, al, false); S._circ(ci, Vector2(0.25, -0.08), 0.045, Color.BLACK, al, false)
	S._circ(ci, Vector2(-0.4, -0.38), 0.07, c, al, false)

static func _scorpion(ci, a, b, c, al) -> void:
	S._ln(ci, Vector2(-0.4, 0.2), Vector2(-0.85, -0.1), a, 0.14, al, true); S._ln(ci, Vector2(-0.85, -0.1), Vector2(-0.55, -0.7), a, 0.14, al, true)
	S._poly(ci, [Vector2(-0.55, -0.7), Vector2(-0.35, -0.75), Vector2(-0.45, -0.5)], c, al)
	S._poly(ci, S._ell(Vector2(-0.05, 0.25), 0.5, 0.28), a, al)
	for x in [-0.25, 0.0, 0.25]: S._ln(ci, Vector2(x, 0.4), Vector2(x - 0.1, 0.75), b, 0.07, al)
	S._ln(ci, Vector2(0.4, 0.15), Vector2(0.75, -0.1), b, 0.1, al, true); S._poly(ci, [Vector2(0.75, -0.1), Vector2(0.95, -0.35), Vector2(0.95, 0.05)], c, al)

static func _chimera(ci, a, b, c, al, id: String) -> void:
	_quad(ci, a, b, c, al, "hound")
	S._poly(ci, [Vector2(-0.15, -0.15), Vector2(-0.7, -0.75), Vector2(0.1, -0.2)], Color("#7A5CC0"), al)
	S._ln(ci, Vector2(-0.65, 0.05), Vector2(-0.98, -0.2), Color("#5E8F4A"), 0.1, al, true)
	if id.contains("juvenile"): S._circ(ci, Vector2(0.0, -0.45), 0.0, c, 0.0, false)

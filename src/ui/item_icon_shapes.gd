# STATUS: DONE
# PHASE: 6
# DEPENDS: ui/item_icons.gd
# SPEC: The painters behind ItemIcons: ~130 original multi-colour, outlined silhouettes in a [-1,1] unit square.
#   paint(ci, spec, centre, half, alpha) sets a scaled/rotated transform, draws the shape, then resets the transform.
# NOTES: Generic fantasy shapes only. Every shape name used by ItemIcons.FIXED / RULES must exist in SHAPES (checked by a test).
class_name ItemIconShapes
extends RefCounted

const OUTLINE := Color(0.08, 0.07, 0.10, 0.95)
const LW := 0.09          # outline width in unit space

## Every shape name paint() understands.
const SHAPES := ["generic", "log", "planks", "stick", "pebbles", "mound", "shard", "fibers", "drop", "ore", "coalpile", "ingot", "shell", "pelt",
	"bone", "wool", "flower", "rope", "saddle", "runestone", "crystal", "leather", "feather", "egg", "bottle", "waterskin", "slime", "core", "cloth", "nails",
	"sack", "grass", "lotus", "mushroom", "scale", "seaweed", "moss", "map", "scroll", "bait", "glass", "token", "fang", "seeds", "feedsack",
	"berries", "steak", "jar", "fish", "wheat", "carrot", "apple", "bread", "friedegg", "bowl", "pie", "pumpkin", "potato", "bakedpotato", "corn",
	"pod", "cane", "honeypot", "crepe", "bun", "toast", "skewer", "truffle", "burnt", "bandage", "toolbox", "potion", "coin", "raft", "sleepingbag",
	"sign", "bed", "floor", "wall", "door", "roof", "stairs", "basket", "torch", "rod", "compass", "trap", "snare", "lens", "collar", "pack", "amulet",
	"ring", "greatbow", "crossbow", "bow", "bolt", "arrow", "blade", "saber", "knife", "sword", "spear", "waraxe", "pickaxe", "sickle", "axe", "club",
	"shield", "gauntlets", "cloak", "crown", "coif", "hood", "cap", "helm", "boots", "legs", "chest"]

static func _c(col: Color, a: float) -> Color:
	return Color(col.r, col.g, col.b, col.a * a)

static func _poly(ci: CanvasItem, pts: Array, fill: Color, al: float, outline := true) -> void:
	var p := PackedVector2Array(pts)
	if p.size() >= 3 and fill.a > 0.0:
		var idx := Geometry2D.triangulate_polygon(p)
		if not idx.is_empty(): ci.draw_colored_polygon(p, _c(fill, al))
	if outline:
		var closed := PackedVector2Array(p)
		closed.append(p[0])
		ci.draw_polyline(closed, _c(OUTLINE, al), LW, true)

static func _circ(ci: CanvasItem, c: Vector2, r: float, fill: Color, al: float, outline := true) -> void:
	ci.draw_circle(c, r, _c(fill, al))
	if outline: ci.draw_arc(c, r, 0.0, TAU, 20, _c(OUTLINE, al), LW, true)

static func _ln(ci: CanvasItem, a: Vector2, b: Vector2, col: Color, w: float, al: float, outline := false) -> void:
	if outline: ci.draw_line(a, b, _c(OUTLINE, al), w + LW * 1.6, true)
	ci.draw_line(a, b, _c(col, al), w, true)

static func _rect(ci: CanvasItem, r: Rect2, fill: Color, al: float, outline := true) -> void:
	ci.draw_rect(r, _c(fill, al), true)
	if outline: ci.draw_rect(r, _c(OUTLINE, al), false, LW)

static func _ell(c: Vector2, rx: float, ry: float, n := 16) -> Array:
	var pts := []
	for i in n:
		var a := TAU * float(i) / float(n)
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts

## Paint the icon described by `sp` (see ItemIcons.spec) inside a square of half-size `half` around `centre`.
static func paint(ci: CanvasItem, sp: Dictionary, centre: Vector2, half: float, al: float = 1.0) -> void:
	var shape := str(sp.get("shape", "generic"))
	ci.draw_set_transform(centre, float(sp.get("tilt", 0.0)), Vector2.ONE * half)
	_dispatch(ci, shape, sp["a"], sp["b"], sp["c"], al, str(sp.get("id", "")))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

static func _dispatch(ci: CanvasItem, shape: String, a: Color, b: Color, c: Color, al: float, id: String) -> void:
	match shape:
		"log": _log(ci, a, b, c, al)
		"planks": _planks(ci, a, b, c, al)
		"stick": _stick(ci, a, b, al)
		"pebbles": _pebbles(ci, a, b, c, al)
		"mound": _mound(ci, a, b, c, al)
		"shard": _shard(ci, a, b, c, al)
		"fibers": _fibers(ci, a, b, c, al)
		"drop": _drop(ci, a, b, c, al)
		"ore": _ore(ci, a, b, c, al)
		"coalpile": _pebbles(ci, a, b, c, al)
		"ingot": _ingot(ci, a, al)
		"shell": _shell(ci, a, b, c, al)
		"pelt", "leather": _pelt(ci, a, b, c, al)
		"bone": _bone(ci, a, b, al)
		"wool": _wool(ci, a, b, c, al)
		"flower": _flower(ci, a, b, c, al)
		"rope": _rope(ci, a, b, c, al)
		"saddle": _saddle(ci, a, b, c, al)
		"runestone": _runestone(ci, a, b, c, al)
		"crystal": _crystal(ci, a, b, c, al)
		"feather": _feather(ci, a, b, c, al)
		"egg": _egg(ci, a, b, c, al)
		"bottle": _bottle(ci, a, b, c, al)
		"waterskin": _waterskin(ci, a, b, c, al)
		"slime": _slime(ci, a, b, c, al)
		"core": _core(ci, a, b, c, al)
		"cloth": _cloth(ci, a, b, c, al)
		"nails": _nails(ci, a, b, al)
		"sack", "feedsack": _sack(ci, a, b, c, al)
		"grass": _grass(ci, a, b, c, al)
		"lotus": _lotus(ci, a, b, c, al)
		"mushroom": _mushroom(ci, a, b, c, al)
		"scale": _scale(ci, a, b, c, al)
		"seaweed": _seaweed(ci, a, b, c, al)
		"moss": _moss(ci, a, b, c, al)
		"map": _map(ci, a, b, c, al)
		"scroll": _scroll(ci, a, b, c, al)
		"bait": _bait(ci, a, b, c, al)
		"glass": _glass(ci, a, b, c, al)
		"token", "coin": _coin(ci, a, b, c, al)
		"fang": _fang(ci, a, b, al)
		"seeds": _seeds(ci, a, b, al)
		"berries": _berries(ci, a, b, c, al)
		"steak": _steak(ci, a, b, c, al)
		"jar": _jar(ci, a, b, c, al)
		"fish": _fish(ci, a, b, c, al)
		"wheat": _wheat(ci, a, b, c, al)
		"carrot": _carrot(ci, a, b, c, al)
		"apple": _apple(ci, a, b, c, al)
		"bread": _bread(ci, a, b, c, al)
		"friedegg": _friedegg(ci, a, b, c, al)
		"bowl": _bowl(ci, a, b, c, al)
		"pie": _pie(ci, a, b, c, al)
		"pumpkin": _pumpkin(ci, a, b, c, al)
		"potato", "bakedpotato", "truffle", "burnt": _potato(ci, a, b, c, al, shape)
		"corn": _corn(ci, a, b, c, al)
		"pod", "cane": _pod(ci, a, b, c, al, shape == "cane")
		"honeypot": _honeypot(ci, a, b, c, al)
		"crepe", "toast", "bun": _flatfood(ci, a, b, c, al, shape)
		"skewer": _skewer(ci, a, b, c, al)
		"bandage": _bandage(ci, a, b, c, al)
		"toolbox": _toolbox(ci, a, b, c, al)
		"potion": _potion(ci, a, b, c, al)
		"raft": _raft(ci, a, b, c, al)
		"sleepingbag": _sleepingbag(ci, a, b, c, al)
		"sign": _sign(ci, a, b, c, al)
		"bed": _bed(ci, a, b, c, al)
		"floor", "wall", "door", "roof", "stairs": _build(ci, shape, a, b, c, al)
		"basket": _basket(ci, a, b, c, al)
		"torch": _torch(ci, a, b, c, al)
		"rod": _rod(ci, a, b, c, al)
		"compass": _compass(ci, a, b, c, al)
		"trap": _trap(ci, a, b, c, al)
		"snare": _snare(ci, a, b, c, al)
		"lens": _lens(ci, a, b, c, al)
		"collar": _collar(ci, a, b, c, al)
		"pack": _pack(ci, a, b, c, al)
		"amulet": _amulet(ci, a, b, c, al)
		"ring": _ring(ci, a, b, c, al)
		"greatbow", "bow", "crossbow": _bow(ci, shape, a, b, c, al)
		"bolt", "arrow": _arrow(ci, a, b, c, al, shape == "bolt")
		"sword", "blade", "saber", "knife": _sword(ci, shape, a, b, c, al)
		"spear": _spear(ci, a, b, c, al)
		"axe", "waraxe": _axe(ci, a, b, c, al, shape == "waraxe")
		"pickaxe": _pickaxe(ci, a, b, c, al)
		"sickle": _sickle(ci, a, b, c, al)
		"club": _club(ci, a, b, c, al, id.contains("stone"))
		"shield": _shield(ci, a, b, c, al)
		"gauntlets": _gauntlets(ci, a, b, c, al)
		"cloak": _cloak(ci, a, b, c, al)
		"crown": _crown(ci, a, b, c, al)
		"coif", "hood", "cap": _hood(ci, shape, a, b, c, al)
		"helm": _helm(ci, a, b, c, al)
		"boots": _boots(ci, a, b, c, al)
		"legs": _legs(ci, a, b, c, al)
		"chest": _chest(ci, a, b, c, al)
		_: _generic(ci, a, b, c, al)

# ---------- materials ----------
static func _generic(ci, a, b, c, al) -> void:
	_poly(ci, [Vector2(0, -0.8), Vector2(0.75, -0.1), Vector2(0.45, 0.75), Vector2(-0.45, 0.75), Vector2(-0.75, -0.1)], a, al)
	_poly(ci, [Vector2(0, -0.6), Vector2(0.5, -0.1), Vector2(0, 0.1), Vector2(-0.5, -0.1)], c, al, false)

static func _log(ci, a, b, c, al) -> void:
	_rect(ci, Rect2(-0.8, -0.35, 1.5, 0.7), a, al)
	_ln(ci, Vector2(-0.6, -0.1), Vector2(0.5, -0.1), b, 0.06, al)
	_ln(ci, Vector2(-0.6, 0.15), Vector2(0.5, 0.15), b, 0.06, al)
	_poly(ci, _ell(Vector2(0.7, 0), 0.25, 0.35), c, al)
	_circ(ci, Vector2(0.7, 0), 0.12, b, al, false)

static func _planks(ci, a, b, c, al) -> void:
	for i in 3:
		var y := -0.62 + 0.42 * i
		_rect(ci, Rect2(-0.8, y, 1.6, 0.34), a if i % 2 == 0 else c, al)
		_ln(ci, Vector2(-0.5, y + 0.17), Vector2(0.4, y + 0.17), b, 0.05, al)

static func _stick(ci, a, b, al) -> void:
	_ln(ci, Vector2(-0.7, 0.7), Vector2(0.7, -0.7), a, 0.22, al, true)
	_ln(ci, Vector2(0.0, 0.0), Vector2(0.4, 0.25), a, 0.12, al, true)
	_ln(ci, Vector2(-0.6, 0.6), Vector2(0.6, -0.6), b, 0.05, al)

static func _pebbles(ci, a, b, c, al) -> void:
	_poly(ci, _ell(Vector2(-0.35, 0.3), 0.45, 0.35, 9), a, al)
	_poly(ci, _ell(Vector2(0.4, 0.35), 0.4, 0.3, 9), b, al)
	_poly(ci, _ell(Vector2(0.0, -0.25), 0.5, 0.4, 9), a.lightened(0.1), al)
	_ln(ci, Vector2(-0.2, -0.4), Vector2(0.1, -0.45), c, 0.07, al)

static func _mound(ci, a, b, c, al) -> void:
	_poly(ci, [Vector2(-0.85, 0.6), Vector2(-0.5, 0.0), Vector2(-0.1, -0.35), Vector2(0.3, -0.2), Vector2(0.65, 0.1), Vector2(0.85, 0.6)], a, al)
	_ln(ci, Vector2(-0.4, 0.3), Vector2(0.4, 0.3), b, 0.06, al)
	_circ(ci, Vector2(-0.1, -0.1), 0.09, c, al, false)
	_circ(ci, Vector2(0.3, 0.12), 0.07, c, al, false)

static func _shard(ci, a, b, c, al) -> void:
	_poly(ci, [Vector2(0.0, -0.9), Vector2(0.45, -0.1), Vector2(0.25, 0.8), Vector2(-0.3, 0.7), Vector2(-0.5, -0.05)], a, al)
	_poly(ci, [Vector2(0.0, -0.9), Vector2(0.45, -0.1), Vector2(0.1, 0.0)], c, al, false)
	_ln(ci, Vector2(0.1, 0.0), Vector2(0.25, 0.8), b, 0.06, al)

static func _fibers(ci, a, b, c, al) -> void:
	for i in 5:
		var x := -0.5 + 0.25 * i
		_ln(ci, Vector2(x, 0.7), Vector2(x * 1.5, -0.7), a if i % 2 == 0 else c, 0.12, al, true)
	_ln(ci, Vector2(-0.7, 0.15), Vector2(0.7, 0.15), b, 0.12, al, true)

static func _drop(ci, a, b, c, al) -> void:
	_poly(ci, [Vector2(0, -0.85), Vector2(0.45, -0.1)] + _ell(Vector2(0, 0.25), 0.5, 0.5, 12), a, al)
	_circ(ci, Vector2(-0.18, 0.15), 0.12, c, al, false)

static func _ore(ci, a, b, c, al) -> void:
	_poly(ci, [Vector2(-0.8, 0.5), Vector2(-0.65, -0.3), Vector2(-0.1, -0.75), Vector2(0.55, -0.45), Vector2(0.85, 0.3), Vector2(0.4, 0.7)], b, al)
	_poly(ci, [Vector2(-0.35, -0.1), Vector2(-0.1, -0.35), Vector2(0.1, -0.1), Vector2(-0.1, 0.15)], a, al)
	_poly(ci, [Vector2(0.2, 0.2), Vector2(0.4, 0.05), Vector2(0.55, 0.3), Vector2(0.35, 0.45)], c if a.get_luminance() < 0.2 else a, al)
	_circ(ci, Vector2(-0.45, 0.35), 0.1, a, al, false)

static func _ingot(ci, a, al) -> void:
	_poly(ci, [Vector2(-0.55, -0.4), Vector2(0.55, -0.4), Vector2(0.85, 0.2), Vector2(-0.85, 0.2)], a.lightened(0.3), al)
	_poly(ci, [Vector2(-0.85, 0.2), Vector2(0.85, 0.2), Vector2(0.85, 0.55), Vector2(-0.85, 0.55)], a.darkened(0.25), al)
	_ln(ci, Vector2(-0.35, -0.25), Vector2(0.15, -0.25), Color(1, 1, 1, 0.75), 0.07, al)

static func _shell(ci, a, b, c, al) -> void:
	_poly(ci, [Vector2(-0.8, 0.5), Vector2(-0.7, -0.1), Vector2(-0.3, -0.6), Vector2(0.3, -0.6), Vector2(0.7, -0.1), Vector2(0.8, 0.5)], a, al)
	for i in 5:
		_ln(ci, Vector2(0.0, 0.5), Vector2(-0.6 + 0.3 * i, -0.45 + 0.1 * absf(i - 2)), b, 0.05, al)
	_rect(ci, Rect2(-0.3, 0.5, 0.6, 0.2), c, al)

static func _pelt(ci, a, b, c, al) -> void:
	_poly(ci, [Vector2(-0.3, -0.8), Vector2(0.3, -0.8), Vector2(0.45, -0.4), Vector2(0.85, -0.5), Vector2(0.7, 0.0), Vector2(0.9, 0.5), Vector2(0.4, 0.45), Vector2(0.3, 0.85), Vector2(-0.3, 0.85), Vector2(-0.4, 0.45), Vector2(-0.9, 0.5), Vector2(-0.7, 0.0), Vector2(-0.85, -0.5), Vector2(-0.45, -0.4)], a, al)
	_ln(ci, Vector2(0.0, -0.6), Vector2(0.0, 0.6), b, 0.07, al)
	_ln(ci, Vector2(-0.25, -0.2), Vector2(-0.25, 0.3), c, 0.05, al)

static func _bone(ci, a, b, al) -> void:
	_ln(ci, Vector2(-0.55, 0.55), Vector2(0.55, -0.55), a, 0.24, al, true)
	for p in [Vector2(-0.7, 0.4), Vector2(-0.4, 0.75), Vector2(0.7, -0.4), Vector2(0.4, -0.75)]:
		_circ(ci, p, 0.2, a, al)
	_ln(ci, Vector2(-0.3, 0.3), Vector2(0.3, -0.3), b, 0.05, al)

static func _wool(ci, a, b, c, al) -> void:
	for p in [Vector2(-0.4, 0.1), Vector2(0.4, 0.1), Vector2(0.0, -0.35), Vector2(-0.2, 0.4), Vector2(0.25, 0.4)]:
		_circ(ci, p, 0.38, a, al)
	_circ(ci, Vector2(-0.1, -0.1), 0.18, c, al, false)

static func _flower(ci, a, b, c, al) -> void:
	_ln(ci, Vector2(0, 0.85), Vector2(0, 0.1), c, 0.12, al, true)
	_poly(ci, [Vector2(0, 0.55), Vector2(0.5, 0.3), Vector2(0.3, 0.7)], c, al)
	for i in 6:
		var an := TAU * i / 6.0
		_circ(ci, Vector2(0, -0.3) + Vector2(cos(an), sin(an)) * 0.38, 0.26, a, al)
	_circ(ci, Vector2(0, -0.3), 0.2, b, al)

static func _rope(ci, a, b, c, al) -> void:
	for i in 3:
		ci.draw_arc(Vector2(0, 0), 0.75 - 0.2 * i, 0.0, TAU, 24, _c(OUTLINE, al), 0.22, true)
		ci.draw_arc(Vector2(0, 0), 0.75 - 0.2 * i, 0.0, TAU, 24, _c(a if i % 2 == 0 else c, al), 0.13, true)
	_ln(ci, Vector2(0.55, 0.35), Vector2(0.85, 0.8), b, 0.12, al, true)

static func _saddle(ci, a, b, c, al) -> void:
	_poly(ci, [Vector2(-0.85, 0.05), Vector2(-0.5, -0.25), Vector2(-0.3, -0.55), Vector2(0.3, -0.55), Vector2(0.5, -0.25), Vector2(0.85, 0.05), Vector2(0.7, 0.4), Vector2(-0.7, 0.4)], a, al)
	_poly(ci, [Vector2(-0.45, 0.4), Vector2(-0.35, 0.8), Vector2(-0.15, 0.8), Vector2(-0.15, 0.4)], b, al)
	_ln(ci, Vector2(-0.55, 0.2), Vector2(0.55, 0.2), c, 0.07, al)
	_circ(ci, Vector2(0.0, 0.2), 0.1, c, al)

static func _runestone(ci, a, b, c, al) -> void:
	_poly(ci, [Vector2(-0.55, 0.8), Vector2(-0.6, -0.4), Vector2(-0.15, -0.85), Vector2(0.45, -0.7), Vector2(0.6, 0.8)], a, al)
	_ln(ci, Vector2(0, -0.5), Vector2(0, 0.45), c, 0.1, al)
	_ln(ci, Vector2(0, -0.2), Vector2(0.3, -0.45), c, 0.09, al)
	_ln(ci, Vector2(0, 0.1), Vector2(-0.3, -0.15), c, 0.09, al)

static func _crystal(ci, a, b, c, al) -> void:
	_poly(ci, [Vector2(-0.1, -0.9), Vector2(0.3, -0.2), Vector2(0.2, 0.8), Vector2(-0.3, 0.8), Vector2(-0.4, -0.2)], a, al)
	_poly(ci, [Vector2(0.35, 0.0), Vector2(0.7, 0.3), Vector2(0.6, 0.8), Vector2(0.25, 0.8)], b, al)
	_poly(ci, [Vector2(-0.4, 0.25), Vector2(-0.8, 0.4), Vector2(-0.7, 0.8), Vector2(-0.3, 0.8)], b, al)
	_poly(ci, [Vector2(-0.1, -0.9), Vector2(0.3, -0.2), Vector2(0.0, -0.1)], c, al, false)

static func _feather(ci, a, b, c, al) -> void:
	_poly(ci, [Vector2(-0.5, 0.8), Vector2(-0.6, 0.0), Vector2(-0.1, -0.7), Vector2(0.55, -0.85), Vector2(0.4, -0.1), Vector2(-0.1, 0.5)], a, al)
	_ln(ci, Vector2(-0.6, 0.85), Vector2(0.45, -0.75), b, 0.07, al)
	for i in 3:
		_ln(ci, Vector2(-0.35 + 0.2 * i, 0.35 - 0.35 * i), Vector2(-0.5 + 0.28 * i, 0.0 - 0.35 * i), c, 0.05, al)

static func _egg(ci, a, b, c, al) -> void:
	_poly(ci, _ell(Vector2(0, 0.08), 0.55, 0.75, 18), a, al)
	_circ(ci, Vector2(-0.2, -0.1), 0.09, c, al, false)
	_circ(ci, Vector2(0.15, 0.3), 0.08, c, al, false)

static func _bottle(ci, a, b, c, al) -> void:
	_rect(ci, Rect2(-0.18, -0.85, 0.36, 0.3), c, al)
	_poly(ci, [Vector2(-0.2, -0.55), Vector2(0.2, -0.55), Vector2(0.55, -0.1), Vector2(0.55, 0.75), Vector2(-0.55, 0.75), Vector2(-0.55, -0.1)], b.lightened(0.5), al)
	_poly(ci, [Vector2(-0.5, 0.05), Vector2(0.5, 0.05), Vector2(0.5, 0.7), Vector2(-0.5, 0.7)], a, al, false)
	_ln(ci, Vector2(-0.35, -0.05), Vector2(-0.35, 0.5), Color(1, 1, 1, 0.7), 0.07, al)

## Leather water-skin: round pouch, wooden stopper, carrying strap and a water level mark.
static func _waterskin(ci, a, b, c, al) -> void:
	_rect(ci, Rect2(-0.12, -0.92, 0.24, 0.26), Color("#8A5E34"), al)
	_poly(ci, [Vector2(-0.14, -0.66), Vector2(0.14, -0.66), Vector2(0.7, -0.05), Vector2(0.62, 0.62), Vector2(0.3, 0.88), Vector2(-0.3, 0.88), Vector2(-0.62, 0.62), Vector2(-0.7, -0.05)], a, al)
	_poly(ci, [Vector2(-0.6, 0.18), Vector2(0.6, 0.18), Vector2(0.56, 0.6), Vector2(0.28, 0.82), Vector2(-0.28, 0.82), Vector2(-0.56, 0.6)], Color("#4A9BD9"), al, false)
	_ln(ci, Vector2(-0.45, -0.1), Vector2(0.45, -0.1), b, 0.07, al)
	_ln(ci, Vector2(-0.12, -0.7), Vector2(-0.62, -0.2), c, 0.07, al)
	_ln(ci, Vector2(-0.35, 0.3), Vector2(-0.35, 0.55), Color(1, 1, 1, 0.7), 0.07, al)

static func _slime(ci, a, b, c, al) -> void:
	_poly(ci, [Vector2(-0.85, 0.6), Vector2(-0.7, 0.0), Vector2(-0.3, -0.5), Vector2(0.3, -0.5), Vector2(0.7, 0.0), Vector2(0.85, 0.6)], a, al)
	_circ(ci, Vector2(-0.25, 0.05), 0.09, OUTLINE, al, false)
	_circ(ci, Vector2(0.25, 0.05), 0.09, OUTLINE, al, false)
	_circ(ci, Vector2(-0.3, -0.25), 0.1, c, al, false)

static func _core(ci, a, b, c, al) -> void:
	_circ(ci, Vector2.ZERO, 0.8, b, al)
	_circ(ci, Vector2.ZERO, 0.5, a, al)
	_circ(ci, Vector2.ZERO, 0.22, c, al, false)
	for i in 4:
		var d := Vector2.from_angle(TAU * i / 4.0 + 0.78)
		_ln(ci, d * 0.5, d * 0.8, OUTLINE, 0.08, al)

static func _cloth(ci, a, b, c, al) -> void:
	_poly(ci, [Vector2(-0.8, -0.6), Vector2(0.8, -0.7), Vector2(0.7, 0.0), Vector2(0.85, 0.7), Vector2(-0.8, 0.65), Vector2(-0.65, 0.0)], a, al)
	_ln(ci, Vector2(-0.7, -0.3), Vector2(0.7, -0.35), c, 0.1, al)
	_ln(ci, Vector2(-0.7, 0.35), Vector2(0.7, 0.4), c, 0.1, al)

static func _nails(ci, a, b, al) -> void:
	for i in 3:
		var x := -0.45 + 0.45 * i
		_ln(ci, Vector2(x, -0.6), Vector2(x, 0.7), b, 0.1, al, true)
		_rect(ci, Rect2(x - 0.18, -0.75, 0.36, 0.14), a, al)

static func _sack(ci, a, b, c, al) -> void:
	_poly(ci, [Vector2(-0.3, -0.55), Vector2(0.3, -0.55), Vector2(0.75, 0.1), Vector2(0.65, 0.8), Vector2(-0.65, 0.8), Vector2(-0.75, 0.1)], a, al)
	_poly(ci, [Vector2(-0.35, -0.85), Vector2(0.35, -0.85), Vector2(0.3, -0.55), Vector2(-0.3, -0.55)], b, al)
	_ln(ci, Vector2(-0.32, -0.55), Vector2(0.32, -0.55), c, 0.1, al)
	_circ(ci, Vector2(0, 0.2), 0.22, c, al, false)

static func _grass(ci, a, b, c, al) -> void:
	for i in 4:
		var x := -0.55 + 0.37 * i
		_ln(ci, Vector2(x * 0.5, 0.8), Vector2(x, -0.55 + 0.15 * (i % 2)), b, 0.14, al, true)
	_poly(ci, _ell(Vector2(0.0, -0.5), 0.2, 0.3, 8), a, al)

static func _lotus(ci, a, b, c, al) -> void:
	_poly(ci, [Vector2(0, -0.8), Vector2(0.3, -0.1), Vector2(0, 0.35), Vector2(-0.3, -0.1)], a, al)
	_poly(ci, [Vector2(-0.3, -0.5), Vector2(-0.05, 0.0), Vector2(-0.2, 0.4), Vector2(-0.7, 0.05)], b, al)
	_poly(ci, [Vector2(0.3, -0.5), Vector2(0.05, 0.0), Vector2(0.2, 0.4), Vector2(0.7, 0.05)], b, al)
	_poly(ci, [Vector2(-0.85, 0.5), Vector2(0.0, 0.4), Vector2(0.85, 0.5), Vector2(0.0, 0.8)], c, al)

static func _mushroom(ci, a, b, c, al) -> void:
	_poly(ci, [Vector2(-0.18, 0.1), Vector2(0.18, 0.1), Vector2(0.25, 0.8), Vector2(-0.25, 0.8)], Color("#EFE6D2"), al)
	_poly(ci, [Vector2(-0.85, 0.15), Vector2(-0.7, -0.4), Vector2(-0.2, -0.8), Vector2(0.2, -0.8), Vector2(0.7, -0.4), Vector2(0.85, 0.15)], a, al)
	_circ(ci, Vector2(-0.3, -0.35), 0.13, c, al, false)
	_circ(ci, Vector2(0.25, -0.2), 0.1, c, al, false)
	_circ(ci, Vector2(0.0, -0.6), 0.08, c, al, false)

static func _scale(ci, a, b, c, al) -> void:
	_poly(ci, _ell(Vector2.ZERO, 0.7, 0.8, 12), a, al)
	for i in 3:
		ci.draw_arc(Vector2(0, -0.35 + 0.35 * i), 0.4, 0.2, PI - 0.2, 10, _c(b, al), 0.07, true)
	_ln(ci, Vector2(-0.35, -0.4), Vector2(-0.15, -0.55), c, 0.07, al)

static func _seaweed(ci, a, b, c, al) -> void:
	for i in 3:
		var x := -0.45 + 0.45 * i
		var pts := PackedVector2Array([Vector2(x, 0.85), Vector2(x + 0.25, 0.35), Vector2(x - 0.25, -0.1), Vector2(x + 0.2, -0.5), Vector2(x, -0.85)])
		ci.draw_polyline(pts, _c(OUTLINE, al), 0.3, true)
		ci.draw_polyline(pts, _c(a if i != 1 else c, al), 0.18, true)

static func _moss(ci, a, b, c, al) -> void:
	_poly(ci, _ell(Vector2(0, 0.2), 0.85, 0.5, 14), a, al)
	for p in [Vector2(-0.4, -0.05), Vector2(0.0, -0.3), Vector2(0.4, -0.05)]:
		_circ(ci, p, 0.3, c if p.x == 0.0 else a.lightened(0.1), al)
	_circ(ci, Vector2(0.1, -0.25), 0.08, b, al, false)

static func _map(ci, a, b, c, al) -> void:
	_poly(ci, [Vector2(-0.85, -0.6), Vector2(-0.3, -0.7), Vector2(0.3, -0.6), Vector2(0.85, -0.7), Vector2(0.85, 0.6), Vector2(0.3, 0.7), Vector2(-0.3, 0.6), Vector2(-0.85, 0.7)], a, al)
	_ln(ci, Vector2(-0.3, -0.65), Vector2(-0.3, 0.62), b, 0.05, al)
	_ln(ci, Vector2(0.3, -0.62), Vector2(0.3, 0.65), b, 0.05, al)
	_ln(ci, Vector2(-0.6, 0.2), Vector2(-0.1, -0.2), c, 0.05, al)
	_ln(ci, Vector2(-0.1, -0.2), Vector2(0.55, 0.3), c, 0.05, al)
	_ln(ci, Vector2(0.35, 0.15), Vector2(0.55, 0.45), c, 0.1, al)
	_ln(ci, Vector2(0.55, 0.15), Vector2(0.35, 0.45), c, 0.1, al)

static func _scroll(ci, a, b, c, al) -> void:
	_rect(ci, Rect2(-0.55, -0.6, 1.1, 1.2), a, al)
	for y in [-0.3, 0.0, 0.3]:
		_ln(ci, Vector2(-0.35, y), Vector2(0.35, y), c, 0.06, al)
	_rect(ci, Rect2(-0.7, -0.78, 1.4, 0.22), b, al)
	_rect(ci, Rect2(-0.7, 0.56, 1.4, 0.22), b, al)

static func _bait(ci, a, b, c, al) -> void:
	_poly(ci, _ell(Vector2(-0.1, 0.1), 0.6, 0.38, 14), a, al)
	_poly(ci, [Vector2(0.45, 0.1), Vector2(0.85, -0.2), Vector2(0.85, 0.4)], b, al)
	_circ(ci, Vector2(-0.4, 0.0), 0.08, OUTLINE, al, false)
	ci.draw_arc(Vector2(-0.1, -0.5), 0.3, PI, TAU + 0.5, 10, _c(c, al), 0.1, true)
	_ln(ci, Vector2(-0.4, -0.5), Vector2(-0.4, -0.1), c, 0.07, al)

static func _glass(ci, a, b, c, al) -> void:
	_poly(ci, [Vector2(-0.7, -0.7), Vector2(0.7, -0.7), Vector2(0.7, 0.7), Vector2(-0.7, 0.7)], Color(a, 0.55), al)
	_ln(ci, Vector2(-0.45, -0.45), Vector2(-0.05, -0.45), Color.WHITE, 0.09, al)
	_ln(ci, Vector2(-0.45, -0.25), Vector2(-0.45, 0.1), Color.WHITE, 0.09, al)
	_ln(ci, Vector2(0.15, 0.55), Vector2(0.55, 0.15), b, 0.07, al)

static func _coin(ci, a, b, c, al) -> void:
	_circ(ci, Vector2.ZERO, 0.8, b, al)
	_circ(ci, Vector2.ZERO, 0.64, a, al, false)
	ci.draw_arc(Vector2.ZERO, 0.45, 0.0, TAU, 18, _c(b, al), 0.07, true)
	_ln(ci, Vector2(0, -0.28), Vector2(0, 0.28), b, 0.1, al)
	_ln(ci, Vector2(-0.4, -0.45), Vector2(-0.15, -0.6), c, 0.08, al)

static func _fang(ci, a, b, al) -> void:
	_poly(ci, [Vector2(-0.4, -0.8), Vector2(0.4, -0.8), Vector2(0.3, -0.1), Vector2(0.0, 0.9), Vector2(-0.3, -0.1)], a, al)
	_ln(ci, Vector2(-0.2, -0.65), Vector2(-0.1, 0.0), Color.WHITE, 0.07, al)
	_ln(ci, Vector2(0.4, -0.8), Vector2(-0.4, -0.8), b, 0.1, al)

static func _seeds(ci, a, b, al) -> void:
	_poly(ci, [Vector2(-0.7, -0.2), Vector2(0.7, -0.2), Vector2(0.55, 0.8), Vector2(-0.55, 0.8)], b, al)
	_poly(ci, [Vector2(-0.6, -0.55), Vector2(0.6, -0.55), Vector2(0.7, -0.2), Vector2(-0.7, -0.2)], b.lightened(0.15), al)
	for p in [Vector2(-0.3, 0.1), Vector2(0.2, 0.0), Vector2(0.0, 0.45), Vector2(-0.35, 0.55), Vector2(0.35, 0.5)]:
		_poly(ci, _ell(p, 0.14, 0.09, 6), a, al)

# ---------- food ----------
static func _berries(ci, a, b, c, al) -> void:
	_ln(ci, Vector2(0, -0.8), Vector2(0, -0.2), c, 0.1, al, true)
	_poly(ci, [Vector2(0, -0.6), Vector2(0.6, -0.8), Vector2(0.35, -0.35)], c, al)
	for p in [Vector2(-0.35, 0.1), Vector2(0.35, 0.1), Vector2(0.0, 0.5)]:
		_circ(ci, p, 0.35, a, al)
		_circ(ci, p + Vector2(-0.1, -0.1), 0.07, Color(1, 1, 1, 0.8), al, false)

static func _steak(ci, a, b, c, al) -> void:
	_poly(ci, [Vector2(-0.8, 0.0), Vector2(-0.5, -0.55), Vector2(0.2, -0.7), Vector2(0.8, -0.25), Vector2(0.75, 0.4), Vector2(0.1, 0.7), Vector2(-0.55, 0.5)], a, al)
	_poly(ci, _ell(Vector2(0.0, 0.0), 0.35, 0.25, 10), c, al, false)
	_ln(ci, Vector2(-0.4, 0.25), Vector2(0.35, 0.35), b, 0.07, al)
	_circ(ci, Vector2(0.45, -0.3), 0.07, b, al, false)

static func _jar(ci, a, b, c, al) -> void:
	_rect(ci, Rect2(-0.45, -0.75, 0.9, 0.22), Color("#C9A24A"), al)
	_poly(ci, [Vector2(-0.4, -0.53), Vector2(0.4, -0.53), Vector2(0.62, -0.2), Vector2(0.62, 0.7), Vector2(-0.62, 0.7), Vector2(-0.62, -0.2)], a, al)
	_rect(ci, Rect2(-0.4, -0.05, 0.8, 0.45), c, al)
	_ln(ci, Vector2(-0.45, -0.3), Vector2(-0.45, 0.1), Color(1, 1, 1, 0.6), 0.07, al)

static func _fish(ci, a, b, c, al) -> void:
	_poly(ci, [Vector2(0.55, 0.0), Vector2(0.9, -0.4), Vector2(0.9, 0.4)], b, al)
	_poly(ci, _ell(Vector2(-0.1, 0.0), 0.65, 0.4, 16), a, al)
	_poly(ci, [Vector2(-0.2, -0.35), Vector2(0.15, -0.65), Vector2(0.2, -0.33)], b, al)
	_poly(ci, _ell(Vector2(-0.1, 0.18), 0.45, 0.14, 10), c, al, false)
	_circ(ci, Vector2(-0.45, -0.07), 0.08, OUTLINE, al, false)

static func _wheat(ci, a, b, c, al) -> void:
	_ln(ci, Vector2(0, 0.85), Vector2(0, -0.5), b, 0.08, al, true)
	for i in 4:
		var y := -0.65 + 0.28 * i
		_poly(ci, _ell(Vector2(-0.2, y + 0.1), 0.2, 0.1, 6), a, al)
		_poly(ci, _ell(Vector2(0.2, y + 0.1), 0.2, 0.1, 6), a, al)
	_poly(ci, _ell(Vector2(0, -0.75), 0.1, 0.18, 6), c, al)

static func _carrot(ci, a, b, c, al) -> void:
	_poly(ci, [Vector2(-0.4, -0.35), Vector2(0.4, -0.35), Vector2(0.0, 0.95)], a, al)
	_ln(ci, Vector2(-0.2, -0.1), Vector2(0.05, -0.1), b, 0.06, al)
	_ln(ci, Vector2(-0.1, 0.25), Vector2(0.1, 0.25), b, 0.06, al)
	for x in [-0.25, 0.0, 0.25]:
		_ln(ci, Vector2(x * 0.4, -0.35), Vector2(x * 1.4, -0.85), c, 0.15, al, true)

static func _apple(ci, a, b, c, al) -> void:
	_poly(ci, _ell(Vector2(-0.25, 0.1), 0.45, 0.6, 12), a, al)
	_poly(ci, _ell(Vector2(0.25, 0.1), 0.45, 0.6, 12), a, al, false)
	_circ(ci, Vector2(0, 0.15), 0.6, a, al, false)
	_ln(ci, Vector2(0, -0.45), Vector2(0.08, -0.85), b, 0.1, al, true)
	_poly(ci, [Vector2(0.1, -0.65), Vector2(0.5, -0.85), Vector2(0.4, -0.5)], c, al)
	_ln(ci, Vector2(-0.35, -0.05), Vector2(-0.3, 0.3), Color(1, 1, 1, 0.6), 0.08, al)

static func _bread(ci, a, b, c, al) -> void:
	_poly(ci, [Vector2(-0.85, 0.5), Vector2(-0.85, 0.0), Vector2(-0.5, -0.45), Vector2(0.5, -0.45), Vector2(0.85, 0.0), Vector2(0.85, 0.5)], a, al)
	for x in [-0.4, 0.0, 0.4]:
		_ln(ci, Vector2(x - 0.1, -0.3), Vector2(x + 0.1, 0.05), c, 0.09, al)

static func _friedegg(ci, a, b, c, al) -> void:
	_poly(ci, [Vector2(-0.75, 0.0), Vector2(-0.5, -0.5), Vector2(0.0, -0.65), Vector2(0.6, -0.4), Vector2(0.8, 0.1), Vector2(0.4, 0.6), Vector2(-0.3, 0.6)], a, al)
	_circ(ci, Vector2(0.0, 0.0), 0.3, b, al)
	_circ(ci, Vector2(-0.08, -0.08), 0.08, Color(1, 1, 1, 0.7), al, false)

static func _bowl(ci, a, b, c, al) -> void:
	_poly(ci, _ell(Vector2(0, -0.1), 0.8, 0.3, 14), a, al)
	_poly(ci, [Vector2(-0.8, -0.1), Vector2(0.8, -0.1), Vector2(0.55, 0.65), Vector2(-0.55, 0.65)], b, al)
	_circ(ci, Vector2(-0.25, -0.12), 0.1, c, al, false)
	_circ(ci, Vector2(0.2, -0.05), 0.09, c, al, false)
	for x in [-0.2, 0.15]:
		ci.draw_arc(Vector2(x, -0.55), 0.14, PI * 0.5, PI * 1.9, 8, Color(1, 1, 1, 0.6 * al), 0.06, true)

static func _pie(ci, a, b, c, al) -> void:
	_poly(ci, [Vector2(-0.85, 0.3), Vector2(0.85, 0.3), Vector2(0.7, 0.65), Vector2(-0.7, 0.65)], b, al)
	_poly(ci, [Vector2(-0.85, 0.3), Vector2(-0.6, -0.3), Vector2(0.0, -0.55), Vector2(0.6, -0.3), Vector2(0.85, 0.3)], a, al)
	_ln(ci, Vector2(-0.3, -0.35), Vector2(0.3, 0.15), c, 0.09, al)
	_ln(ci, Vector2(0.3, -0.35), Vector2(-0.3, 0.15), c, 0.09, al)

static func _pumpkin(ci, a, b, c, al) -> void:
	_poly(ci, _ell(Vector2(-0.4, 0.15), 0.4, 0.6, 10), a, al)
	_poly(ci, _ell(Vector2(0.4, 0.15), 0.4, 0.6, 10), a, al)
	_poly(ci, _ell(Vector2(0.0, 0.15), 0.4, 0.65, 10), a.lightened(0.1), al)
	_ln(ci, Vector2(0, -0.5), Vector2(0.05, -0.9), c, 0.15, al, true)

static func _potato(ci, a, b, c, al, kind: String) -> void:
	_poly(ci, [Vector2(-0.75, 0.1), Vector2(-0.5, -0.45), Vector2(0.1, -0.55), Vector2(0.7, -0.25), Vector2(0.75, 0.3), Vector2(0.2, 0.6), Vector2(-0.45, 0.5)], a, al)
	if kind == "bakedpotato":
		_ln(ci, Vector2(-0.3, -0.15), Vector2(0.3, 0.0), c, 0.14, al)
		_circ(ci, Vector2(0.0, -0.1), 0.1, Color("#F2D24B"), al, false)
	else:
		for p in [Vector2(-0.25, -0.1), Vector2(0.25, 0.1), Vector2(0.0, 0.3)]:
			_circ(ci, p, 0.07, b, al, false)

static func _corn(ci, a, b, c, al) -> void:
	_poly(ci, _ell(Vector2(0, -0.1), 0.38, 0.75, 12), a, al)
	for i in 3:
		_ln(ci, Vector2(-0.3, -0.5 + 0.35 * i), Vector2(0.3, -0.5 + 0.35 * i), b, 0.05, al)
	_ln(ci, Vector2(0, -0.7), Vector2(0, 0.55), b, 0.05, al)
	_poly(ci, [Vector2(0, 0.85), Vector2(-0.7, -0.1), Vector2(-0.35, 0.15)], c, al)
	_poly(ci, [Vector2(0, 0.85), Vector2(0.7, -0.1), Vector2(0.35, 0.15)], c, al)

static func _pod(ci, a, b, c, al, cane: bool) -> void:
	if cane:
		for i in 2:
			var x := -0.25 + 0.5 * i
			_ln(ci, Vector2(x, 0.85), Vector2(x, -0.8), a, 0.22, al, true)
			for y in [-0.4, 0.1, 0.55]: _ln(ci, Vector2(x - 0.12, y), Vector2(x + 0.12, y), b, 0.06, al)
		_ln(ci, Vector2(-0.25, -0.8), Vector2(-0.65, -0.55), c, 0.1, al, true)
		return
	_poly(ci, [Vector2(-0.8, 0.5), Vector2(-0.6, -0.2), Vector2(0.2, -0.7), Vector2(0.8, -0.5), Vector2(0.2, 0.2)], a, al)
	for p in [Vector2(-0.4, 0.05), Vector2(-0.05, -0.2), Vector2(0.3, -0.38)]: _circ(ci, p, 0.12, c, al)

static func _honeypot(ci, a, b, c, al) -> void:
	_poly(ci, _ell(Vector2(0, 0.15), 0.7, 0.65, 14), b, al)
	_rect(ci, Rect2(-0.4, -0.6, 0.8, 0.2), b, al)
	_poly(ci, [Vector2(-0.55, -0.15), Vector2(0.55, -0.15), Vector2(0.5, 0.05), Vector2(0.3, 0.3), Vector2(0.0, 0.1), Vector2(-0.3, 0.35), Vector2(-0.5, 0.05)], a, al, false)
	_ln(ci, Vector2(-0.4, -0.15), Vector2(0.4, -0.15), c, 0.07, al)

static func _flatfood(ci, a, b, c, al, kind: String) -> void:
	match kind:
		"crepe":
			_poly(ci, [Vector2(0, -0.8), Vector2(0.85, 0.4), Vector2(-0.85, 0.4)], a, al)
			_ln(ci, Vector2(-0.4, 0.1), Vector2(0.4, 0.1), b, 0.07, al)
			_circ(ci, Vector2(0.0, -0.1), 0.15, c, al)
		"bun":
			_poly(ci, _ell(Vector2(0, 0.1), 0.8, 0.6, 14), a, al)
			_poly(ci, [Vector2(-0.2, -0.45), Vector2(0.2, -0.45), Vector2(0.0, -0.15)], c, al, false)
			_ln(ci, Vector2(-0.4, 0.3), Vector2(0.4, 0.3), b, 0.06, al)
		_:
			_poly(ci, [Vector2(-0.75, -0.55), Vector2(0.75, -0.55), Vector2(0.75, 0.5), Vector2(-0.75, 0.5)], a, al)
			_poly(ci, [Vector2(-0.6, -0.4), Vector2(0.6, -0.4), Vector2(0.55, 0.0), Vector2(0.3, 0.3), Vector2(0.0, 0.05), Vector2(-0.3, 0.35), Vector2(-0.6, 0.0)], c, al, false)

static func _skewer(ci, a, b, c, al) -> void:
	_ln(ci, Vector2(-0.8, 0.8), Vector2(0.8, -0.8), b, 0.1, al, true)
	for i in 3:
		var p := Vector2(-0.35, 0.35) + Vector2(0.35, -0.35) * i
		_circ(ci, p, 0.3, a if i != 1 else c, al)

static func _bandage(ci, a, b, c, al) -> void:
	_poly(ci, [Vector2(-0.85, -0.3), Vector2(0.85, -0.3), Vector2(0.85, 0.3), Vector2(-0.85, 0.3)], a, al)
	_rect(ci, Rect2(-0.3, -0.3, 0.6, 0.6), b, al, false)
	_rect(ci, Rect2(-0.08, -0.22, 0.16, 0.44), c, al, false)
	_rect(ci, Rect2(-0.22, -0.08, 0.44, 0.16), c, al, false)

static func _toolbox(ci, a, b, c, al) -> void:
	_rect(ci, Rect2(-0.85, -0.3, 1.7, 1.0), a, al)
	ci.draw_arc(Vector2(0, -0.3), 0.4, PI, TAU, 10, _c(OUTLINE, al), 0.2, true)
	ci.draw_arc(Vector2(0, -0.3), 0.4, PI, TAU, 10, _c(c, al), 0.1, true)
	_rect(ci, Rect2(-0.85, 0.0, 1.7, 0.18), b, al, false)
	_rect(ci, Rect2(-0.12, -0.05, 0.24, 0.28), c, al)

static func _potion(ci, a, b, c, al) -> void:
	_rect(ci, Rect2(-0.2, -0.85, 0.4, 0.2), Color("#A9743F"), al)
	_poly(ci, [Vector2(-0.18, -0.65), Vector2(0.18, -0.65), Vector2(0.2, -0.25), Vector2(0.7, 0.45), Vector2(0.55, 0.8), Vector2(-0.55, 0.8), Vector2(-0.7, 0.45), Vector2(-0.2, -0.25)], Color(1, 1, 1, 0.35), al)
	_poly(ci, [Vector2(-0.55, 0.1), Vector2(-0.3, 0.2), Vector2(0.0, 0.1), Vector2(0.3, 0.2), Vector2(0.62, 0.1), Vector2(0.68, 0.45), Vector2(0.52, 0.76), Vector2(-0.52, 0.76), Vector2(-0.68, 0.45)], a, al, false)
	_circ(ci, Vector2(-0.2, 0.45), 0.08, c, al, false)
	_circ(ci, Vector2(0.15, 0.3), 0.06, c, al, false)

static func _raft(ci, a, b, c, al) -> void:
	for i in 4:
		_rect(ci, Rect2(-0.8 + 0.4 * i, -0.6, 0.36, 1.2), a if i % 2 == 0 else c, al)
	_ln(ci, Vector2(-0.85, -0.25), Vector2(0.85, -0.25), b, 0.1, al, true)
	_ln(ci, Vector2(-0.85, 0.3), Vector2(0.85, 0.3), b, 0.1, al, true)

static func _sleepingbag(ci, a, b, c, al) -> void:
	_poly(ci, [Vector2(-0.85, -0.3), Vector2(0.5, -0.3), Vector2(0.85, 0.0), Vector2(0.5, 0.3), Vector2(-0.85, 0.3)], a, al)
	_poly(ci, _ell(Vector2(0.55, 0.0), 0.28, 0.28, 10), c, al)
	_ln(ci, Vector2(-0.6, -0.3), Vector2(-0.6, 0.3), b, 0.07, al)
	_ln(ci, Vector2(-0.2, -0.3), Vector2(-0.2, 0.3), b, 0.07, al)

static func _sign(ci, a, b, c, al) -> void:
	_rect(ci, Rect2(-0.1, 0.0, 0.2, 0.85), b, al)
	_rect(ci, Rect2(-0.8, -0.75, 1.6, 0.85), a, al)
	_ln(ci, Vector2(-0.5, -0.45), Vector2(0.5, -0.45), c, 0.08, al)
	_ln(ci, Vector2(-0.5, -0.2), Vector2(0.3, -0.2), c, 0.08, al)

static func _bed(ci, a, b, c, al) -> void:
	_rect(ci, Rect2(-0.85, 0.15, 1.7, 0.2), b, al)
	_rect(ci, Rect2(-0.85, -0.5, 0.18, 1.2), b, al)
	_rect(ci, Rect2(0.67, -0.1, 0.18, 0.8), b, al)
	_rect(ci, Rect2(-0.65, -0.1, 1.3, 0.3), c, al)
	_poly(ci, [Vector2(-0.6, -0.28), Vector2(-0.15, -0.28), Vector2(-0.15, -0.05), Vector2(-0.6, -0.05)], Color.WHITE, al)

static func _build(ci, kind: String, a, b, c, al) -> void:
	match kind:
		"floor":
			_poly(ci, [Vector2(-0.4, -0.5), Vector2(0.85, -0.5), Vector2(0.45, 0.35), Vector2(-0.85, 0.35)], a, al)
			_ln(ci, Vector2(-0.1, -0.5), Vector2(-0.5, 0.35), b, 0.06, al)
			_ln(ci, Vector2(0.3, -0.5), Vector2(-0.1, 0.35), b, 0.06, al)
			_rect(ci, Rect2(-0.85, 0.35, 1.3, 0.2), b, al)
		"wall":
			_rect(ci, Rect2(-0.8, -0.7, 1.6, 1.4), a, al)
			for y in [-0.25, 0.2]: _ln(ci, Vector2(-0.8, y), Vector2(0.8, y), b, 0.07, al)
			_ln(ci, Vector2(-0.2, -0.7), Vector2(-0.2, -0.25), b, 0.07, al)
			_ln(ci, Vector2(0.3, -0.25), Vector2(0.3, 0.2), b, 0.07, al)
		"door":
			_rect(ci, Rect2(-0.5, -0.85, 1.0, 1.7), a, al)
			_rect(ci, Rect2(-0.3, -0.65, 0.6, 0.55), b, al, false)
			_circ(ci, Vector2(0.28, 0.2), 0.09, c, al)
		"roof":
			_poly(ci, [Vector2(-0.9, 0.5), Vector2(0.0, -0.7), Vector2(0.9, 0.5)], a, al)
			for y in [-0.2, 0.1, 0.4]: _ln(ci, Vector2(-0.35 - (y + 0.2) * 0.5, y), Vector2(0.35 + (y + 0.2) * 0.5, y), b, 0.07, al)
		_:
			_poly(ci, [Vector2(-0.85, 0.7), Vector2(-0.85, 0.3), Vector2(-0.45, 0.3), Vector2(-0.45, -0.1), Vector2(-0.05, -0.1), Vector2(-0.05, -0.5), Vector2(0.4, -0.5), Vector2(0.4, -0.8), Vector2(0.85, -0.8), Vector2(0.85, 0.7)], a, al)
			_ln(ci, Vector2(-0.85, 0.3), Vector2(-0.45, 0.3), c, 0.08, al)
			_ln(ci, Vector2(-0.45, -0.1), Vector2(-0.05, -0.1), c, 0.08, al)

static func _basket(ci, a, b, c, al) -> void:
	ci.draw_arc(Vector2(0, -0.1), 0.65, PI, TAU, 12, _c(OUTLINE, al), 0.22, true)
	ci.draw_arc(Vector2(0, -0.1), 0.65, PI, TAU, 12, _c(b, al), 0.1, true)
	_poly(ci, [Vector2(-0.85, -0.1), Vector2(0.85, -0.1), Vector2(0.6, 0.75), Vector2(-0.6, 0.75)], a, al)
	for i in 3: _ln(ci, Vector2(-0.7 + 0.15 * i, 0.15 + 0.2 * i), Vector2(0.7 - 0.15 * i, 0.15 + 0.2 * i), c, 0.06, al)
	_circ(ci, Vector2(-0.2, -0.3), 0.18, Color("#D23A3A"), al)
	_circ(ci, Vector2(0.2, -0.28), 0.16, Color("#F2B22E"), al)

static func _torch(ci, a, b, c, al) -> void:
	_ln(ci, Vector2(0, 0.9), Vector2(0, -0.15), a, 0.22, al, true)
	_poly(ci, [Vector2(0, -0.95), Vector2(0.35, -0.5), Vector2(0.3, -0.1), Vector2(-0.3, -0.1), Vector2(-0.35, -0.5)], c, al)
	_poly(ci, [Vector2(0, -0.6), Vector2(0.17, -0.3), Vector2(0.0, -0.15), Vector2(-0.17, -0.3)], Color("#FFE08A"), al, false)

static func _rod(ci, a, b, c, al) -> void:
	_ln(ci, Vector2(-0.7, 0.8), Vector2(0.6, -0.8), a, 0.14, al, true)
	ci.draw_polyline(PackedVector2Array([Vector2(0.6, -0.8), Vector2(0.8, -0.2), Vector2(0.75, 0.3)]), _c(c, al), 0.05, true)
	_circ(ci, Vector2(0.75, 0.38), 0.1, Color("#D23A3A"), al)
	_circ(ci, Vector2(-0.3, 0.35), 0.15, b, al)

static func _compass(ci, a, b, c, al) -> void:
	_circ(ci, Vector2.ZERO, 0.85, a, al)
	_circ(ci, Vector2.ZERO, 0.65, Color("#F2EEDD"), al)
	_poly(ci, [Vector2(0, -0.55), Vector2(0.14, 0.0), Vector2(-0.14, 0.0)], c, al)
	_poly(ci, [Vector2(0, 0.55), Vector2(0.14, 0.0), Vector2(-0.14, 0.0)], b, al)

static func _trap(ci, a, b, c, al) -> void:
	_rect(ci, Rect2(-0.85, 0.35, 1.7, 0.25), b, al)
	for i in 5:
		var x := -0.7 + 0.35 * i
		_poly(ci, [Vector2(x - 0.16, 0.35), Vector2(x, -0.4), Vector2(x + 0.16, 0.35)], a, al)
	_circ(ci, Vector2(0, 0.47), 0.1, c, al)

static func _snare(ci, a, b, c, al) -> void:
	ci.draw_arc(Vector2(0, 0.1), 0.6, 0.0, TAU, 20, _c(OUTLINE, al), 0.2, true)
	ci.draw_arc(Vector2(0, 0.1), 0.6, 0.0, TAU, 20, _c(a, al), 0.1, true)
	_ln(ci, Vector2(0.0, -0.5), Vector2(0.0, -0.9), a, 0.1, al, true)
	_poly(ci, [Vector2(-0.12, 0.7), Vector2(0.12, 0.7), Vector2(0.0, 0.95)], b, al)

static func _lens(ci, a, b, c, al) -> void:
	_circ(ci, Vector2(-0.1, -0.1), 0.62, b, al)
	_circ(ci, Vector2(-0.1, -0.1), 0.45, a, al, false)
	_ln(ci, Vector2(0.35, 0.35), Vector2(0.8, 0.8), b, 0.2, al, true)
	_ln(ci, Vector2(-0.4, -0.3), Vector2(-0.2, -0.45), c, 0.08, al)

static func _collar(ci, a, b, c, al) -> void:
	ci.draw_arc(Vector2(0, 0), 0.65, 0.0, TAU, 20, _c(OUTLINE, al), 0.34, true)
	ci.draw_arc(Vector2(0, 0), 0.65, 0.0, TAU, 20, _c(a, al), 0.2, true)
	_circ(ci, Vector2(0, 0.65), 0.2, c, al)

static func _pack(ci, a, b, c, al) -> void:
	_poly(ci, [Vector2(-0.6, -0.5), Vector2(-0.3, -0.85), Vector2(0.3, -0.85), Vector2(0.6, -0.5), Vector2(0.7, 0.7), Vector2(-0.7, 0.7)], a, al)
	_rect(ci, Rect2(-0.45, 0.05, 0.9, 0.5), b, al)
	_rect(ci, Rect2(-0.1, 0.18, 0.2, 0.18), c, al)
	_ln(ci, Vector2(-0.45, -0.4), Vector2(0.45, -0.4), c, 0.07, al)

static func _amulet(ci, a, b, c, al) -> void:
	ci.draw_polyline(PackedVector2Array([Vector2(-0.7, -0.9), Vector2(-0.3, -0.2), Vector2(0.3, -0.2), Vector2(0.7, -0.9)]), _c(OUTLINE, al), 0.16, true)
	ci.draw_polyline(PackedVector2Array([Vector2(-0.7, -0.9), Vector2(-0.3, -0.2), Vector2(0.3, -0.2), Vector2(0.7, -0.9)]), _c(a, al), 0.07, true)
	_poly(ci, [Vector2(0, -0.2), Vector2(0.45, 0.25), Vector2(0, 0.85), Vector2(-0.45, 0.25)], a, al)
	_poly(ci, [Vector2(0, 0.0), Vector2(0.22, 0.25), Vector2(0, 0.55), Vector2(-0.22, 0.25)], c, al)

static func _ring(ci, a, b, c, al) -> void:
	ci.draw_arc(Vector2(0, 0.2), 0.55, 0.0, TAU, 20, _c(OUTLINE, al), 0.3, true)
	ci.draw_arc(Vector2(0, 0.2), 0.55, 0.0, TAU, 20, _c(a, al), 0.16, true)
	_poly(ci, [Vector2(0, -0.75), Vector2(0.3, -0.5), Vector2(0, -0.2), Vector2(-0.3, -0.5)], c, al)

# ---------- weapons & tools (drawn pointing up; ItemIcons.spec tilts them) ----------
static func _handle(ci, col: Color, al: float, y0 := 0.9, y1 := -0.2) -> void:
	_ln(ci, Vector2(0, y0), Vector2(0, y1), col, 0.2, al, true)

static func _sword(ci, kind: String, a, b, c, al) -> void:
	var w := 0.2 if kind != "blade" else 0.3
	var tip := -1.05
	if kind == "knife": tip = -0.65
	if kind == "saber":
		_poly(ci, [Vector2(-0.1, 0.2), Vector2(0.05, -0.5), Vector2(0.4, -1.0), Vector2(0.2, -0.45), Vector2(0.2, 0.2)], a, al)
	else:
		_poly(ci, [Vector2(-w, 0.2), Vector2(-w, tip + 0.35), Vector2(0, tip), Vector2(w, tip + 0.35), Vector2(w, 0.2)], a, al)
		_ln(ci, Vector2(0, 0.1), Vector2(0, tip + 0.3), a.lightened(0.5), 0.05, al)
	_rect(ci, Rect2(-0.42, 0.2, 0.84, 0.16), b, al)
	_ln(ci, Vector2(0, 0.36), Vector2(0, 0.8), c, 0.18, al, true)
	_circ(ci, Vector2(0, 0.88), 0.12, b, al)

static func _spear(ci, a, b, c, al) -> void:
	_ln(ci, Vector2(0, 0.95), Vector2(0, -0.45), b, 0.14, al, true)
	_poly(ci, [Vector2(0, -1.05), Vector2(0.24, -0.45), Vector2(0, -0.35), Vector2(-0.24, -0.45)], a, al)
	_ln(ci, Vector2(0, -0.85), Vector2(0, -0.5), c, 0.05, al)
	_ln(ci, Vector2(-0.12, -0.3), Vector2(0.12, -0.3), c, 0.1, al)

static func _axe(ci, a, b, c, al, war: bool) -> void:
	_ln(ci, Vector2(0, 0.95), Vector2(0, -0.8), b, 0.15, al, true)
	_poly(ci, [Vector2(0.05, -0.85), Vector2(0.75, -0.95), Vector2(0.65, -0.2), Vector2(0.05, -0.35)], a, al)
	_ln(ci, Vector2(0.65, -0.9), Vector2(0.58, -0.25), c, 0.07, al)
	if war:
		_poly(ci, [Vector2(-0.05, -0.85), Vector2(-0.75, -0.95), Vector2(-0.65, -0.2), Vector2(-0.05, -0.35)], a, al)
		_ln(ci, Vector2(-0.65, -0.9), Vector2(-0.58, -0.25), c, 0.07, al)

static func _pickaxe(ci, a, b, c, al) -> void:
	_ln(ci, Vector2(0, 0.95), Vector2(0, -0.6), b, 0.15, al, true)
	var pts := PackedVector2Array([Vector2(-0.85, -0.2), Vector2(-0.4, -0.7), Vector2(0, -0.78), Vector2(0.4, -0.7), Vector2(0.85, -0.2)])
	ci.draw_polyline(pts, _c(OUTLINE, al), 0.3, true)
	ci.draw_polyline(pts, _c(a, al), 0.17, true)
	_ln(ci, Vector2(-0.3, -0.68), Vector2(0.2, -0.72), c, 0.05, al)

static func _sickle(ci, a, b, c, al) -> void:
	_ln(ci, Vector2(0, 0.95), Vector2(0, 0.1), b, 0.15, al, true)
	var pts := PackedVector2Array()
	for i in 11:
		var an := -PI * 0.5 + (PI * 1.25) * i / 10.0
		pts.append(Vector2(0.1, -0.35) + Vector2(cos(an), sin(an)) * 0.65)
	ci.draw_polyline(pts, _c(OUTLINE, al), 0.28, true)
	ci.draw_polyline(pts, _c(a, al), 0.14, true)

static func _club(ci, a, b, c, al, stone: bool) -> void:
	_ln(ci, Vector2(0, 0.95), Vector2(0, -0.1), a.darkened(0.2) if stone else a, 0.18, al, true)
	if stone:
		_poly(ci, [Vector2(-0.5, -0.45), Vector2(-0.25, -0.9), Vector2(0.25, -0.95), Vector2(0.55, -0.55), Vector2(0.4, -0.1), Vector2(-0.3, -0.1)], a, al)
		_ln(ci, Vector2(-0.2, -0.7), Vector2(0.15, -0.65), c, 0.07, al)
	else:
		_poly(ci, [Vector2(-0.3, -0.1), Vector2(-0.4, -0.7), Vector2(-0.2, -0.95), Vector2(0.2, -0.95), Vector2(0.4, -0.7), Vector2(0.3, -0.1)], a, al)
		for p in [Vector2(-0.2, -0.6), Vector2(0.2, -0.4), Vector2(0.0, -0.8)]: _circ(ci, p, 0.05, b, al, false)

static func _bow(ci, kind: String, a, b, c, al) -> void:
	if kind == "crossbow":
		_rect(ci, Rect2(-0.1, -0.5, 0.2, 1.4), b, al)
		var arc := PackedVector2Array([Vector2(-0.85, -0.2), Vector2(-0.45, -0.55), Vector2(0, -0.45), Vector2(0.45, -0.55), Vector2(0.85, -0.2)])
		ci.draw_polyline(arc, _c(OUTLINE, al), 0.28, true)
		ci.draw_polyline(arc, _c(a, al), 0.15, true)
		_ln(ci, Vector2(-0.85, -0.2), Vector2(0, 0.1), c, 0.04, al)
		_ln(ci, Vector2(0.85, -0.2), Vector2(0, 0.1), c, 0.04, al)
		return
	var pts := PackedVector2Array()
	var span := 1.0 if kind == "bow" else 1.2
	for i in 13:
		var t := -span + 2.0 * span * i / 12.0
		pts.append(Vector2(-0.5 * (1.0 - t * t / (span * span)) + 0.45, t * 0.85))
	ci.draw_polyline(pts, _c(OUTLINE, al), 0.3 if kind == "greatbow" else 0.26, true)
	ci.draw_polyline(pts, _c(a, al), 0.17 if kind == "greatbow" else 0.14, true)
	_ln(ci, pts[0], pts[12], c, 0.04, al)
	if kind == "greatbow": _circ(ci, Vector2(-0.05, 0.0), 0.12, b, al)

static func _arrow(ci, a, b, c, al, bolt: bool) -> void:
	var l := 0.85 if not bolt else 0.65
	_ln(ci, Vector2(0.6, 0.85) * (l / 0.85) , Vector2(-0.5, -0.65) * (l / 0.85), b, 0.1, al, true)
	_poly(ci, [Vector2(0, -1.0), Vector2(0.2, -0.55), Vector2(-0.2, -0.55)], a, al)
	for off in [0.0, 0.25]:
		_poly(ci, [Vector2(0.0, 0.85 - off), Vector2(-0.22, 0.55 - off), Vector2(0.0, 0.62 - off)], c, al)
		_poly(ci, [Vector2(0.0, 0.85 - off), Vector2(0.22, 0.55 - off), Vector2(0.0, 0.62 - off)], c.darkened(0.1), al)

static func _shield(ci, a, b, c, al) -> void:
	_poly(ci, [Vector2(-0.7, -0.75), Vector2(0.0, -0.9), Vector2(0.7, -0.75), Vector2(0.7, 0.05), Vector2(0.0, 0.95), Vector2(-0.7, 0.05)], a, al)
	_poly(ci, [Vector2(0.0, -0.9), Vector2(0.7, -0.75), Vector2(0.7, 0.05), Vector2(0.0, 0.95)], a.darkened(0.2), al, false)
	_ln(ci, Vector2(0, -0.8), Vector2(0, 0.8), c, 0.1, al)
	_ln(ci, Vector2(-0.6, -0.25), Vector2(0.6, -0.25), c, 0.1, al)
	_circ(ci, Vector2(0, -0.25), 0.14, b, al)

static func _gauntlets(ci, a, b, c, al) -> void:
	_poly(ci, [Vector2(-0.45, -0.1), Vector2(-0.55, -0.7), Vector2(-0.3, -0.8), Vector2(-0.1, -0.7), Vector2(0.0, -0.8), Vector2(0.2, -0.7), Vector2(0.35, -0.75), Vector2(0.5, -0.1), Vector2(0.45, 0.3), Vector2(0.55, 0.85), Vector2(-0.55, 0.85), Vector2(-0.45, 0.3)], a, al)
	_rect(ci, Rect2(-0.55, 0.3, 1.1, 0.2), b, al)
	for x in [-0.25, 0.0, 0.25]: _ln(ci, Vector2(x, -0.65), Vector2(x, -0.2), c, 0.05, al)

static func _cloak(ci, a, b, c, al) -> void:
	_poly(ci, [Vector2(-0.4, -0.8), Vector2(0.4, -0.8), Vector2(0.9, 0.85), Vector2(0.4, 0.7), Vector2(0.0, 0.85), Vector2(-0.4, 0.7), Vector2(-0.9, 0.85)], a, al)
	_poly(ci, [Vector2(-0.4, -0.8), Vector2(0.4, -0.8), Vector2(0.25, -0.5), Vector2(-0.25, -0.5)], b, al)
	_circ(ci, Vector2(0, -0.5), 0.1, c, al)

static func _crown(ci, a, b, c, al) -> void:
	_poly(ci, [Vector2(-0.85, 0.5), Vector2(-0.85, -0.5), Vector2(-0.4, 0.0), Vector2(0.0, -0.7), Vector2(0.4, 0.0), Vector2(0.85, -0.5), Vector2(0.85, 0.5)], a, al)
	_rect(ci, Rect2(-0.85, 0.3, 1.7, 0.25), b, al)
	for p in [Vector2(-0.85, -0.55), Vector2(0.0, -0.75), Vector2(0.85, -0.55)]: _circ(ci, p, 0.11, c, al)
	_circ(ci, Vector2(0, 0.0), 0.12, Color("#D23A3A"), al)

static func _hood(ci, kind: String, a, b, c, al) -> void:
	if kind == "cap":
		_poly(ci, [Vector2(-0.8, 0.3), Vector2(-0.6, -0.3), Vector2(-0.1, -0.7), Vector2(0.5, -0.45), Vector2(0.8, 0.3)], a, al)
		_rect(ci, Rect2(-0.85, 0.25, 1.7, 0.2), b, al)
		return
	_poly(ci, [Vector2(-0.7, 0.8), Vector2(-0.75, -0.2), Vector2(-0.3, -0.85), Vector2(0.3, -0.85), Vector2(0.75, -0.2), Vector2(0.7, 0.8), Vector2(0.4, 0.5), Vector2(0.35, 0.0), Vector2(-0.35, 0.0), Vector2(-0.4, 0.5)], a, al)
	_poly(ci, [Vector2(-0.35, 0.0), Vector2(0.35, 0.0), Vector2(0.3, 0.45), Vector2(-0.3, 0.45)], Color(0.08, 0.07, 0.10), al, false)
	if kind == "coif": _ln(ci, Vector2(-0.5, -0.3), Vector2(0.5, -0.3), c, 0.07, al)

static func _helm(ci, a, b, c, al) -> void:
	_poly(ci, [Vector2(-0.75, 0.8), Vector2(-0.8, -0.2), Vector2(-0.4, -0.75), Vector2(0.0, -0.9), Vector2(0.4, -0.75), Vector2(0.8, -0.2), Vector2(0.75, 0.8), Vector2(0.4, 0.8), Vector2(0.35, 0.15), Vector2(-0.35, 0.15), Vector2(-0.4, 0.8)], a, al)
	_poly(ci, [Vector2(-0.45, -0.05), Vector2(0.45, -0.05), Vector2(0.4, 0.15), Vector2(-0.4, 0.15)], Color(0.08, 0.07, 0.10), al, false)
	_ln(ci, Vector2(0, -0.9), Vector2(0, -0.05), c, 0.1, al)
	_ln(ci, Vector2(-0.55, -0.4), Vector2(-0.3, -0.6), Color(1, 1, 1, 0.6), 0.06, al)

static func _boots(ci, a, b, c, al) -> void:
	_poly(ci, [Vector2(-0.35, -0.8), Vector2(0.25, -0.8), Vector2(0.3, 0.1), Vector2(0.85, 0.35), Vector2(0.85, 0.75), Vector2(-0.4, 0.75)], a, al)
	_rect(ci, Rect2(-0.4, 0.6, 1.25, 0.18), b, al, false)
	_rect(ci, Rect2(-0.38, -0.8, 0.66, 0.2), c, al, false)
	for y in [-0.3, 0.0]: _ln(ci, Vector2(-0.1, y), Vector2(0.15, y), c, 0.05, al)

static func _legs(ci, a, b, c, al) -> void:
	_poly(ci, [Vector2(-0.7, -0.8), Vector2(0.7, -0.8), Vector2(0.75, 0.85), Vector2(0.15, 0.85), Vector2(0.0, -0.1), Vector2(-0.15, 0.85), Vector2(-0.75, 0.85)], a, al)
	_rect(ci, Rect2(-0.7, -0.8, 1.4, 0.2), b, al, false)
	_circ(ci, Vector2(-0.4, 0.2), 0.1, c, al, false)
	_circ(ci, Vector2(0.4, 0.2), 0.1, c, al, false)

static func _chest(ci, a, b, c, al) -> void:
	_poly(ci, [Vector2(-0.35, -0.8), Vector2(-0.9, -0.5), Vector2(-0.8, -0.05), Vector2(-0.55, -0.15), Vector2(-0.55, 0.85), Vector2(0.55, 0.85), Vector2(0.55, -0.15), Vector2(0.8, -0.05), Vector2(0.9, -0.5), Vector2(0.35, -0.8), Vector2(0.0, -0.55)], a, al)
	_ln(ci, Vector2(0, -0.5), Vector2(0, 0.8), b, 0.07, al)
	_rect(ci, Rect2(-0.55, 0.5, 1.1, 0.16), b, al, false)
	_ln(ci, Vector2(-0.35, -0.2), Vector2(0.35, -0.2), c, 0.06, al)

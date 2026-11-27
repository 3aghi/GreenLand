# STATUS: DONE
# PHASE: 9
# DEPENDS: ui/item_icon_shapes.gd
# SPEC: One dedicated, multi-colour icon per building (build menu). Original generic silhouettes drawn with CanvasItem primitives.
#   Tier colours: wood / stone / royal. Call BuildingIcons.draw(ci, building_id, centre, half, alpha) from inside _draw().
#   UiIcons.draw understands the kind string "building:<id>".
class_name BuildingIcons
extends RefCounted

const S := preload("res://src/ui/item_icon_shapes.gd")
const KNOWN := ["campfire", "workbench", "furnace", "garden", "well", "water_pump", "hut", "storage_chest", "animal_pen", "dock", "wood_foundation",
	"wood_wall", "wood_roof", "wood_door", "anvil", "bed", "stone_wall", "fence", "crop_field", "mill", "alchemy_table", "beacon",
	"hearth_cornerstone", "aquarium", "sleeping_bag", "home_sign", "portal_shop", "map_portal", "window_wood", "boat_dock", "boss_altar",
	"dungeon_door", "dungeon_exit", "dungeon_entrance", "vessel_skiff", "vessel_sloop", "vessel_galleon", "vessel_steam_car",
	"vessel_airship", "gl_cooking_pot", "kitchen_range", "rune_table", "gl_greenhouse", "gl_animal_trough", "gl_pet_house", "gl_trophy_stand", "production_basket", "garden_lantern_post", "flower_planter", "stone_fountain", "banner_pole"]

static func tier(id: String) -> Array:
	if id.ends_with("_royal"): return [Color("#8E5CC9"), Color("#4E2E7E"), Color("#F2C94C")]
	if id.ends_with("_stone") or id.begins_with("stone_"): return [Color("#9A9A92"), Color("#686861"), Color("#C7C7BE")]
	return [Color("#C4905A"), Color("#8A5E34"), Color("#E3BE8B")]

## True when the id has a dedicated painter (piece families floor/wall/door/roof/stairs/window are handled by tier).
static func has_icon(id: String) -> bool:
	return KNOWN.has(id) or _piece(id) != ""

static func _piece(id: String) -> String:
	for k in ["floor", "wall", "door", "roof", "stairs", "window"]:
		if id.begins_with(k + "_") or id.ends_with("_" + k): return k
	return ""

static func draw(ci: CanvasItem, id: String, centre: Vector2, half: float, al: float = 1.0) -> void:
	ci.draw_set_transform(centre, 0.0, Vector2.ONE * half)
	var t := tier(id)
	var a: Color = t[0]; var b: Color = t[1]; var c: Color = t[2]
	var piece := _piece(id)
	if piece != "" and not KNOWN.has(id): _piece_icon(ci, piece, a, b, c, al)
	else: _paint(ci, id, a, b, c, al)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

static func _piece_icon(ci, piece: String, a, b, c, al) -> void:
	match piece:
		"floor": S._poly(ci, [Vector2(-0.9, 0.2), Vector2(0.0, -0.3), Vector2(0.9, 0.2), Vector2(0.0, 0.7)], a, al); S._ln(ci, Vector2(-0.45, -0.05), Vector2(0.45, 0.45), b, 0.05, al); S._ln(ci, Vector2(0.45, -0.05), Vector2(-0.45, 0.45), b, 0.05, al)
		"wall": S._rect(ci, Rect2(-0.8, -0.7, 1.6, 1.4), a, al); for y in [-0.25, 0.2]: S._ln(ci, Vector2(-0.8, y), Vector2(0.8, y), b, 0.06, al)
		"door": S._rect(ci, Rect2(-0.5, -0.85, 1.0, 1.7), a, al); S._rect(ci, Rect2(-0.32, -0.65, 0.64, 1.5), b, al, false); S._circ(ci, Vector2(0.28, 0.1), 0.08, c, al)
		"roof": S._poly(ci, [Vector2(-0.95, 0.55), Vector2(0.0, -0.75), Vector2(0.95, 0.55)], a, al); S._ln(ci, Vector2(-0.45, 0.0), Vector2(0.45, 0.0), b, 0.06, al)
		"stairs": for i in 4: S._rect(ci, Rect2(-0.8 + i * 0.4, 0.5 - i * 0.35, 0.4 + 0.0, 0.35 + i * 0.35), a if i % 2 == 0 else c, al)
		"window": S._rect(ci, Rect2(-0.65, -0.65, 1.3, 1.3), a, al); S._rect(ci, Rect2(-0.45, -0.45, 0.9, 0.9), Color("#9FD8F2"), al); S._ln(ci, Vector2(0, -0.45), Vector2(0, 0.45), a, 0.07, al); S._ln(ci, Vector2(-0.45, 0), Vector2(0.45, 0), a, 0.07, al)

static func _house(ci, a, b, c, al, door := true) -> void:
	S._rect(ci, Rect2(-0.7, -0.1, 1.4, 0.85), a, al)
	S._poly(ci, [Vector2(-0.9, -0.05), Vector2(0.0, -0.8), Vector2(0.9, -0.05)], b, al)
	if door: S._rect(ci, Rect2(-0.17, 0.2, 0.34, 0.55), c, al)

static func _boat(ci, hull: Color, sail: Color, trim: Color, al, mast := true) -> void:
	S._poly(ci, [Vector2(-0.9, 0.2), Vector2(0.9, 0.2), Vector2(0.6, 0.7), Vector2(-0.6, 0.7)], hull, al)
	if mast:
		S._ln(ci, Vector2(0, 0.2), Vector2(0, -0.8), trim, 0.07, al, true)
		S._poly(ci, [Vector2(0.05, -0.75), Vector2(0.7, 0.1), Vector2(0.05, 0.1)], sail, al)

static func _paint(ci, id: String, a, b, c, al) -> void:
	match id:
		"campfire":
			for s in [-1.0, 1.0]: S._ln(ci, Vector2(-0.7 * s, 0.6), Vector2(0.7 * s, 0.35), Color("#8A5E34"), 0.16, al, true)
			S._poly(ci, [Vector2(-0.4, 0.4), Vector2(-0.25, -0.2), Vector2(0.0, -0.8), Vector2(0.25, -0.2), Vector2(0.4, 0.4)], Color("#F2762E"), al)
			S._poly(ci, [Vector2(-0.2, 0.4), Vector2(0.0, -0.2), Vector2(0.2, 0.4)], Color("#FFD86B"), al, false)
		"workbench":
			S._rect(ci, Rect2(-0.9, -0.2, 1.8, 0.3), a, al); S._rect(ci, Rect2(-0.75, 0.1, 0.2, 0.7), b, al); S._rect(ci, Rect2(0.55, 0.1, 0.2, 0.7), b, al)
			S._ln(ci, Vector2(-0.2, -0.3), Vector2(0.4, -0.75), Color("#B9C6D3"), 0.1, al, true)
		"furnace":
			S._rect(ci, Rect2(-0.7, -0.5, 1.4, 1.3), Color("#8F8F86"), al); S._rect(ci, Rect2(-0.3, 0.05, 0.6, 0.55), Color("#F2762E"), al); S._rect(ci, Rect2(-0.25, -0.95, 0.5, 0.45), Color("#686861"), al)
		"garden", "crop_field":
			S._poly(ci, [Vector2(-0.95, 0.5), Vector2(-0.6, -0.3), Vector2(0.6, -0.3), Vector2(0.95, 0.5)], Color("#6B4A2F"), al)
			for x in [-0.5, 0.0, 0.5]: S._ln(ci, Vector2(x, 0.35), Vector2(x, -0.1), Color("#4F9A3A") if id == "garden" else Color("#E3CE5A"), 0.1, al); S._circ(ci, Vector2(x, -0.15), 0.14, Color("#6FC24A") if id == "garden" else Color("#F2D24B"), al)
		"well":
			S._rect(ci, Rect2(-0.6, 0.0, 1.2, 0.75), Color("#9A9A92"), al); S._rect(ci, Rect2(-0.45, 0.1, 0.9, 0.2), Color("#4A9BD9"), al, false)
			S._ln(ci, Vector2(-0.6, 0.0), Vector2(-0.6, -0.7), a, 0.1, al); S._ln(ci, Vector2(0.6, 0.0), Vector2(0.6, -0.7), a, 0.1, al); S._poly(ci, [Vector2(-0.85, -0.65), Vector2(0, -0.95), Vector2(0.85, -0.65)], b, al)
		"water_pump":
			S._rect(ci, Rect2(-0.35, -0.1, 0.7, 0.8), Color("#6E7378"), al); S._ln(ci, Vector2(0, -0.1), Vector2(0, -0.8), Color("#8A8F94"), 0.22, al)
			S._ln(ci, Vector2(0, -0.8), Vector2(0.7, -0.8), Color("#8A8F94"), 0.18, al); S._ln(ci, Vector2(0.7, -0.8), Vector2(0.7, -0.35), Color("#4A9BD9"), 0.12, al)
		"hut": _house(ci, a, Color("#B98A3E"), c, al)
		"storage_chest":
			S._rect(ci, Rect2(-0.8, -0.1, 1.6, 0.8), a, al); S._poly(ci, [Vector2(-0.8, -0.1), Vector2(-0.6, -0.55), Vector2(0.6, -0.55), Vector2(0.8, -0.1)], b, al); S._rect(ci, Rect2(-0.1, -0.1, 0.2, 0.3), Color("#F2C94C"), al)
		"animal_pen", "fence":
			for x in [-0.75, -0.25, 0.25, 0.75]: S._rect(ci, Rect2(x - 0.07, -0.5, 0.14, 1.2), a, al)
			for y in [-0.2, 0.3]: S._ln(ci, Vector2(-0.85, y), Vector2(0.85, y), b, 0.1, al, true)
			if id == "animal_pen": S._circ(ci, Vector2(0.0, 0.1), 0.2, Color("#F1E9DD"), al)
		"dock", "boat_dock":
			for i in 4: S._rect(ci, Rect2(-0.9 + i * 0.46, -0.1, 0.4, 0.55), a, al)
			for x in [-0.8, 0.8]: S._rect(ci, Rect2(x - 0.07, 0.3, 0.14, 0.5), b, al)
			S._ln(ci, Vector2(-1.0, 0.7), Vector2(1.0, 0.7), Color("#4A9BD9"), 0.12, al)
			if id == "boat_dock": S._poly(ci, [Vector2(-0.35, -0.25), Vector2(0.35, -0.25), Vector2(0.2, -0.05), Vector2(-0.2, -0.05)], Color("#F2EEE4"), al)
		"wood_foundation": S._poly(ci, [Vector2(-0.9, 0.1), Vector2(0.0, -0.4), Vector2(0.9, 0.1), Vector2(0.0, 0.6)], a, al); S._poly(ci, [Vector2(-0.9, 0.1), Vector2(0.0, 0.6), Vector2(0.0, 0.85), Vector2(-0.9, 0.35)], b, al)
		"wood_wall": _piece_icon(ci, "wall", a, b, c, al)
		"wood_roof": _piece_icon(ci, "roof", a, b, c, al)
		"wood_door": _piece_icon(ci, "door", a, b, c, al)
		"stone_wall": _piece_icon(ci, "wall", Color("#9A9A92"), Color("#686861"), c, al)
		"anvil":
			S._poly(ci, [Vector2(-0.9, -0.4), Vector2(0.7, -0.4), Vector2(0.9, -0.2), Vector2(0.4, -0.05), Vector2(0.4, 0.3), Vector2(0.7, 0.7), Vector2(-0.7, 0.7), Vector2(-0.4, 0.3), Vector2(-0.4, -0.05), Vector2(-0.9, -0.2)], Color("#6B707A"), al)
		"bed": S._rect(ci, Rect2(-0.9, 0.0, 1.8, 0.45), Color("#C94A4A"), al); S._rect(ci, Rect2(-0.9, -0.3, 0.45, 0.45), Color("#F1E9DD"), al); S._rect(ci, Rect2(-0.9, 0.45, 0.14, 0.35), b, al); S._rect(ci, Rect2(0.76, 0.45, 0.14, 0.35), b, al)
		"sleeping_bag": S._poly(ci, [Vector2(-0.9, 0.35), Vector2(-0.8, -0.1), Vector2(0.6, -0.1), Vector2(0.9, 0.15), Vector2(0.6, 0.5), Vector2(-0.8, 0.5)], Color("#4F7A4A"), al); S._circ(ci, Vector2(-0.6, 0.2), 0.2, Color("#F1E9DD"), al)
		"mill":
			S._poly(ci, [Vector2(-0.45, 0.8), Vector2(-0.3, -0.35), Vector2(0.3, -0.35), Vector2(0.45, 0.8)], Color("#E8DFC8"), al); S._poly(ci, [Vector2(-0.4, -0.3), Vector2(0.0, -0.7), Vector2(0.4, -0.3)], b, al)
			for k in 4: var an := k * PI * 0.5 + 0.4; S._ln(ci, Vector2(0, -0.1), Vector2(0, -0.1) + Vector2(cos(an), sin(an)) * 0.85, a, 0.14, al, true)
		"alchemy_table":
			S._rect(ci, Rect2(-0.8, 0.0, 1.6, 0.2), a, al); S._rect(ci, Rect2(-0.7, 0.2, 0.15, 0.6), b, al); S._rect(ci, Rect2(0.55, 0.2, 0.15, 0.6), b, al)
			S._circ(ci, Vector2(-0.3, -0.25), 0.28, Color("#A66CE0"), al); S._rect(ci, Rect2(-0.38, -0.75, 0.16, 0.3), Color("#E8F6FF"), al); S._rect(ci, Rect2(0.2, -0.45, 0.3, 0.45), Color("#7FD0F5"), al)
		"beacon":
			S._poly(ci, [Vector2(-0.45, 0.8), Vector2(-0.18, -0.2), Vector2(0.18, -0.2), Vector2(0.45, 0.8)], Color("#8F8F86"), al); S._circ(ci, Vector2(0, -0.45), 0.3, Color("#FFD86B"), al)
			for k in 3: S._ln(ci, Vector2(0, -0.45), Vector2(0, -0.45) + Vector2.from_angle(-PI * 0.5 + (k - 1) * 0.9) * 0.9, Color("#FFF1C2"), 0.06, al)
		"hearth_cornerstone": S._poly(ci, [Vector2(-0.6, 0.8), Vector2(-0.5, -0.5), Vector2(0.0, -0.85), Vector2(0.5, -0.5), Vector2(0.6, 0.8)], Color("#9A9A92"), al); S._circ(ci, Vector2(0, 0.0), 0.25, Color("#F2762E"), al); S._circ(ci, Vector2(0, 0.0), 0.1, Color("#FFD86B"), al, false)
		"aquarium": S._rect(ci, Rect2(-0.85, -0.55, 1.7, 1.2), Color("#9FD8F2"), al); S._rect(ci, Rect2(-0.85, 0.35, 1.7, 0.3), Color("#E3CE8F"), al); S._poly(ci, [Vector2(-0.3, -0.05), Vector2(0.15, -0.25), Vector2(0.4, -0.05), Vector2(0.15, 0.15)], Color("#F28A2E"), al); S._rect(ci, Rect2(-0.9, -0.65, 1.8, 0.14), b, al)
		"home_sign": S._ln(ci, Vector2(0, -0.1), Vector2(0, 0.85), b, 0.14, al, true); S._rect(ci, Rect2(-0.75, -0.8, 1.5, 0.75), a, al); S._poly(ci, [Vector2(-0.35, -0.25), Vector2(0, -0.6), Vector2(0.35, -0.25)], c, al, false)
		"portal_shop", "map_portal":
			S._circ(ci, Vector2.ZERO, 0.8, Color("#5B3E9E"), al); S._circ(ci, Vector2.ZERO, 0.55, Color("#8FD0FF") if id == "map_portal" else Color("#F2C94C"), al); S._circ(ci, Vector2.ZERO, 0.28, Color("#FFFFFF"), al, false)
			if id == "portal_shop": S._circ(ci, Vector2(0, 0.05), 0.2, Color("#F2C94C"), al)
		"window_wood": _piece_icon(ci, "window", a, b, c, al)
		"boss_altar": S._rect(ci, Rect2(-0.8, 0.45, 1.6, 0.35), Color("#4A4F58"), al); S._rect(ci, Rect2(-0.55, 0.1, 1.1, 0.35), Color("#686B74"), al); S._poly(ci, [Vector2(-0.3, 0.1), Vector2(0, -0.7), Vector2(0.3, 0.1)], Color("#C23A3A"), al)
		"dungeon_door", "dungeon_exit", "dungeon_entrance":
			S._poly(ci, [Vector2(-0.8, 0.8), Vector2(-0.8, -0.2), Vector2(-0.4, -0.75), Vector2(0.4, -0.75), Vector2(0.8, -0.2), Vector2(0.8, 0.8)], Color("#686B74"), al)
			S._poly(ci, [Vector2(-0.45, 0.8), Vector2(-0.45, -0.1), Vector2(0, -0.5), Vector2(0.45, -0.1), Vector2(0.45, 0.8)], Color("#1B1620"), al, false)
			if id == "dungeon_exit": S._poly(ci, [Vector2(-0.15, 0.5), Vector2(0.15, 0.5), Vector2(0.15, 0.1), Vector2(0.35, 0.1), Vector2(0, -0.25), Vector2(-0.35, 0.1), Vector2(-0.15, 0.1)], Color("#7CE08A"), al, false)
			elif id == "dungeon_entrance": S._poly(ci, [Vector2(-0.15, -0.2), Vector2(0.15, -0.2), Vector2(0.15, 0.2), Vector2(0.35, 0.2), Vector2(0, 0.55), Vector2(-0.35, 0.2), Vector2(-0.15, 0.2)], Color("#F2762E"), al, false)
			else: S._circ(ci, Vector2(0.2, 0.25), 0.07, Color("#F2C94C"), al)
		"vessel_skiff": _boat(ci, Color("#B98A52"), Color("#F2EEE4"), Color("#6B4A2F"), al, false); S._ln(ci, Vector2(-0.5, 0.1), Vector2(0.7, -0.4), Color("#6B4A2F"), 0.08, al)
		"vessel_sloop": _boat(ci, Color("#C9A05A"), Color("#F2EEE4"), Color("#6B4A2F"), al)
		"vessel_galleon": _boat(ci, Color("#7A5630"), Color("#C9484E"), Color("#4A3220"), al); S._ln(ci, Vector2(-0.55, -0.4), Vector2(-0.55, 0.2), Color("#4A3220"), 0.07, al); S._poly(ci, [Vector2(-0.5, -0.4), Vector2(-0.1, -0.1), Vector2(-0.5, 0.1)], Color("#F2EEE4"), al)
		"vessel_steam_car":
			S._rect(ci, Rect2(-0.85, -0.1, 1.7, 0.55), Color("#8D98A8"), al); S._rect(ci, Rect2(-0.3, -0.5, 0.8, 0.4), Color("#4A4F58"), al); S._rect(ci, Rect2(-0.8, -0.55, 0.2, 0.45), Color("#F2762E"), al)
			for x in [-0.5, 0.5]: S._circ(ci, Vector2(x, 0.55), 0.26, Color("#2A2B30"), al)
		"vessel_airship":
			S._poly(ci, S._ell(Vector2(0, -0.3), 0.9, 0.5), Color("#C9484E"), al); S._rect(ci, Rect2(-0.35, 0.3, 0.7, 0.35), Color("#7A5630"), al)
			for x in [-0.4, 0.4]: S._ln(ci, Vector2(x, 0.0), Vector2(x * 0.6, 0.3), b, 0.05, al)
		"gl_cooking_pot":
			S._poly(ci, S._ell(Vector2(0, 0.15), 0.7, 0.55), Color("#3E3F46"), al); S._rect(ci, Rect2(-0.7, -0.15, 1.4, 0.2), Color("#55575F"), al); S._poly(ci, [Vector2(-0.4, 0.75), Vector2(0, 0.35), Vector2(0.4, 0.75)], Color("#F2762E"), al, false)
		"rune_table":
			S._rect(ci, Rect2(-0.7, -0.05, 1.4, 0.75), Color("#4C505A"), al); S._rect(ci, Rect2(-0.8, -0.2, 1.6, 0.2), Color("#6A6F7A"), al)
			S._circ(ci, Vector2(0, -0.55), 0.3, Color("#9B7BFF"), al); S._circ(ci, Vector2(0, -0.55), 0.14, Color("#E6DAFF"), al)
		"kitchen_range":
			S._rect(ci, Rect2(-0.8, -0.1, 1.6, 0.85), Color("#5E6168"), al); S._rect(ci, Rect2(-0.8, -0.1, 1.6, 0.16), Color("#2A2B30"), al)
			S._circ(ci, Vector2(-0.35, -0.02), 0.2, Color("#C9484E"), al); S._circ(ci, Vector2(0.35, -0.02), 0.2, Color("#C9484E"), al); S._rect(ci, Rect2(-0.4, 0.3, 0.8, 0.35), Color("#F2762E"), al, false); S._rect(ci, Rect2(0.4, -0.85, 0.3, 0.75), Color("#686861"), al)
		"gl_greenhouse": S._rect(ci, Rect2(-0.8, -0.1, 1.6, 0.85), Color("#CDEBD8"), al); S._poly(ci, [Vector2(-0.8, -0.1), Vector2(0, -0.8), Vector2(0.8, -0.1)], Color("#9FD8B8"), al); S._circ(ci, Vector2(0, 0.4), 0.2, Color("#4F9A3A"), al)
		"gl_animal_trough": S._poly(ci, [Vector2(-0.85, -0.1), Vector2(0.85, -0.1), Vector2(0.6, 0.55), Vector2(-0.6, 0.55)], a, al); S._rect(ci, Rect2(-0.7, -0.1, 1.4, 0.18), Color("#E3CE5A"), al); S._rect(ci, Rect2(-0.7, 0.55, 0.14, 0.3), b, al); S._rect(ci, Rect2(0.56, 0.55, 0.14, 0.3), b, al)
		"gl_pet_house": _house(ci, Color("#D9B27A"), Color("#C94A4A"), Color("#2A2B30"), al); S._circ(ci, Vector2(0, 0.45), 0.18, Color("#2A2B30"), al, false); S._circ(ci, Vector2(0.55, -0.55), 0.14, Color("#F1E9DD"), al)
		"gl_trophy_stand": S._rect(ci, Rect2(-0.55, 0.5, 1.1, 0.3), b, al); S._rect(ci, Rect2(-0.1, 0.05, 0.2, 0.45), a, al); S._poly(ci, [Vector2(-0.5, -0.7), Vector2(0.5, -0.7), Vector2(0.4, 0.05), Vector2(-0.4, 0.05)], Color("#F2C94C"), al); S._ln(ci, Vector2(-0.5, -0.5), Vector2(-0.75, -0.3), Color("#F2C94C"), 0.08, al); S._ln(ci, Vector2(0.5, -0.5), Vector2(0.75, -0.3), Color("#F2C94C"), 0.08, al)
		"garden_lantern_post": S._rect(ci, Rect2(-0.08, -0.3, 0.16, 1.05), b, al); S._rect(ci, Rect2(-0.3, -0.75, 0.6, 0.5), Color("#F2D46A"), al); S._poly(ci, [Vector2(-0.38, -0.75), Vector2(0, -0.98), Vector2(0.38, -0.75)], a, al); S._rect(ci, Rect2(-0.3, 0.7, 0.6, 0.15), a, al)
		"flower_planter": S._poly(ci, [Vector2(-0.7, 0.1), Vector2(0.7, 0.1), Vector2(0.5, 0.75), Vector2(-0.5, 0.75)], Color("#B8683E"), al); S._circ(ci, Vector2(-0.35, -0.2), 0.2, Color("#E8587A"), al); S._circ(ci, Vector2(0.05, -0.4), 0.22, Color("#F2D46A"), al); S._circ(ci, Vector2(0.4, -0.15), 0.18, Color("#C98AE8"), al); S._rect(ci, Rect2(-0.6, 0.0, 1.2, 0.14), Color("#4F9A3A"), al)
		"stone_fountain": S._poly(ci, [Vector2(-0.85, 0.3), Vector2(0.85, 0.3), Vector2(0.6, 0.75), Vector2(-0.6, 0.75)], Color("#A9A9A2"), al); S._rect(ci, Rect2(-0.08, -0.5, 0.16, 0.8), Color("#8C8C86"), al); S._circ(ci, Vector2(0, -0.55), 0.18, Color("#7FC8F2"), al); S._ln(ci, Vector2(0, -0.5), Vector2(-0.5, 0.2), Color("#7FC8F2"), 0.07, al); S._ln(ci, Vector2(0, -0.5), Vector2(0.5, 0.2), Color("#7FC8F2"), 0.07, al)
		"banner_pole": S._rect(ci, Rect2(-0.06, -0.9, 0.12, 1.7), b, al); S._poly(ci, [Vector2(0.06, -0.85), Vector2(0.8, -0.6), Vector2(0.06, -0.2)], Color("#C94A4A"), al); S._circ(ci, Vector2(0.3, -0.55), 0.09, Color("#F2D46A"), al)
		"production_basket": S._poly(ci, [Vector2(-0.8, -0.1), Vector2(0.8, -0.1), Vector2(0.55, 0.75), Vector2(-0.55, 0.75)], Color("#C9A05A"), al); S._ln(ci, Vector2(-0.7, -0.1), Vector2(0.7, -0.1), b, 0.1, al); S._circ(ci, Vector2(-0.25, -0.25), 0.2, Color("#C94A4A"), al); S._circ(ci, Vector2(0.2, -0.28), 0.2, Color("#F2C94C"), al)
		_: _house(ci, a, b, c, al)

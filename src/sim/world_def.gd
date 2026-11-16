# STATUS: DONE
# PHASE: 9
# DEPENDS: data/world.json, core/game_data.gd, sim/systems/dungeon_system.gd
# SPEC: The ONE canonical GreenLand world (3 primary islands, small islands, regions, landmarks, habitats, build plots).
#   Pure data + math, no RNG, no Nodes. Every realm (shard) loads this same definition; realms differ only in
#   population/ownership/persistence namespace. See docs/WORLD_ATLAS.md.
# API: load_default, topology_hash, island_at, region_at, spine_length_m, walk_hours, validate, realm_ids
class_name WorldDef
extends RefCounted

const PATH := "res://data/world.json"
const MIN_SEA_GAP_M := 3000.0       # water between any two islands
const COAST_MARGIN_M := 400.0       # region centres/sites stay this far inside the coast
const NEAR_FEED_MAX_M := 800.0      # feed plants must be near (but separate from) the creature nest

var data: Dictionary = {}
static var _shared: WorldDef = null

## Cached instance for UI/read-only use (the file is read once).
static func shared() -> WorldDef:
	if _shared == null: _shared = load_default()
	return _shared

static func load_default() -> WorldDef:
	var w := WorldDef.new()
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null: return w
	var parsed = JSON.parse_string(f.get_as_text())
	if typeof(parsed) == TYPE_DICTIONARY: w.data = parsed
	return w

func world_id() -> String: return str(data.get("world_id", ""))
func islands() -> Array: return data.get("islands", [])
func regions() -> Array: return data.get("regions", [])
func landmarks() -> Array: return data.get("landmarks", [])
func habitats() -> Array: return data.get("habitats", [])
func build_plots() -> Array: return data.get("build_plots", [])
func realm_ids() -> Array: return (data.get("realms", {}) as Dictionary).get("ids", [])
func walk_speed_mps() -> float: return float((data.get("design", {}) as Dictionary).get("walk_speed_mps", 3.0))

func find(list: Array, id: String) -> Dictionary:
	for e in list:
		if str(e.get("id", "")) == id: return e
	return {}

static func _v2(a: Variant) -> Vector2:
	return Vector2(float(a[0]), float(a[1]))

## Stable fingerprint of everything that defines geography. Realms must all produce the same value.
func topology_hash() -> String:
	var core := {}
	for k in ["world_id", "islands", "regions", "landmarks", "habitats", "build_plots", "spines"]:
		core[k] = data.get(k)
	return JSON.stringify(core, "", true).sha256_text()

func island_at(x: float, z: float) -> String:
	var p := Vector2(x, z)
	for i in islands():
		if p.distance_to(_v2(i["center"])) <= float(i["radius"]): return str(i["id"])
	return ""

## Nearest region (by distance / radius) among the regions of the island containing the point; "" over open sea.
func region_at(x: float, z: float) -> String:
	var isl := island_at(x, z)
	if isl.is_empty(): return ""
	var p := Vector2(x, z)
	var best := ""
	var best_score := INF
	for r in regions():
		if str(r["island"]) != isl: continue
		var score := p.distance_to(_v2(r["center"])) / float(r["radius"])
		if score < best_score:
			best_score = score
			best = str(r["id"])
	return best

## On-foot route length (metres) along the main spine of every primary island; sea gaps are excluded.
func spine_length_m() -> float:
	var total := 0.0
	var spines: Dictionary = data.get("spines", {})
	for isl in spines:
		var ids: Array = spines[isl]
		for n in range(ids.size() - 1):
			total += _v2(find(regions(), str(ids[n]))["center"]).distance_to(_v2(find(regions(), str(ids[n + 1]))["center"]))
	return total

func walk_hours(speed_mps: float = -1.0) -> float:
	var s := speed_mps if speed_mps > 0.0 else walk_speed_mps()
	return spine_length_m() / s / 3600.0

## World bounding radius from the origin (metres); drives the float-precision / origin-shift requirement.
func max_extent_m() -> float:
	var m := 0.0
	for i in islands():
		m = maxf(m, _v2(i["center"]).length() + float(i["radius"]))
	return m

## Returns human-readable errors; empty = valid. `gd` may be null (then table-reference checks are skipped).
func validate(gd: GameData = null) -> Array:
	var errs: Array = []
	var seen := {}
	for list_name in ["islands", "regions", "landmarks", "habitats", "build_plots"]:
		for e in data.get(list_name, []):
			var key := "%s:%s" % [list_name, str(e.get("id", ""))]
			if str(e.get("id", "")).is_empty(): errs.append("%s entry without id" % list_name)
			elif seen.has(key): errs.append("duplicate id %s" % key)
			seen[key] = true
	var isl_by := {}
	var primaries := 0
	for i in islands():
		isl_by[str(i["id"])] = i
		if bool(i.get("primary", false)): primaries += 1
	if primaries != 3: errs.append("need exactly 3 primary islands, have %d" % primaries)
	if islands().size() < 8: errs.append("need several smaller islands")
	for a in islands():
		for b in islands():
			if str(a["id"]) >= str(b["id"]): continue
			var gap := _v2(a["center"]).distance_to(_v2(b["center"])) - float(a["radius"]) - float(b["radius"])
			if gap < MIN_SEA_GAP_M: errs.append("islands %s/%s only %.0f m apart" % [a["id"], b["id"], gap])
	var reg_by := {}
	for r in regions():
		reg_by[str(r["id"])] = r
		var isl: Dictionary = isl_by.get(str(r["island"]), {})
		if isl.is_empty(): errs.append("region %s on unknown island" % r["id"]); continue
		if _v2(r["center"]).distance_to(_v2(isl["center"])) > float(isl["radius"]) - COAST_MARGIN_M:
			errs.append("region %s centre too close to / outside the coast" % r["id"])
		if int(r["level_min"]) < 1 or int(r["level_max"]) > 60 or int(r["level_min"]) > int(r["level_max"]):
			errs.append("region %s has bad level range" % r["id"])
		if gd != null and not gd.has_def("biomes", str(r["biome"])): errs.append("region %s unknown biome %s" % [r["id"], r["biome"]])
	for i in islands():
		var n := 0
		for r in regions():
			if str(r["island"]) == str(i["id"]): n += 1
		if n == 0: errs.append("island %s has no region" % i["id"])
		if bool(i.get("primary", false)) and n < 8: errs.append("primary island %s needs >= 8 regions" % i["id"])
	# Spines: coast-to-coast routes on primary islands, scale target 8-9 h at design walk speed.
	for isl in (data.get("spines", {}) as Dictionary):
		for rid in data["spines"][isl]:
			if not reg_by.has(str(rid)) or str(reg_by[str(rid)]["island"]) != str(isl): errs.append("spine %s has bad region %s" % [isl, rid])
	var th: Array = (data.get("design", {}) as Dictionary).get("target_cross_hours", [8.0, 9.0])
	var hours := walk_hours()
	if hours < float(th[0]) or hours > float(th[1]): errs.append("walk time %.2f h outside target %s" % [hours, str(th)])
	# Sites must sit inside their region (and island) and never in the sea.
	for list_name in ["landmarks", "habitats", "build_plots"]:
		for s in data.get(list_name, []):
			var r2: Dictionary = reg_by.get(str(s.get("region", "")), {})
			if r2.is_empty(): errs.append("%s %s unknown region" % [list_name, s["id"]]); continue
			if _v2(s["pos"]).distance_to(_v2(r2["center"])) > float(r2["radius"]):
				errs.append("%s %s outside its region" % [list_name, s["id"]])
			if island_at(float(s["pos"][0]), float(s["pos"][1])) != str(r2["island"]):
				errs.append("%s %s not on its island" % [list_name, s["id"]])
			if gd != null:
				if s.has("node") and not gd.has_def("resource_nodes", str(s["node"])): errs.append("%s unknown node %s" % [s["id"], s["node"]])
				if s.has("creature") and not gd.has_def("creatures", str(s["creature"])): errs.append("%s unknown creature %s" % [s["id"], s["creature"]])
	for l in landmarks():
		if l.has("dungeon_id") and not bool(l.get("planned", false)) and not DungeonSystem.DUNGEONS.has(str(l["dungeon_id"])):
			errs.append("landmark %s names missing dungeon %s" % [l["id"], l["dungeon_id"]])
	# Ecology: chain feed/prey/guard/ore keep a deliberate gap to the nest, but stay near it.
	var sites: Array = habitats()
	for nest in sites:
		if str(nest.get("kind", "")) != "creature_nest": continue
		var gap_min := float(nest.get("safe_gap_m", 100.0))
		var chain := str(nest.get("chain", ""))
		var has_feed := false
		for s in sites:
			if s == nest or str(s.get("chain", "")) != chain or chain.is_empty(): continue
			var d := _v2(s["pos"]).distance_to(_v2(nest["pos"]))
			var edge := d - float(s["radius"]) - float(nest["roam_radius"] if str(s["kind"]) != "plant_patch" else nest["radius"])
			if str(s["kind"]) == "plant_patch":
				has_feed = true
				if d - float(s["radius"]) - float(nest["radius"]) < gap_min: errs.append("feed %s too close to nest %s" % [s["id"], nest["id"]])
				if d > NEAR_FEED_MAX_M and str(s["region"]) == str(nest["region"]): errs.append("feed %s too far from nest %s" % [s["id"], nest["id"]])
			elif d - float(s["radius"]) < float(nest["radius"]) + 40.0: errs.append("%s overlaps nest arena %s" % [s["id"], nest["id"]])
		if not has_feed and str(nest.get("creature", "")) in ["ember_drake", "glacial_wyrm"]: errs.append("nest %s has no feed patch" % nest["id"])
	for n in range(sites.size()):
		for m in range(n + 1, sites.size()):
			var a2: Dictionary = sites[n]
			var b2: Dictionary = sites[m]
			if str(a2["kind"]) == "creature_range" or str(b2["kind"]) == "creature_range": continue   # ranges may overlap gather sites
			if _v2(a2["pos"]).distance_to(_v2(b2["pos"])) < float(a2["radius"]) + float(b2["radius"]):
				errs.append("habitats %s and %s overlap" % [a2["id"], b2["id"]])
	# Build plots keep clear of habitats, dungeon doors and boss arenas.
	for p in build_plots():
		for s in sites:
			if _v2(p["pos"]).distance_to(_v2(s["pos"])) < float(p["radius"]) + float(s["radius"]) + 100.0: errs.append("plot %s too near habitat %s" % [p["id"], s["id"]])
		for l in landmarks():
			if str(l["kind"]) in ["dungeon", "boss_arena"] and _v2(p["pos"]).distance_to(_v2(l["pos"])) < float(p["radius"]) + 100.0: errs.append("plot %s too near %s" % [p["id"], l["id"]])
	for q in range(build_plots().size()):
		for r3 in range(q + 1, build_plots().size()):
			var pa: Dictionary = build_plots()[q]
			var pb: Dictionary = build_plots()[r3]
			if _v2(pa["pos"]).distance_to(_v2(pb["pos"])) < float(pa["radius"]) + float(pb["radius"]): errs.append("plots %s/%s overlap" % [pa["id"], pb["id"]])
	var realms: Dictionary = data.get("realms", {})
	if int(realms.get("count", 0)) != realm_ids().size() or realm_ids().is_empty(): errs.append("realms.count must equal ids.size")
	return errs

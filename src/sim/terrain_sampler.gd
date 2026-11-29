# STATUS: DONE
# PHASE: 1
# DEPENDS: sim/rules.gd, sim/world_def.gd, data/world.json
# SPEC: Pure deterministic sampler of the ONE canonical world (3 big islands + small islands from data/world.json);
#   no Nodes or stateful RNG, thread-safe (flat arrays cached once). The old 280 m starter basin around the origin
#   keeps its exact heights/biomes (save compatibility); the land now continues around it to the real coast.
# API: height_at, biome_at, is_water, slope_at, island_at, island_index_at, coast_distance_at, region_at, warm_up
class_name TerrainSampler
extends RefCounted

const ISLAND_RADIUS := 280.0     # legacy: radius of the original starter basin (still used by starter-only features)
const STARTER_RADIUS := 280.0
const SHORE_WIDTH := 16.0        # starter shore constant kept for tools
const MOUNTAIN_CENTER := Vector2(130.0, -130.0)
const MOUNTAIN_RADIUS := 55.0
const LAKE_CENTER := Vector2(40.0, -85.0)
const LAKE_RADIUS := 28.0
const VOLCANO_CENTER := Vector2(170.0, 150.0)
const VOLCANO_RADIUS := 70.0
const COAST_WOBBLE := 0.14       # fraction of island radius the coastline may wander
const OPEN_SEA_HEIGHT := -1.4
## Geography (coasts, large-scale relief, region borders, biome patches) is identical in every world and realm, so it
## uses this constant instead of the per-save world_seed. Only fine hill detail and the legacy starter basin use world_seed.
const CANON_SEED := 20261116

# Cached canonical-world arrays (built once; assignment of fully built arrays is atomic enough for worker threads).
static var _ready_flag := false
static var _isl_ids: PackedStringArray = PackedStringArray()
static var _isl_c: PackedVector2Array = PackedVector2Array()
static var _isl_r: PackedFloat32Array = PackedFloat32Array()
static var _isl_relief: PackedFloat32Array = PackedFloat32Array()
static var _reg_ids: PackedStringArray = PackedStringArray()
static var _reg_isl: PackedInt32Array = PackedInt32Array()
static var _reg_c: PackedVector2Array = PackedVector2Array()
static var _reg_r: PackedFloat32Array = PackedFloat32Array()
static var _reg_biome: PackedStringArray = PackedStringArray()
static var _reg_look: PackedStringArray = PackedStringArray()
static var _reg_lv: PackedInt32Array = PackedInt32Array()          # level_min, level_max per region
static var _reg_amp: PackedFloat32Array = PackedFloat32Array()
static var _reg_sigma: PackedFloat32Array = PackedFloat32Array()
static var _lakes: PackedVector3Array = PackedVector3Array()
static var _keepout: PackedVector3Array = PackedVector3Array()
static var _keep_grid: Dictionary = {}          # 256 m cell -> PackedVector3Array of the keep-outs that touch it (fast lookup)      # x, z, radius: designed landforms never bury landmarks, nests or build plots

## Builds the island/region tables. Call once from the main thread before spawning workers (also done lazily).
static func warm_up() -> void:
	if _ready_flag: return
	var w := WorldDef.load_default()
	var ids := PackedStringArray()
	var cs := PackedVector2Array()
	var rs := PackedFloat32Array()
	var relief := PackedFloat32Array()
	var index := {}
	for isl in w.islands():
		index[str(isl["id"])] = ids.size()
		ids.append(str(isl["id"]))
		cs.append(Vector2(float(isl["center"][0]), float(isl["center"][1])))
		rs.append(float(isl["radius"]))
		relief.append(30.0 if bool(isl.get("primary", false)) else 12.0)
	var rid := PackedStringArray()
	var ri := PackedInt32Array()
	var rc := PackedVector2Array()
	var rr := PackedFloat32Array()
	var rb := PackedStringArray()
	var rlook := PackedStringArray()
	var ra := PackedFloat32Array()
	var rsig := PackedFloat32Array()
	var rlv := PackedInt32Array()
	for r in w.regions():
		rid.append(str(r["id"]))
		ri.append(int(index.get(str(r["island"]), -1)))
		rc.append(Vector2(float(r["center"][0]), float(r["center"][1])))
		rr.append(float(r["radius"]))
		rb.append(str(r["biome"]))
		rlook.append(str(r.get("look", "")))
		rlv.append(int(r.get("level_min", 1)))
		rlv.append(int(r.get("level_max", 60)))
		var amp := 0.0
		match str(r["biome"]):
			"rocky_hills": amp = 34.0
			"frost_highlands": amp = 42.0
			"ember_isle": amp = 26.0
			"volcanic": amp = 26.0
			"crystal_wild": amp = 14.0
		ra.append(amp)
		rsig.append(float(r["radius"]) * 0.55)
	var lakes := PackedVector3Array()
	for l in w.landmarks():
		if str(l.get("kind", "")) == "lake":
			lakes.append(Vector3(float(l["pos"][0]), float(l["pos"][1]), 420.0))
	_isl_ids = ids; _isl_c = cs; _isl_r = rs; _isl_relief = relief
	_reg_ids = rid; _reg_isl = ri; _reg_c = rc; _reg_r = rr; _reg_biome = rb; _reg_look = rlook; _reg_amp = ra; _reg_sigma = rsig; _reg_lv = rlv
	var keep := PackedVector3Array()
	for l in w.landmarks():
		if str(l.get("kind", "")) != "lake": keep.append(Vector3(float(l["pos"][0]), float(l["pos"][1]), 170.0))
	for hb in w.habitats():
		keep.append(Vector3(float(hb["pos"][0]), float(hb["pos"][1]), float(hb.get("roam_radius", 150.0)) + 60.0))
	for bp in w.build_plots():
		keep.append(Vector3(float(bp["pos"][0]), float(bp["pos"][1]), float(bp.get("radius", 80.0)) + 90.0))
	_keepout = keep
	_keep_grid = {}
	for ko in keep:
		var gx0 := floori((ko.x - ko.z) / 256.0)
		var gx1 := floori((ko.x + ko.z) / 256.0)
		var gz0 := floori((ko.y - ko.z) / 256.0)
		var gz1 := floori((ko.y + ko.z) / 256.0)
		for gz in range(gz0, gz1 + 1):
			for gx in range(gx0, gx1 + 1):
				var key := Vector2i(gx, gz)
				var arr: PackedVector3Array = _keep_grid.get(key, PackedVector3Array())
				arr.append(ko)
				_keep_grid[key] = arr
	_lakes = lakes
	_ready_flag = true

## Index of the island whose (wobbly) coast contains the point, or -1 over open sea. `edge_out[0]` receives the
## distance to the coast in metres (positive inland) when an island is found.
static func island_index_at(world_seed: int, x: float, z: float) -> int:
	if not _ready_flag: warm_up()
	var p := Vector2(x, z)
	for i in _isl_ids.size():
		var r := _isl_r[i]
		var d := p.distance_to(_isl_c[i])
		if d > r * (1.0 + COAST_WOBBLE): continue
		if _coast_radius(world_seed, i, x, z) - d > 0.0: return i
	return -1

static func _coast_radius(world_seed: int, i: int, x: float, z: float) -> float:
	var r := _isl_r[i]
	return r * (1.0 + COAST_WOBBLE * _noise(CANON_SEED + 17 * (i + 1), x, z, 2.2 / r))

static func island_at(world_seed: int, x: float, z: float) -> String:
	var i := island_index_at(world_seed, x, z)
	return "" if i < 0 else str(_isl_ids[i])

## Metres from the point to the coast (positive on land, negative at sea / far).
static func coast_distance_at(world_seed: int, x: float, z: float) -> float:
	var i := island_index_at(world_seed, x, z)
	if i < 0: return -1.0
	return _coast_radius(world_seed, i, x, z) - Vector2(x, z).distance_to(_isl_c[i])

## Metres from the point to the nearest island coast measured outwards (0 on land and at the shoreline, large in open sea).
static func offshore_distance_at(world_seed: int, x: float, z: float) -> float:
	if not _ready_flag: warm_up()
	var best := INF
	for i in _isl_c.size():
		best = minf(best, Vector2(x, z).distance_to(_isl_c[i]) - _coast_radius(world_seed, i, x, z))
	return maxf(0.0, best) if best != INF else 0.0

## Nearest point of dry land (height >= min_h) around (x, z), searched on expanding rings; Vector2.INF if none within max_r.
static func nearest_land(world_seed: int, x: float, z: float, max_r: float = 2000.0, min_h: float = 1.0) -> Vector2:
	if height_at(world_seed, x, z) >= min_h: return Vector2(x, z)
	var r := 10.0
	while r <= max_r:
		var n := maxi(8, int(TAU * r / 12.0))
		for k in n:
			var a := TAU * float(k) / float(n)
			var px := x + cos(a) * r
			var pz := z + sin(a) * r
			if height_at(world_seed, px, pz) >= min_h: return Vector2(px, pz)
		r += 12.0
	return Vector2.INF

## Coast of island `i` seen from outside along direction `dir` (towards the island centre): returns
## {land: Vector2 (dry ground, h > 0.6), sea: Vector2 (open water ~30 m off the beach)}; empty if not found.
static func coast_along(world_seed: int, i: int, dir: Vector2) -> Dictionary:
	if not _ready_flag: warm_up()
	if i < 0 or i >= _isl_ids.size(): return {}
	var d := dir.normalized()
	var start := _isl_c[i] + d * (_isl_r[i] * (1.0 + COAST_WOBBLE) + 40.0)
	var t := 0.0
	var max_t := _isl_r[i] * (1.0 + COAST_WOBBLE) * 2.0
	while t < max_t:
		var p := start - d * t
		if height_at(world_seed, p.x, p.y) > 0.6:
			var sea := p
			var guard := 0
			while not is_water(world_seed, sea.x, sea.y) and guard < 80:
				sea += d * 6.0
				guard += 1
			return {"land": p - (-d) * 0.0, "sea": sea + d * 24.0}
		t += 8.0
	return {}

static func island_center(i: int) -> Vector2:
	if not _ready_flag: warm_up()
	return _isl_c[i] if i >= 0 and i < _isl_c.size() else Vector2.INF

static func island_count() -> int:
	if not _ready_flag: warm_up()
	return _isl_ids.size()

static func island_id(i: int) -> String:
	if not _ready_flag: warm_up()
	return str(_isl_ids[i]) if i >= 0 and i < _isl_ids.size() else ""

## Recommended character levels of a region ("" or unknown id -> Vector2i(1, 60)).
static func region_level_range(region_id: String) -> Vector2i:
	if not _ready_flag: warm_up()
	var k := _reg_ids.find(region_id)
	return Vector2i(1, 60) if k < 0 else Vector2i(_reg_lv[k * 2], _reg_lv[k * 2 + 1])

static func region_at(world_seed: int, x: float, z: float) -> String:
	var i := island_index_at(world_seed, x, z)
	if i < 0: return ""
	var k := _nearest_region(world_seed, i, x, z)
	return "" if k < 0 else str(_reg_ids[k])

static func _nearest_region(world_seed: int, isl: int, x: float, z: float) -> int:
	var p := Vector2(x, z)
	var best := -1
	var best_score := INF
	var jitter := _noise(CANON_SEED + 7, x, z, 0.0016) * 0.12   # organic region borders
	for k in _reg_ids.size():
		if _reg_isl[k] != isl: continue
		var score := p.distance_to(_reg_c[k]) / _reg_r[k] + jitter * (1.0 if k % 2 == 0 else -1.0)
		if score < best_score:
			best_score = score
			best = k
	return best

static func height_at(world_seed: int, x: float, z: float) -> float:
	var i := island_index_at(world_seed, x, z)
	if i < 0: return Rules.WATER_LEVEL + OPEN_SEA_HEIGHT
	var center := _isl_c[i]
	var rel := Vector2(x, z) - center
	var distance := rel.length()
	var coast := _coast_radius(world_seed, i, x, z) - distance          # metres inland
	var shore_w := clampf(_isl_r[i] * 0.012, SHORE_WIDTH, 200.0)
	var edge := clampf(coast / shore_w, 0.0, 1.0)
	var shore := smoothstep(0.0, 1.0, edge)
	var meadow := -0.6 + shore * 4.5          # beach slopes into the sea; spawn area stays ~3.9 m
	var hills := (_noise(world_seed, x, z, 0.02) * 0.5 + 0.5) * 9.0 + _noise(world_seed + 91, x, z, 0.07) * 1.4
	var hill_mask := smoothstep(55.0, 140.0, distance) * shore
	var h := meadow + hills * hill_mask
	# Large-scale relief: only away from the island centre (starter basin untouched) and fading to beach at the coast.
	var far := smoothstep(300.0, 1500.0, distance)
	if far > 0.0:
		var inland := smoothstep(0.0, 1.0, clampf(coast / (_isl_r[i] * 0.10), 0.0, 1.0))
		var macro := (_noise(CANON_SEED + 301, x, z, 0.0007) * 0.5 + 0.5) * _isl_relief[i]
		var region_relief := 0.0
		var p := Vector2(x, z)
		for k in _reg_ids.size():
			if _reg_isl[k] != i or _reg_amp[k] <= 0.0: continue
			var dd := p.distance_to(_reg_c[k])
			var sg := _reg_sigma[k]
			if dd < sg * 3.0: region_relief += _reg_amp[k] * exp(-(dd * dd) / (2.0 * sg * sg))
		h += (macro + region_relief) * far * inland
		var lf := landform_at(world_seed, x, z)
		if lf != 0.0:
			lf *= far * inland
			h = maxf(h + lf, minf(h, 1.0)) if lf < 0.0 else h + lf          # valleys never drown the land
		var fm := far * inland
		if fm > 0.0:
			var rg := ridge_at(world_seed, x, z)          # long ridgelines wander across the land
			var pn := _noise(world_seed + 55, x, z, 0.011)          # small ponds in hollows
			if rg > 0.0 or pn > 0.74:
				var fade := _keep_fade(x, z)
				h += 8.0 * rg * fm * fade
				if pn > 0.74: h = lerpf(h, -1.1, smoothstep(0.74, 0.84, pn) * fm * fade)
		var rv := river_at(world_seed, x, z)
		if rv > 0.0: h = lerpf(h, RIVER_DEPTH, rv * far * inland)          # winding streams run through valleys
	if i == 0:
		# Legacy starter-basin features (mountain, volcano, lake) keep their exact shape and place.
		var md := Vector2(x, z).distance_to(MOUNTAIN_CENTER)
		h += 22.0 * exp(-(md * md) / (2.0 * 38.0 * 38.0)) * shore
		var vd := Vector2(x, z).distance_to(VOLCANO_CENTER)
		h += 12.0 * exp(-(vd * vd) / (2.0 * 30.0 * 30.0)) * shore
		var ld := Vector2(x, z).distance_to(LAKE_CENTER)
		if ld < LAKE_RADIUS:
			h = lerpf(h, -2.0, 1.0 - smoothstep(8.0, LAKE_RADIUS, ld))
	if _isl_ids[i] == "lumera_sky": h = _sky_isle_height(x, z, center, h)
	for lk in _lakes:
		var dl := Vector2(x, z).distance_to(Vector2(lk.x, lk.y))
		if dl < lk.z:
			h = lerpf(h, -2.5, 1.0 - smoothstep(lk.z * 0.3, lk.z, dl))
	return h

## Designed landforms. The world is cut into 480 m cells; most cells stay gentle, the rest hold ONE deliberate feature whose
## kind, size and position come from a hash of (seed, cell): peaks, mesas (flat tops, steep walls), valleys, craters (rim +
## basin) and terraces (stepped hills). Pure and cheap (zero cost where no feature reaches). Returns a height delta in metres.
const LF_CELL := 480.0
const LF_NONE := 0
const LF_PEAK := 2
const LF_MESA := 3
const LF_VALLEY := 4
const LF_CRATER := 5
const LF_TERRACE := 6

static func _lf_hash(world_seed: int, ix: int, iz: int, salt: int) -> float:
	var n: int = (ix * 73856093) ^ (iz * 19349663) ^ (salt * 83492791) ^ (world_seed * 2654435761)
	n = (n ^ (n >> 13)) * 1274126177
	n = n ^ (n >> 16)
	return float(n & 0xFFFF) / 65535.0

static var _lf_cache: Dictionary = {}          # Vector3i(ix, iz, seed) -> [] (gentle cell) or [kind, cx, cz, radius, amp]

static func _lf_info(world_seed: int, ix: int, iz: int) -> Array:
	var key := Vector3i(ix, iz, world_seed % 1000003)
	var hit: Variant = _lf_cache.get(key)
	if hit != null: return hit
	if _lf_cache.size() > 30000: _lf_cache.clear()
	var info: Array = []
	var kind := int(_lf_hash(world_seed, ix, iz, 1) * 8.0)
	if kind >= 2 and kind <= 6:
		info = [kind, (float(ix) + 0.36 + 0.28 * _lf_hash(world_seed, ix, iz, 2)) * LF_CELL, (float(iz) + 0.36 + 0.28 * _lf_hash(world_seed, ix, iz, 3)) * LF_CELL,
			100.0 + 70.0 * _lf_hash(world_seed, ix, iz, 4), _lf_hash(world_seed, ix, iz, 5)]
	_lf_cache[key] = info
	return info

## {"kind","center","radius","amp"} of the feature owned by a cell, or {} for a gentle cell.
static func landform_cell(world_seed: int, ix: int, iz: int) -> Dictionary:
	var k := int(_lf_hash(world_seed, ix, iz, 1) * 8.0)
	if k < 2 or k > 6: return {}
	var amp := _lf_hash(world_seed, ix, iz, 5)
	return {"kind": k,
		"center": Vector2((float(ix) + 0.36 + 0.28 * _lf_hash(world_seed, ix, iz, 2)) * LF_CELL, (float(iz) + 0.36 + 0.28 * _lf_hash(world_seed, ix, iz, 3)) * LF_CELL),
		"radius": 100.0 + 70.0 * _lf_hash(world_seed, ix, iz, 4), "amp": amp}

static func landform_at(world_seed: int, x: float, z: float) -> float:
	if not _ready_flag: warm_up()
	var cx := floori(x / LF_CELL)
	var cz := floori(z / LF_CELL)
	var total := 0.0
	for dz in 1:          # a feature never leaves its own cell (centre >= 173 m from every border, radius <= 170 m): one cell is enough
		for dx in 1:
			var info := _lf_info(world_seed, cx, cz)
			if info.is_empty(): continue
			var kind: int = info[0]
			var d := Vector2(x - float(info[1]), z - float(info[2])).length()
			var r: float = info[3]
			if d >= r: continue
			var t := d / r
			var a: float = info[4]
			var delta := 0.0
			match kind:
				LF_PEAK:
					var ridge := 0.85 + 0.3 * _noise(world_seed + 17, x, z, 0.03)
					delta = (16.0 + 24.0 * a) * (1.0 - smoothstep(0.0, 1.0, t)) * ridge
				LF_MESA:
					delta = (9.0 + 9.0 * a) * (1.0 - smoothstep(0.62, 0.84, t))
				LF_VALLEY:
					delta = -(3.0 + 3.0 * a) * (1.0 - smoothstep(0.0, 1.0, t))
				LF_CRATER:
					var ring := exp(-pow((t - 0.7) / 0.16, 2.0))
					delta = ring * (6.0 + 6.0 * a) - (1.0 - smoothstep(0.0, 0.55, t)) * 3.5
				LF_TERRACE:
					var raw := (12.0 + 8.0 * a) * (1.0 - smoothstep(0.0, 1.0, t))
					delta = lerpf(raw, roundf(raw / 3.5) * 3.5, 0.85)
			if delta != 0.0:
				total += delta * _keep_fade(x, z)
	return total

## 0..1: how much a designed feature may show at this point (fades out near landmarks / nests / plots instead of cutting a cliff).
static func _keep_fade(x: float, z: float) -> float:
	var arr: PackedVector3Array = _keep_grid.get(Vector2i(floori(x / 256.0), floori(z / 256.0)), PackedVector3Array())
	if arr.is_empty(): return 1.0
	var fade := 1.0
	for ko in arr:
		var dk := Vector2(x, z).distance_to(Vector2(ko.x, ko.y))
		if dk < ko.z: fade = minf(fade, smoothstep(ko.z * 0.55, ko.z, dk))
	return fade

## 0..1 strength of the ridgeline under a point (the crest of a long wandering ridge is 1).
static func ridge_at(world_seed: int, x: float, z: float) -> float:
	var ridge := 1.0 - absf(_noise(world_seed + 61, x, z, 0.0035))
	return pow((ridge - 0.9) * 10.0, 2.0) if ridge > 0.9 else 0.0

## Ground-colour hint of the designed landform under a point: Vector2(kind, weight 0..1); (0,0) outside features. Client only.
static func landform_tint(world_seed: int, x: float, z: float) -> Vector2:
	if not _ready_flag: warm_up()
	var ix := floori(x / LF_CELL)
	var iz := floori(z / LF_CELL)
	var info := _lf_info(world_seed, ix, iz)
	if info.is_empty(): return Vector2.ZERO
	var kind: int = info[0]
	var t := Vector2(x - float(info[1]), z - float(info[2])).length() / float(info[3])
	if t >= 1.0: return Vector2.ZERO
	return Vector2(float(kind), (1.0 - smoothstep(0.55, 1.0, t)) * _keep_fade(x, z))

## Rivers: every valley holds a winding stream through its centre. Returns 0..1 (1 = river bed) for the point; 0 outside valleys.
const RIVER_DEPTH := -0.9
static func river_at(world_seed: int, x: float, z: float) -> float:
	if not _ready_flag: warm_up()
	var ix := floori(x / LF_CELL)
	var iz := floori(z / LF_CELL)
	var info := _lf_info(world_seed, ix, iz)
	if info.is_empty() or int(info[0]) != LF_VALLEY: return 0.0
	var c := Vector2(float(info[1]), float(info[2]))
	var r: float = info[3]
	var rel := Vector2(x, z) - c
	if rel.length() >= r: return 0.0
	var ang := TAU * _lf_hash(world_seed, ix, iz, 30)
	var dir := Vector2(cos(ang), sin(ang))
	var perp := Vector2(-dir.y, dir.x)
	var s := rel.dot(dir)
	var k := 0.035 + 0.02 * _lf_hash(world_seed, ix, iz, 31)
	var amp := 14.0 + 12.0 * _lf_hash(world_seed, ix, iz, 32)
	var phase := TAU * _lf_hash(world_seed, ix, iz, 33)
	var lateral := rel.dot(perp) - amp * sin(s * k + phase)
	var slope := amp * k * cos(s * k + phase)
	var dist := absf(lateral) / sqrt(1.0 + slope * slope)
	var width := 3.2 + 1.8 * _lf_hash(world_seed, ix, iz, 34)
	var ends := 1.0 - smoothstep(0.7, 0.95, absf(s) / r)          # the stream starts at a spring and ends in a pool
	var f := (1.0 - smoothstep(width * 0.45, width, dist)) * ends
	return f * _keep_fade(x, z) if f > 0.0 else 0.0

## Lumera Sky Isle: a small landing atoll at sea level and sheer sky pillars (flat tops 65-110 m up) with open sea between them.
## A heightfield cannot hang in the air, so the pillars rise from the sea; the way up is a flying mount or the airship.
## x,y = offset from the island centre, z = pillar radius, w = top height. The first pillar carries lm_lumera_glowstones.
const SKY_PILLARS := [Vector4(800, 600, 140, 95), Vector4(-700, 500, 110, 75), Vector4(300, -900, 120, 105), Vector4(-500, -700, 90, 65),
	Vector4(1200, -200, 100, 85), Vector4(-1100, -300, 100, 110), Vector4(100, 1100, 95, 70)]
const SKY_ATOLL_R0 := 240.0
const SKY_ATOLL_R1 := 330.0

static func _sky_isle_height(x: float, z: float, center: Vector2, h: float) -> float:
	var rel := Vector2(x, z) - center
	var atoll := 1.0 - smoothstep(SKY_ATOLL_R0, SKY_ATOLL_R1, rel.length())
	var out := lerpf(-3.0, minf(h, 4.5), atoll)
	for pl in SKY_PILLARS:
		var d := rel.distance_to(Vector2(pl.x, pl.y))
		if d > pl.z: continue
		var wall := 1.0 - smoothstep(0.82, 1.0, d / pl.z)
		out = maxf(out, lerpf(-3.0, pl.w, wall))
	return out

static func biome_at(world_seed: int, x: float, z: float) -> String:
	if is_water(world_seed, x, z): return "coral_reef"
	var i := island_index_at(world_seed, x, z)
	if i < 0: return "coral_reef"
	var distance := Vector2(x, z).length()
	if i == 0 and distance <= STARTER_RADIUS:
		# Original starter-basin rules (unchanged) so existing worlds keep their resources.
		if Vector2(x, z).distance_to(VOLCANO_CENTER) < VOLCANO_RADIUS: return "ember_isle"
		var mountain_distance := Vector2(x, z).distance_to(MOUNTAIN_CENTER)
		if mountain_distance < 18.0: return "frost_highlands"
		if mountain_distance < MOUNTAIN_RADIUS: return "rocky_hills"
		if distance > 90.0 and _noise(world_seed + 7, x, z, 0.02) > 0.2: return "rocky_hills"
		if distance > 20.0 and x < -25.0 and _noise(world_seed + 13, x, z, 0.035) > -0.2: return "pine_forest"
		if distance > 45.0 and _noise(world_seed + 21, x, z, 0.05) > 0.35: return "pine_forest"
		return "meadow"
	if coast_distance_at(world_seed, x, z) < 60.0: return "shore"
	var k := _nearest_region(world_seed, i, x, z)
	var biome := "meadow" if k < 0 else str(_reg_biome[k])
	if biome == "meadow" or biome == "pine_forest":          # designed peaks turn bare and rocky (and icy when very high)
		var lf := landform_at(world_seed, x, z)
		if lf > 30.0: return "frost_highlands"
		if lf > 9.0: return "rocky_hills"
	# Sprinkle the neighbouring-terrain feel: small rocky / pine patches inside meadow regions.
	if biome == "meadow" and _noise(CANON_SEED + 7, x, z, 0.004) > 0.45: return "rocky_hills"
	if biome == "meadow" and _noise(CANON_SEED + 21, x, z, 0.003) > 0.35: return "pine_forest"
	return biome

## Visual theme of the ground ("desert", "glacier", ...), used only for colouring/scatter. Starter basin and
## shore keep the biome-based look (returns "").
static func look_at(world_seed: int, x: float, z: float) -> String:
	var i := island_index_at(world_seed, x, z)
	if i < 0: return ""
	if i == 0 and Vector2(x, z).length() <= STARTER_RADIUS: return ""
	if coast_distance_at(world_seed, x, z) < 60.0: return ""
	var k := _nearest_region(world_seed, i, x, z)
	return "" if k < 0 else str(_reg_look[k])

static func is_water(world_seed: int, x: float, z: float) -> bool:
	return height_at(world_seed, x, z) <= Rules.WATER_LEVEL

static func slope_at(world_seed: int, x: float, z: float) -> float:
	var h := height_at(world_seed, x, z)
	var hx := height_at(world_seed, x + 1.0, z)
	var hz := height_at(world_seed, x, z + 1.0)
	return Vector2(hx - h, hz - h).length()

## Smooth deterministic value noise in [-1, 1]. (The old version was white noise, which made the
## hills spiky.) Pure math: no RNG state, identical on every device.
static func _noise(seed: int, x: float, z: float, scale: float) -> float:
	var sx := x * scale + float(seed % 997) * 0.173
	var sz := z * scale - float(seed % 991) * 0.137
	var ix := floori(sx)
	var iz := floori(sz)
	var fx := sx - float(ix)
	var fz := sz - float(iz)
	var ux := fx * fx * (3.0 - 2.0 * fx)
	var uz := fz * fz * (3.0 - 2.0 * fz)
	var v00 := _lattice(ix, iz)
	var v10 := _lattice(ix + 1, iz)
	var v01 := _lattice(ix, iz + 1)
	var v11 := _lattice(ix + 1, iz + 1)
	return lerpf(lerpf(v00, v10, ux), lerpf(v01, v11, ux), uz)

static func _lattice(ix: int, iz: int) -> float:
	var value := sin(float(ix) * 127.1 + float(iz) * 311.7) * 43758.5453
	return (value - floor(value)) * 2.0 - 1.0

# STATUS: PARTIAL
# NOTE: headless-verified only; not tested on a phone
class_name AiColony
extends RefCounted

const MEMBERS_PER_COLONY := 6
const NAMES := ["Greenfold", "Ashmere", "Brookhaven", "Cedar Hollow", "Dunemark", "Emberlea", "Frostgate", "Gladewick", "Hearthstone", "Ironvale", "Juniper Rest", "Kestrel Point"]
const NAMES_FA := ["سبزدشت", "خاکستری", "جویبار", "دره سدر", "ماسه‌زار", "شعله‌گاه", "یخ‌دروازه", "چمن‌کوه", "کانون", "آهن‌دره", "عرعرستان", "شاهین‌گاه"]

## Colonies need drinking water within ~65 m and a quiet biome. Inland water is rare, so instead of walking a fixed ring we scan 288
## candidate sites (12 rings x 24 directions), keep the ones with water, and pick the calmest ones that are at least 90 m apart.
static func ensure(sim: Simulation, population: Dictionary) -> Array:
	var want := maxi(1, ceili(float(int(population.get("target_size", 12))) / float(MEMBERS_PER_COLONY)))
	var cols: Array = population.get("colonies", [])
	if cols.size() >= want:
		return cols
	var center := sim.spawn_point()
	var seed := sim.world.world_seed
	var cands: Array = []
	for r in range(90, 400, 26):
		for k in 24:
			var ang := TAU * float(k) / 24.0 + float(r) * 0.013
			var x := center.x + cos(ang) * float(r)
			var z := center.z + sin(ang) * float(r)
			if TerrainSampler.is_water(seed, x, z) or TerrainSampler.slope_at(seed, x, z) > 0.45: continue
			var wet := _water_near(seed, x, z)
			cands.append({"x": x, "z": z, "score": _biome_danger(sim, x, z) * 100.0 + float(r) * 0.04 + (0.0 if wet else 1000.0)})
	cands.sort_custom(func(a, b): return float(a["score"]) < float(b["score"]))
	while cols.size() < want:
		var picked := {}
		var checked := 0
		var best_score := 1e12
		for cand in cands:
			var too_close := false
			for c in cols:
				if Vector2(float(c["center"][0]) - float(cand["x"]), float(c["center"][1]) - float(cand["z"])).length() < 90.0: too_close = true
			if too_close: continue
			# the calmest few: generate their chunks and count creatures that are already there
			WorldGenerator.ensure_around(sim, Vector3(float(cand["x"]), 0.0, float(cand["z"])), 2)
			var total := float(cand["score"]) + float(_hostiles_near(sim, float(cand["x"]), float(cand["z"]), 70.0)) * 6.0
			if total < best_score: best_score = total; picked = cand
			checked += 1
			if checked >= 6: break
		if picked.is_empty():
			picked = {"x": center.x + 120.0 * float(cols.size() + 1), "z": center.z}
		var i := cols.size()
		cols.append({"id": i, "name": NAMES[i % NAMES.size()], "name_fa": NAMES_FA[i % NAMES_FA.size()], "center": [float(picked["x"]), float(picked["z"])]})
	population["colonies"] = cols
	return cols

static func colony_of(index: int) -> int:
	return int(index / MEMBERS_PER_COLONY)

static func center_of(population: Dictionary, index: int) -> Vector3:
	var cols: Array = population.get("colonies", [])
	if cols.is_empty():
		return Vector3.INF
	var c: Dictionary = cols[mini(colony_of(index), cols.size() - 1)]
	return Vector3(float(c["center"][0]), 0.0, float(c["center"][1]))

## A member's own house plot: a small offset from the colony centre so houses form a village instead of one pile.
static func plot_of(population: Dictionary, index: int) -> Vector3:
	var c := center_of(population, index)
	if c == Vector3.INF:
		return c
	var slot := index % MEMBERS_PER_COLONY
	var ang := float(slot) * TAU / float(MEMBERS_PER_COLONY) + float(colony_of(index)) * 0.5
	return c + Vector3(cos(ang), 0.0, sin(ang)) * 11.0

static func nearest_human_dist(sim: Simulation, pos: Vector3) -> float:
	var best := INF
	for h in sim.world.players:
		var p: Dictionary = sim.world.players[h]
		if bool(p.get("is_ai", false)):
			continue
		var d := Vector2(p["pos"].x - pos.x, p["pos"].z - pos.z).length()
		best = minf(best, d)
	return best

## Share of hostile creatures in the spawn table of the biomes around a point (centre + 4 points 35 m away): golem country is bad land for a village.
static func _biome_danger(sim: Simulation, x: float, z: float) -> float:
	var worst := 0.0
	for off in [Vector2.ZERO, Vector2(35, 0), Vector2(-35, 0), Vector2(0, 35), Vector2(0, -35)]:
		var b := sim.data.get_def("biomes", TerrainSampler.biome_at(sim.world.world_seed, x + off.x, z + off.y))
		var w: Dictionary = b.get("creatures", {})
		var total := 0.0
		var hostile := 0.0
		for cid in w:
			total += float(w[cid])
			if str(sim.data.get_def("creatures", str(cid)).get("behavior", "")) == "hostile": hostile += float(w[cid])
		if total > 0.0: worst = maxf(worst, hostile / total)
	return worst

## Hostile creatures (golems, wolves...) within r metres: colonies are founded away from them.
static func _hostiles_near(sim: Simulation, x: float, z: float, r: float) -> int:
	var n := 0
	for cid in sim.world.creatures:
		var c: Dictionary = sim.world.creatures[cid]
		if absf(c["pos"].x - x) > r or absf(c["pos"].z - z) > r: continue
		if str(sim.data.get_def("creatures", str(c.get("type", ""))).get("behavior", "")) == "hostile": n += 1
	return n

static func _water_near(seed: int, x: float, z: float) -> bool:
	for r in [25.0, 45.0, 65.0]:
		for k in 8:
			var ang := float(k) * TAU / 8.0
			if TerrainSampler.is_water(seed, x + cos(ang) * r, z + sin(ang) * r): return true
	return false

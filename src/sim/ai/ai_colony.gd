# STATUS: PARTIAL
# NOTE: headless-verified only; not tested on a phone
class_name AiColony
extends RefCounted

const MEMBERS_PER_COLONY := 6
const NAMES := ["Greenfold", "Ashmere", "Brookhaven", "Cedar Hollow", "Dunemark", "Emberlea", "Frostgate", "Gladewick", "Hearthstone", "Ironvale", "Juniper Rest", "Kestrel Point"]
const NAMES_FA := ["سبزدشت", "خاکستری", "جویبار", "دره سدر", "ماسه‌زار", "شعله‌گاه", "یخ‌دروازه", "چمن‌کوه", "کانون", "آهن‌دره", "عرعرستان", "شاهین‌گاه"]

## Colonies are spread on a ring around the spawn; positions are chosen on dry, gentle land and stored in the population flag.
static func ensure(sim: Simulation, population: Dictionary) -> Array:
	var want := maxi(1, ceili(float(int(population.get("target_size", 12))) / float(MEMBERS_PER_COLONY)))
	var cols: Array = population.get("colonies", [])
	var center := sim.spawn_point()
	var seed := sim.world.world_seed
	while cols.size() < want:
		var i := cols.size()
		var best := Vector2(center.x + 120.0, center.z)
		for attempt in 24:
			var ang := float(i) * 2.399963229728653 + float(attempt) * 0.71
			var r := 110.0 + float(i % 4) * 55.0 + float(attempt) * 9.0
			var x := center.x + cos(ang) * r
			var z := center.z + sin(ang) * r
			if TerrainSampler.is_water(seed, x, z) or TerrainSampler.slope_at(seed, x, z) > 0.45:
				continue
			best = Vector2(x, z)
			break
		cols.append({"id": i, "name": NAMES[i % NAMES.size()], "name_fa": NAMES_FA[i % NAMES_FA.size()], "center": [best.x, best.y]})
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

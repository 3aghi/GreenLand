extends RefCounted
## Owner directive "everything is connected" (docs/team/OWNER_INTERCONNECTED_WORLD.md): signature materials sit on specific
## islands, higher-tier recipes need several islands, and no signature material depends on a single source.

const SIGNATURE := {
	"sky_ore": ["sky_ore_vein", "hawk_spire"], "frost_salt": ["frost_salt_deposit", "borealis"], "glow_pearl": ["glow_oyster", "lantern_shoals"],
	"ember_crystal": ["ember_crystal_node", "pyrrhos"], "star_shard": ["star_shard_node", "sunken_observatory"],
	"storm_glass": ["storm_glass_cluster", "stormcape"], "frostfang_shard": ["frostfang_ice_node", "frostfang_reach"],
	"origin_core": ["origin_core_node", "origin_peak"],
}

func _islands(data: GameData, item: String, memo: Dictionary) -> Dictionary:
	if memo.has(item): return memo[item]
	var out := {}
	memo[item] = out
	if SIGNATURE.has(item):
		out[SIGNATURE[item][1]] = true
		return out
	for rid in data.tables["recipes"]:
		var r: Dictionary = data.tables["recipes"][rid]
		if (r["outputs"] as Dictionary).has(item):
			for input in r["inputs"]:
				for isl in _islands(data, str(input), memo): out[isl] = true
			break
	return out

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "game data loads")
	var world := WorldDef.load_default()
	var sites := {}
	for h in world.habitats():
		if str(h.get("kind", "")) == "resource_site": sites[str(h.get("node", ""))] = h
	var region_island := {}
	for r in world.regions(): region_island[str(r["id"])] = str(r["island"])
	for item in SIGNATURE:
		var node: String = SIGNATURE[item][0]
		var island: String = SIGNATURE[item][1]
		t.check(sites.has(node), "%s has a resource site" % item)
		if sites.has(node): t.eq(region_island[str(sites[node]["region"])], island, "%s site is on %s" % [item, island])
		var loot: Dictionary = data.get_def("loot_tables", "loot_" + node)
		var drops := false
		for e in loot.get("entries", []): if str(e["item"]) == item: drops = true
		t.check(drops, "%s node drops the item" % item)
		# a second, independent route: boss loot or a merchant offer
		var second := false
		for cid in data.tables["creatures"]:
			if (data.tables["creatures"][cid].get("loot", {}) as Dictionary).has(item): second = true
		for sid in data.tables["shops"]:
			if (data.tables["shops"][sid].get("sells", {}) as Dictionary).has(item): second = true
		for ev in data.tables.get("world_events", {}).values():
			if (ev.get("sells", {}) as Dictionary).has(item): second = true
		t.check(second, "%s has a second way to obtain it (boss, shop or event)" % item)
	var memo := {}
	t.check(_islands(data, "steel_sword", memo).size() >= 1, "steel needs a foreign material")
	t.check(_islands(data, "steel_plate", memo).size() >= 2, "steel plate needs two islands (%s)" % str(_islands(data, "steel_plate", memo).keys()))
	t.check(_islands(data, "mythril_sword", memo).size() >= 3, "mythril sword needs three islands (%s)" % str(_islands(data, "mythril_sword", memo).keys()))
	t.check(_islands(data, "titan_blade", memo).size() >= 4, "titan blade needs four islands (%s)" % str(_islands(data, "titan_blade", memo).keys()))
	t.check(_islands(data, "crown_of_origin", memo).size() >= 6, "crown of origin needs six islands (%s)" % str(_islands(data, "crown_of_origin", memo).keys()))
	t.check(_islands(data, "iron_sword", memo).is_empty(), "early iron gear needs no foreign island")
	t.check(_islands(data, "wooden_sword", memo).is_empty(), "starter gear needs no foreign island")

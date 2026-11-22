extends RefCounted
## No dead-end loot: every gatherable flower/fur/fang/truffle/ornamental fish feeds a recipe or sells, and enchant stones are craftable.

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "item uses: data loads")
	var used := {}
	for rid in data.table("recipes"):
		for k in data.get_def("recipes", rid).get("inputs", {}): used[k] = true
	var sold := {}
	for sid in data.table("shops"):
		for k in data.get_def("shops", sid).get("buys", {}): sold[k] = true
	for id in ["rose", "daisy", "buttercup", "lupine", "amethyst_bud", "red_lily", "blue_lily", "spotted_mushroom", "rabbit_fur", "fang", "truffle", "glassfin", "moon_koi", "coral_betta"]:
		t.check(used.has(id) and sold.has(id), "%s has a crafting use and a buyer" % id)
	var makes_stone := false
	for rid in data.table("recipes"):
		if data.get_def("recipes", rid).get("outputs", {}).has("enchant_stone"): makes_stone = true
	t.check(makes_stone, "enchant_stone can be crafted")
	for id in ["lantern", "iron_fishing_rod", "hearty_stew", "trail_rations", "ring_of_the_wolf", "frost_ring", "swift_draught", "fang_necklace", "fur_gloves", "truffle_feast", "koi_banquet", "floral_tonic"]:
		t.check(data.has_def("items", id) and data.has_def("recipes", id), "%s item and recipe exist" % id)

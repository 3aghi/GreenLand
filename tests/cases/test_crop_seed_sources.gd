extends RefCounted
## Integration: every crop seed in the game can actually be obtained (shop, loot or recipe).

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "game data loads")
	var obtainable := {}
	for sid in data.table("shops"):
		for item in data.get_def("shops", str(sid)).get("sells", {}): obtainable[str(item)] = true
	for lid in data.table("loot_tables"):
		var tbl: Variant = data.get_def("loot_tables", str(lid))
		var entries: Array = tbl.get("entries", []) if tbl is Dictionary else (tbl as Array)
		for e in entries: if e is Dictionary and e.has("item"): obtainable[str(e["item"])] = true
	for rid in data.table("recipes"):
		for item in data.get_def("recipes", str(rid)).get("outputs", {}): obtainable[str(item)] = true
	for q in data.table("quests"):
		for item in data.get_def("quests", str(q)).get("rewards", {}).get("items", {}): obtainable[str(item)] = true
	for seed in data.table("crops"):
		t.check(obtainable.has(str(seed)), "seed %s can be obtained" % seed)

extends RefCounted
## Adventure Guild rank quests and treasure-map sales in settlement shops.

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "game data loads")
	var last_xp := 0
	for id in ["guild_bronze", "guild_silver", "guild_gold", "guild_platinum", "guild_mythril", "guild_origin"]:
		var q := data.get_def("quests", id)
		t.check(not q.is_empty(), "%s exists" % id)
		var xp := int(q.get("rewards", {}).get("xp", 0))
		t.check(xp > last_xp, "%s pays more than the previous rank" % id)
		last_xp = xp
	var dungeons := 0
	for lm in WorldDef.load_default().landmarks():
		if str(lm.get("kind", "")) == "dungeon": dungeons += 1
	t.check(dungeons >= 8, "world has the 8 dungeons the top guild rank asks for")
	for shop in ["village_merchant", "frost_trader", "forge_merchant", "reef_trader"]:
		var sells: Dictionary = data.get_def("shops", shop).get("sells", {})
		t.check(sells.has("weathered_map") and sells.has("treasure_compass"), "%s sells treasure map and compass" % shop)
	t.check(SettlementSystem.shop_for({"kind": "settlement"}, "tundra") == "frost_trader", "tundra settlements use the frost trader")

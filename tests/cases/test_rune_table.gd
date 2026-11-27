extends RefCounted
## Rune table: stationed enchanting, chosen elements, and the elemental weapon procs.

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "content loads")
	for id in ["rune_fire", "rune_frost", "rune_storm", "rune_ancient"]:
		t.check(data.has_def("items", id) and data.has_def("recipes", id), "%s item + recipe exist" % id)
		t.eq(str(data.get_def("recipes", id).get("station", "")), "rune_table", "%s is made at the rune table" % id)
	var sim := Simulation.new(data)
	sim.add_player("m", "Mage")
	var p: Dictionary = sim.world.players["m"]
	p["level"] = 30
	p["inv"] = {"wooden_spear": 1, "stone": 10, "crystal": 2, "plank": 4, "rune_fire": 1, "rune_frost": 1, "rune_storm": 1, "rune_ancient": 1}
	sim.submit("m", {"type": Ids.CMD_EQUIP, "item_id": "wooden_spear", "slot": "weapon"})
	# blueprint gate: refused until the design is learned from its blueprint item
	var table_cmd := {"type": Ids.CMD_PLACE_STRUCTURE, "building_id": "rune_table", "pos": p["pos"] + Vector3(2, 0, 0), "yaw": 0.0}
	t.eq(str(sim.submit("m", table_cmd).get("error", "")), "blueprint_required", "rune table needs its blueprint")
	p["inv"]["bp_rune_table"] = 1
	var learned := sim.submit("m", {"type": Ids.CMD_USE_ITEM, "item_id": "bp_rune_table"})
	t.check(bool(learned.get("ok", false)) and (p["blueprints"] as Array).has("rune_table"), "using a blueprint teaches the design")
	t.eq(int(p["inv"].get("bp_rune_table", 0)), 0, "blueprint is consumed")
	p["inv"]["bp_rune_table"] = 1
	t.eq(str(sim.submit("m", {"type": Ids.CMD_USE_ITEM, "item_id": "bp_rune_table"}).get("error", "")), "already_known", "a known design is not re-learned")
	for bp in ["bp_water_pump", "bp_kitchen_range", "bp_rune_table"]:
		t.check(float(data.get_def("shops", "harbor_trader").get("sells", {}).get(bp, 0)) > 0.0, "%s is sold by the harbor trader" % bp)
	t.eq(str(sim.submit("m", {"type": Ids.CMD_ENCHANT, "item_slot": "weapon", "rune": "rune_fire"}).get("error", "")), "need_rune_table", "runes need the table too")
	t.check(bool(sim.submit("m", {"type": Ids.CMD_PLACE_STRUCTURE, "building_id": "rune_table", "pos": p["pos"] + Vector3(2, 0, 0), "yaw": 0.0}).get("ok", false)), "rune table placed")
	t.eq(str(sim.submit("m", {"type": Ids.CMD_ENCHANT, "item_slot": "head", "rune": "rune_fire"}).get("error", "")), "empty_slot", "empty slot refused")
	t.eq(str(sim.submit("m", {"type": Ids.CMD_ENCHANT, "item_slot": "weapon", "rune": "bogus"}).get("error", "")), "unknown_rune", "unknown rune refused")
	var rows: Array = RuneTableUI.rows(p)
	t.eq(rows.size(), 1, "one row for the one equipped slot")
	# every rune picks its element, spends itself, and can be replaced
	for rune in EnchantSystem.RUNES:
		var res := sim.submit("m", {"type": Ids.CMD_ENCHANT, "item_slot": "weapon", "rune": rune})
		t.check(bool(res.get("ok", false)) and str(res.get("affix", "")) == str(EnchantSystem.RUNES[rune]), "%s applies %s" % [rune, EnchantSystem.RUNES[rune]])
		t.eq(int(p["inv"].get(rune, 0)), 0, "%s was spent" % rune)
	t.eq(str(sim.submit("m", {"type": Ids.CMD_ENCHANT, "item_slot": "weapon", "rune": "rune_fire"}).get("error", "")), "need_rune", "no rune, no enchant")

	# procs: fire adds damage, ancient heals, frost stuns, storm arcs
	var hits := {}
	for element in ["fire", "frost", "storm", "ancient"]:
		var s2 := Simulation.new(data)
		s2.add_player("m", "Mage")
		var pl: Dictionary = s2.world.players["m"]
		pl["equip"] = {"weapon": "wooden_spear"}
		pl["affixes"] = {"weapon": {"id": element, "power": 1.0}}
		pl["hp"] = 50.0
		var ids: Array = []
		for k in 3:
			var cid := s2.world.new_id("c")
			s2.world.creatures[cid] = {"id": cid, "type": "wolf", "hp": 500.0, "max_hp": 500.0, "alive": true, "owner": "", "tamed": false, "map_id": 1, "pos": pl["pos"] + Vector3(2 + k, 0, 0)}
			ids.append(cid)
		var before: float = s2.world.creatures[ids[0]]["hp"]
		var other_before: float = s2.world.creatures[ids[1]]["hp"]
		s2.rng.seed = 7
		for k in 12: EnchantSystem.on_hit(s2, "m", ids[0], 20.0)
		match element:
			"fire": t.check(s2.world.creatures[ids[0]]["hp"] < before, "fire burns the target")
			"frost": t.check(bool(s2.world.creatures[ids[0]].get("stunned", false)), "frost eventually freezes the target")
			"storm": t.check(s2.world.creatures[ids[1]]["hp"] < other_before, "storm arcs to a neighbour")
			"ancient": t.check(float(pl["hp"]) > 50.0, "ancient steals life")

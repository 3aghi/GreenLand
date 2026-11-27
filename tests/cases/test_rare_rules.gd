extends RefCounted
## Rarity rules for gathering: weather-gated, night-only and skill-gated nodes, plus the elixir recipe chain.

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "data loads")
	var sim := Simulation.new(data)
	sim.add_player("g", "G")
	var p: Dictionary = sim.world.players["g"]
	p["inv"] = {}
	p["equip"] = {}
	sim.world.flags["weather"] = "clear"
	sim.world.hour = 12.0
	var truffle := sim.spawn_node("fog_truffle_patch", p["pos"] + Vector3(1, 0, 0))
	p["skills"] = {"gathering": 1}
	t.eq(str(sim.submit("g", {"type": Ids.CMD_GATHER, "node_id": truffle}).get("error", "")), "wrong_weather", "fog truffles need fog")
	sim.world.flags["weather"] = "fog"
	t.eq(str(sim.submit("g", {"type": Ids.CMD_GATHER, "node_id": truffle}).get("error", "")), "skill_too_low", "and gathering skill 3")
	p["skills"]["gathering"] = 3
	t.check(bool(sim.submit("g", {"type": Ids.CMD_GATHER, "node_id": truffle}).get("ok", false)), "fog + skill: gather works")
	var orchid := sim.spawn_node("moon_orchid_plant", p["pos"] + Vector3(1, 0, 1))
	p["skills"]["gathering"] = 4
	t.eq(str(sim.submit("g", {"type": Ids.CMD_GATHER, "node_id": orchid}).get("error", "")), "night_only", "moon orchids only at night")
	sim.world.hour = 23.0
	t.check(bool(sim.submit("g", {"type": Ids.CMD_GATHER, "node_id": orchid}).get("ok", false)), "at night it can be picked")
	var geode := sim.spawn_node("stormglass_geode", p["pos"] + Vector3(-1, 0, 0))
	p["skills"]["gathering"] = 6
	p["inv"]["iron_pickaxe"] = 1
	sim.submit("g", {"type": Ids.CMD_EQUIP, "item_id": "iron_pickaxe", "slot": "tool"})
	sim.world.flags["weather"] = "clear"
	t.eq(str(sim.submit("g", {"type": Ids.CMD_GATHER, "node_id": geode}).get("error", "")), "wrong_weather", "geodes need a storm")
	for k in ["night_only", "wrong_weather", "skill_too_low"]:
		Localization.language = "fa"
		Localization._loaded_lang = ""
		t.check(Localization.tr_key("reject." + k) != "reject." + k, "reject text exists: " + k)
	var r: Dictionary = data.get_def("recipes", "tempest_elixir")
	t.check(not r.is_empty() and str(r["station"]) == "alchemy_table", "elixir recipe exists")

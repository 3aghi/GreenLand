extends RefCounted
## Regression tests for bugs found when v046 was first run in Godot: dead quests, invalid boss types,
## repeatable dungeon loot, missing Persian strings and the unknown "farming" skill.

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "data loads")
	var sim := Simulation.new(data)
	sim.add_player("q", "Quester")
	var p: Dictionary = sim.world.players["q"]
	var quest_sys := QuestSystem.new()
	# tame (any creature), kill (types list), build (ids list), map and dungeon objectives are all reachable
	p["tamed"] = {"sheep": 1}
	p["kills"] = {"imp": 1, "skeleton": 2}
	p["built"] = {"floor_wood": 1, "wall_wood": 2, "bed": 1}
	p["visited_maps"] = {"2": true}
	p["dungeons_cleared"] = {"starter_ruins": true}
	for qid in ["tame_first", "night_survivor", "build_home", "map_explorer", "dungeon_clear"]:
		var def := data.get_def("quests", qid)
		var done := true
		for o in def.get("objectives", []):
			if quest_sys._objective_progress(sim, p, o) < int(o.get("count", 1)): done = false
		t.check(done, "quest %s can be completed" % qid)
	# bosses use creature ids that exist
	for cid in sim.world.creatures:
		var c: Dictionary = sim.world.creatures[cid]
		if bool(c.get("boss", false)): t.check(data.has_def("creatures", str(c.get("type", ""))), "boss %s has a creature definition" % cid)
	# the farming skill exists so farming recipes are craftable at their min level
	t.check(data.has_def("skills", "farming"), "farming skill defined")
	# dungeon loot is paid once per player
	var d := Simulation.new(data)
	d.add_player("d", "D")
	var dp: Dictionary = d.world.players["d"]
	dp["inv"] = {}
	dp["pos"] = d.world.flags["starter_ruins"]["entrance"]
	d.submit("d", {"type": Ids.CMD_DUNGEON_ENTER})
	d.world.creatures["boss_starter_ruins"]["alive"] = false
	d.world.creatures["boss_starter_ruins"]["hp"] = 0.0
	d.submit("d", {"type": Ids.CMD_DUNGEON_EXIT})
	var coins_first := int(dp["inv"].get("coin", 0))
	t.check(coins_first > 0, "first clear pays loot")
	dp["pos"] = d.world.flags["starter_ruins"]["entrance"]
	d.submit("d", {"type": Ids.CMD_DUNGEON_ENTER})
	d.submit("d", {"type": Ids.CMD_DUNGEON_EXIT})
	t.eq(int(dp["inv"].get("coin", 0)), coins_first, "re-entering a cleared dungeon does not pay again")

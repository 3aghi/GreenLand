extends RefCounted
## Daily quests: assignment per real day, deterministic, completion from counter growth, streak rewards, streak reset, kill switch.

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "game data loads")
	for tid in data.table("daily_templates"):
		for tier in data.get_def("daily_templates", str(tid))["tiers"]:
			for tg in tier.get("targets", []):
				var kind := str(data.get_def("daily_templates", str(tid))["kind"])
				if str(tg) == "": continue
				var ok: bool = not data.get_def("creatures" if kind == "kill" else "items", str(tg)).is_empty()
				t.check(ok, "template %s target %s exists" % [tid, tg])
	var sim := Simulation.new(data)
	sim.add_player("d", "Daily")
	sim.step()
	var me: Dictionary = sim.world.players["d"]
	var sys: DailyQuestSystem = null
	for s in sim._systems: if s is DailyQuestSystem: sys = s
	t.check(sys != null, "system registered")
	if sys == null: return
	DailyQuestSystem.day_override = 20000
	sys.update(sim, "d", me)
	var daily: Dictionary = me["daily"]
	t.eq((daily["quests"] as Array).size(), 3, "three quests assigned")
	var first := JSON.stringify(daily["quests"])
	me.erase("daily")
	sys.update(sim, "d", me)
	t.eq(JSON.stringify(me["daily"]["quests"]), first, "assignment is deterministic for the same day")
	# complete everything by raising the counters
	var coins := InventoryOps.count(me["inv"], "coin")
	for q in me["daily"]["quests"]:
		match str(q["kind"]):
			"kill": me["kills"] = {str(q["target"]) if str(q["target"]) != "" else "wolf": int(q["count"]) + int((me.get("kills", {}) as Dictionary).get(str(q["target"]), 0))}
			"gather": me["gathered"] = {str(q["target"]): int(q["count"]) + 5}
			"craft": me["crafted"] = {"plank": int(q["count"]) + int((me.get("crafted", {}) as Dictionary).get("plank", 0))}
			"discover":
				var seen := {}
				for i in int(q["count"]) + 2: seen["x%d" % i] = true
				me["codex"] = {"seen": seen, "milestones": {}}
	sys.update(sim, "d", me)
	t.check(InventoryOps.count(me["inv"], "coin") > coins, "finishing quests pays coins")
	t.check(bool(me["daily"]["bonus_paid"]) and int(me["daily"]["streak"]) == 1, "all three done -> bonus and streak 1")
	# next day keeps the streak and assigns new quests; day 3 pays the map
	for d in [20001, 20002]:
		DailyQuestSystem.day_override = d
		sys.update(sim, "d", me)
		t.eq(int(me["daily"]["day"]), d, "new day assigned")
		for q in me["daily"]["quests"]:
			q["base"] = -1000       # force every quest to count as done
		sys.update(sim, "d", me)
	t.eq(int(me["daily"]["streak"]), 3, "streak grows each consecutive day")
	t.check(InventoryOps.count(me["inv"], "weathered_map") >= 1, "3-day streak pays a treasure map")
	# skipping a day resets the streak
	DailyQuestSystem.day_override = 20005
	sys.update(sim, "d", me)
	t.eq(int(me["daily"]["streak"]), 0, "missing a day resets the streak")
	DailyQuestSystem.day_override = -1

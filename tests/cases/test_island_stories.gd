extends RefCounted
## Island story quests: every island has one, all objective keys exist in the Codex catalog, completing them pays the signature material.

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "game data loads")
	var cat := CodexSystem.catalog(data)
	var islands := {}
	for isl in WorldDef.load_default().islands(): islands[str(isl["id"])] = true
	for isl in islands:
		var q := data.get_def("quests", "story_" + isl)
		t.check(not q.is_empty(), "island %s has a story quest" % isl)
		if q.is_empty(): continue
		for o in q["objectives"]:
			t.eq(str(o["type"]), "codex", "%s objective is a codex objective" % isl)
			var cat_name := str(o["key"]).get_slice(":", 0)
			var id := str(o["key"]).get_slice(":", 1)
			t.check((cat[cat_name] as Array).has(id), "%s: %s exists in the codex catalog" % [isl, o["key"]])
	# completion through the real quest system
	var sim := Simulation.new(data)
	sim.add_player("q", "Storyteller")
	sim.step()
	var me: Dictionary = sim.world.players["q"]
	var q2 := data.get_def("quests", "story_pearl_atoll")
	var seen := {}
	for o in q2["objectives"]: seen[str(o["key"])] = true
	me["codex"] = {"seen": seen, "milestones": {}}
	var shells := InventoryOps.count(me["inv"], "shell")
	for i in 200: sim.step()
	t.check(bool((me.get("quests", {}) as Dictionary).get("story_pearl_atoll", {}).get("completed", false)), "story completes once its codex entries are found")
	t.check(InventoryOps.count(me["inv"], "shell") >= shells + 4, "story pays its reward")

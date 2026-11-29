extends RefCounted
## v056: first-30-minutes tutorial guide (TutorialUI) picks the right next quest and has text in both languages.

func run(t: TestCtx) -> void:
	run_guide(t)
	var data := GameData.new()
	t.check(data.load_all(), "data loads")
	var defs: Dictionary = data.table("quests")
	for id in TutorialUI.STEPS:
		t.check(defs.has(id), "tutorial step %s exists in quests.json" % id)

	t.check(TutorialUI.next_step({}, 1, defs) == "first_wood", "fresh player starts at first_wood")
	var states := {"first_wood": {"completed": true}}
	t.check(TutorialUI.next_step(states, 1, defs) == "first_tool", "second step after first_wood")
	states["first_tool"] = {"completed": true}
	states["first_fire"] = {"completed": true}
	states["first_hunt"] = {"completed": true}
	# build_home needs min_level 2: a level-1 player is guided to the next reachable step instead.
	t.check(TutorialUI.next_step(states, 1, defs) == "forager", "min_level steps are skipped when level too low")
	t.check(TutorialUI.next_step(states, 2, defs) == "build_home", "min_level step appears once level is reached")
	var all := {}
	for id in TutorialUI.STEPS:
		all[id] = {"completed": true}
	t.check(TutorialUI.next_step(all, 99, defs) == "", "nothing to guide when every step is done")

	# Road to Legend: stages never go backwards and a step is never gated behind a level the ladder has not asked for yet.
	var last_stage := 1
	var reach := 12
	for id in TutorialUI.STEPS:
		var d: Dictionary = defs[id]
		t.check(int(d.get("stage", 1)) >= last_stage, "road stage does not regress at %s" % id)
		last_stage = maxi(last_stage, int(d.get("stage", 1)))
		var obj: Dictionary = (d.get("objectives", [{}]) as Array)[0]
		if str(obj.get("type", "")) == "level": reach = maxi(reach, int(obj.get("count", 1)))
		t.check(int(d.get("min_level", 1)) <= maxi(reach, 12) or int(d.get("min_level", 1)) <= reach, "%s is reachable at ladder level %d" % [id, reach])
	t.eq(last_stage, 8, "the ladder ends in stage 8 (Legend)")
	for lang in ["en", "fa"]:
		Localization.language = lang
		Localization._loaded_lang = ""
		t.check(Localization.tr_key("tutorial.title") != "tutorial.title", "%s: tutorial.title translated" % lang)
		for id in TutorialUI.STEPS:
			var key := "tutorial.hint." + id
			t.check(Localization.tr_key(key) != key, "%s: %s translated" % [lang, key])
	Localization.language = "en"
	Localization._loaded_lang = ""

func run_guide(t: TestCtx) -> void:
	var data := GameData.new()
	data.load_all()
	var nodes := {"a": {"type": "oak_tree", "pos": Vector3(30, 0, 0), "alive": true}, "b": {"type": "oak_tree", "pos": Vector3(5, 0, 5), "alive": true}, "c": {"type": "oak_tree", "pos": Vector3(1, 0, 1), "alive": false}}
	var tgt := TutorialUI.guide_target({"type": "gather", "item": "wood", "count": 5}, data, nodes, {}, Vector3.ZERO)
	t.check(tgt == Vector3(5, 0, 5), "guide points at nearest living tree (%s)" % str(tgt))
	var cr := {"x": {"type": "tusk_boar", "pos": Vector3(0, 0, -20), "hp": 10.0}}
	t.check(TutorialUI.guide_target({"type": "kill", "creature": "tusk_boar"}, data, {}, cr, Vector3.ZERO) == Vector3(0, 0, -20), "guide points at boar")
	t.check(TutorialUI.guide_target({"type": "craft", "recipe": "stone_axe"}, data, nodes, cr, Vector3.ZERO) == Vector3.INF, "craft has no pointer")
	t.check(absf(TutorialUI.arrow_angle(0.0, -10.0, 0.0)) < 0.001, "target ahead -> arrow up")
	t.check(absf(TutorialUI.arrow_angle(10.0, 0.0, 0.0) - PI * 0.5) < 0.001, "target on +x with yaw 0 -> arrow right")

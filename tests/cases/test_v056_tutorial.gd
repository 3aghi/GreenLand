extends RefCounted
## v056: first-30-minutes tutorial guide (TutorialUI) picks the right next quest and has text in both languages.

func run(t: TestCtx) -> void:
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

	for lang in ["en", "fa"]:
		Localization.language = lang
		Localization._loaded_lang = ""
		t.check(Localization.tr_key("tutorial.title") != "tutorial.title", "%s: tutorial.title translated" % lang)
		for id in TutorialUI.STEPS:
			var key := "tutorial.hint." + id
			t.check(Localization.tr_key(key) != key, "%s: %s translated" % [lang, key])
	Localization.language = "en"
	Localization._loaded_lang = ""

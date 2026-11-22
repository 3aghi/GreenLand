extends RefCounted
## SfxDirector: event -> cue mapping, distance falloff, and every cue has a real catalog file.

func run(t: TestCtx) -> void:
	t.eq(SfxDirector.cue_for(Ids.EVT_CANNON_FIRED), "cannon", "cannon event makes the cannon sound")
	t.eq(SfxDirector.cue_for(Ids.EVT_NODE_DAMAGED), "chop", "node damage chops")
	t.eq(SfxDirector.cue_for(Ids.EVT_TIME), "", "time ticks are silent")
	t.check(SfxDirector.falloff(0.0) == 1.0 and SfxDirector.falloff(SfxDirector.HEAR_RADIUS) == 0.0, "falloff runs from full volume to silence")
	t.check(SfxDirector.falloff(10.0) > SfxDirector.falloff(30.0), "farther is quieter")
	var cat: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/audio/catalog.json"))
	var sfx: Dictionary = (cat as Dictionary).get("sfx", {})
	for cue in ["chop", "break", "hit", "death", "craft", "build", "level_up", "hurt", "cannon", "slam", "splash", "gather", "ui_click", "quest"]:
		t.check(sfx.has(cue) and ResourceLoader.exists(str(sfx[cue])), "sfx cue %s has a file" % cue)

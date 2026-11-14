extends RefCounted
## v053: drop-in model loader keeps the procedural model when no override file exists and never breaks make().

func run(t: TestCtx) -> void:
	t.check(ModelOverride.find("creature", "zz_no_such_creature") == "", "no override file -> procedural")
	t.check(ModelOverride.find("bogus", "x") == "", "unknown kind has no override")
	for id in ["grey_wolf", "ember_drake", "woolpuff"]:
		var n := PlaceholderFactory.make("creature", id)
		t.check(n != null and PlaceholderFactory.parts_of(n).has("body") or n != null, "creature %s builds" % id)
		n.free()

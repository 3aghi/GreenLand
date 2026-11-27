extends RefCounted
## Emote wheel entries / geometry and the photo file name.

func run(t) -> void:
	var boy := EmoteWheelUI.items_for("kuro")
	var girl := EmoteWheelUI.items_for("yuna")
	t.check("flex" in boy and not ("curtsy" in boy), "the male hero gets the flex emote")
	t.check("curtsy" in girl and not ("flex" in girl), "female heroes get the curtsy emote")
	for items in [boy, girl, EmoteWheelUI.items_for("")]:
		t.check("sit" in items and "stand" in items and "photo" in items and "dance" in items, "wheel has the shared entries")
		for id in items:
			t.check(Localization.tr_key("emote." + str(id)) != "emote." + str(id), "label for %s" % id)
			if id not in ["photo"]:
				t.check(HumanoidMoves.handles(str(id)) or id in ["wave", "stand"], "%s maps to an animation" % id)
	var offs := EmoteWheelUI.slot_offsets(8, 100.0)
	t.check(offs.size() == 8 and (offs[0] as Vector2).distance_to(Vector2(0, -100)) < 0.01, "first slot is at the top")
	for o in offs: t.check(absf((o as Vector2).length() - 100.0) < 0.01, "slots lie on the circle")
	t.eq(PhotoModeUI.photo_path({"year": 2026, "month": 11, "day": 18, "hour": 9, "minute": 5, "second": 7}),
		"user://photos/greenland_20261118_090507.png", "photo file name")

extends RefCounted
## Covers asset fallback, localization and the bounded in-memory logger.

func run(t: TestCtx) -> void:
	Localization.set_language("en")
	t.eq(Localization.tr_key("ui.interact"), "Use", "English localization loads")
	Localization.set_language("fa")
	t.check(Localization.tr_key("ui.interact") != "ui.interact", "Persian localization loads")
	Localization.persian_digits = true
	t.eq(Localization.fmt_number(1203.0), "۱۲۰۳", "number formatting can use Persian digits")
	Localization.persian_digits = false
	var visual := AssetCatalog.make_visual("node", "oak_tree")
	t.check(visual != null and visual.get_child_count() > 0, "asset catalog falls back to placeholder art")
	visual.free()
	GameLog.clear()
	GameLog.info("test line")
	t.eq(GameLog.entries().size(), 1, "logger stores entries")
	for i in 210:
		GameLog.info("line %d" % i)
	t.eq(GameLog.entries().size(), GameLog.MAX_ENTRIES, "logger enforces ring buffer capacity")
	GameLog.clear()

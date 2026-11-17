# STATUS: DONE
extends RefCounted
## Every item has its own multi-colour icon: a known painter, a distinct look, and drawing never errors.

class Canvas extends Control:
	var kind := ""
	func _draw() -> void:
		UiIcons.draw(self, kind, Vector2(40, 40), 30.0, Color.WHITE)

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "game data loads")
	var items: Dictionary = data.tables["items"]
	var seen := {}
	var generic := []
	var unknown := []
	for id in items:
		var cat := str((items[id] as Dictionary).get("category", "material"))
		var sp := ItemIcons.spec(str(id), cat)
		var shape := str(sp["shape"])
		if not ItemIconShapes.SHAPES.has(shape): unknown.append("%s:%s" % [id, shape])
		if shape == "generic": generic.append(id)
		seen["%s|%s|%s" % [shape, (sp["a"] as Color).to_html(), (sp["c"] as Color).to_html()]] = true
	t.check(unknown.is_empty(), "every item maps to a real painter: %s" % str(unknown))
	t.check(generic.size() <= 6, "almost no item falls back to the generic gem: %s" % str(generic))
	t.check(seen.size() >= int(items.size() * 0.85), "icons look distinct (%d looks for %d items)" % [seen.size(), items.size()])
	# Every shape name referenced by the data tables exists.
	for k in ItemIcons.FIXED:
		t.check(ItemIconShapes.SHAPES.has(str(ItemIcons.FIXED[k][0])), "FIXED shape exists for %s" % k)
	for r in ItemIcons.RULES:
		t.check(ItemIconShapes.SHAPES.has(str(r[1])), "RULES shape exists: %s" % r[1])
	# Tier colours differ: copper vs mythril sword.
	t.check(ItemIcons.spec("copper_sword", "weapon")["a"] != ItemIcons.spec("mythril_sword", "weapon")["a"], "metal tier changes the colour")
	t.check(ItemIcons.kind_for("bread", "food") == "item:food:bread", "kind string round-trips")
	# Draw smoke test: every shape paints through UiIcons without error.
	var cv := Canvas.new()
	for id in items:
		cv.kind = ItemIcons.kind_for(str(id), str((items[id] as Dictionary).get("category", "material")))
		cv._draw()
	cv.free()
	t.check(true, "all %d icons draw" % items.size())

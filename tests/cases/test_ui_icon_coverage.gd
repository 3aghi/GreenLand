# STATUS: DONE
# PHASE: 7
extends RefCounted
## Every newly added world/navigation item maps to a real existing UiIcons.draw glyph.

func run(t: TestCtx) -> void:
	t.eq(UiIcons.item_icon("portal_key"), "portal", "portal item maps to a portal glyph")
	t.eq(UiIcons.item_icon("teleport_stone"), "portal", "teleport item maps to a portal glyph")
	t.eq(UiIcons.item_icon("regional_contract"), "quest", "contract item maps to a quest glyph")
	t.eq(UiIcons.item_icon("campfire_kit"), "campfire", "campfire item maps to a fire glyph")
	t.eq(UiIcons.item_icon("mountain_pass"), "mountain", "mountain item maps to a mountain glyph")
	t.eq(UiIcons.item_icon("compass"), "compass", "compass item maps to a navigation glyph")
	t.eq(UiIcons.category_icon("quest"), "quest", "quest category maps to a quest glyph")
	t.eq(UiIcons.category_icon("building"), "house", "building category maps to a house glyph")
	t.eq(UiIcons.item_icon("iron_ore"), "ore", "existing item mappings remain unchanged")
	# HUD buttons: every glyph a HUD button uses is a real, dedicated icon (no fallback dot)
	var src := FileAccess.get_file_as_string("res://src/ui/ui_icons.gd")
	for k in ["pause", "jump", "star", "compass", "quest", "house", "map", "scales", "armor", "hammer", "beasts", "balloon", "chat"]:
		t.check(src.contains('"%s":' % k), "HUD glyph %s is drawn by UiIcons" % k)

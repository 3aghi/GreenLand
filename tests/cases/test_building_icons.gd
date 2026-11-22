# STATUS: DONE
# PHASE: 9
# DEPENDS: ui/building_icons.gd, ui/build_menu_ui.gd
# SPEC: Every building has its own icon painter (no fallthrough to the generic house) and the build menu uses it.
extends RefCounted

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "data loads")
	for id in data.table("buildings"):
		t.check(BuildingIcons.has_icon(str(id)), "%s has a dedicated building icon" % id)
	var src := FileAccess.get_file_as_string("res://src/ui/build_menu_ui.gd")
	t.check(src.contains('"building:" + str(building_id)'), "build menu draws per-building icons")

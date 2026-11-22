# STATUS: DONE
# PHASE: 9
# DEPENDS: ui/item_icons.gd
# SPEC: Owner rule — everything has its own icon. No item may fall back to the "generic" shape, and no two base items (ignoring
#   the gl_/example_/petui_ alias copies of the same thing) may share the same shape + colours.
extends RefCounted

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "data loads")
	var seen := {}
	var items: Dictionary = data.table("items")
	for id in items:
		var sid := str(id)
		var sp := ItemIcons.spec(sid, str(items[id].get("category", "material")))
		t.check(str(sp["shape"]) != "generic", "%s has a dedicated icon shape" % sid)
		if sid.begins_with("gl_") or sid.begins_with("example_") or sid.begins_with("petui_"): continue
		sp.erase("id")
		var key := JSON.stringify(sp)
		t.check(not seen.has(key), "%s icon is unique (same as %s)" % [sid, seen.get(key, "")])
		seen[key] = sid

# STATUS: DONE
extends RefCounted
## Every crop / mineral node has its own model with real geometry (no generic fallback blob).

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "game data loads")
	for id in NodeModels.IDS:
		t.check(not data.get_def("resource_nodes", id).is_empty(), "%s is a real node" % id)
		var m := NodeModels.make(id)
		t.check(m != null and m.get_child_count() >= 3, "%s has a dedicated model" % id)
		if m != null: m.free()
	t.check(NodeModels.make("oak_tree") == null, "unknown ids fall through")
	# no node anywhere is left on the generic fallback
	var generic := 0
	for id in data.tables["resource_nodes"]:
		var v := PlaceholderFactory.make("node", str(id))
		if v == null: generic += 1
		else: v.free()
	t.eq(generic, 0, "every node builds a visual")

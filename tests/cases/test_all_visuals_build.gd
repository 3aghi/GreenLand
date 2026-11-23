# STATUS: DONE
# PHASE: 9
# DEPENDS: client/asset_catalog.gd
# SPEC: Release smoke test: every resource node and every building in the data builds a non-empty 3D visual (placeholder or model)
#   without a script error, so no world object is invisible or crashes on spawn.
extends RefCounted

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "data loads")
	var empty: Array = []
	for kind_table in [["node", "resource_nodes"], ["structure", "buildings"]]:
		for id in data.table(kind_table[1]):
			var v: Node3D = AssetCatalog.make_visual(kind_table[0], str(id))
			if v == null or v.get_child_count() == 0: empty.append("%s:%s" % [kind_table[0], id])
			if v != null: v.free()
	t.check(empty.is_empty(), "every node/building has a visual: " + str(empty))

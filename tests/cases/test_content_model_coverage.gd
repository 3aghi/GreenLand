extends RefCounted
## Runtime coverage for every content id: resource nodes, creatures, buildings and items.
## One view is instantiated and released at a time to keep the test's memory bounded.

const VIEW_TABLES := [
	{"table": "resource_nodes", "kind": "node"},
	{"table": "creatures", "kind": "creature"},
	{"table": "buildings", "kind": "structure"},
]

func run(t: TestCtx) -> void:
	var data: GameData = Game.data
	t.check(data != null, "GameData autoload is available to the scene test runner")
	if data == null:
		return

	for spec in VIEW_TABLES:
		var table_name := str(spec["table"])
		var kind := str(spec["kind"])
		var definitions := data.table(table_name)
		var ids: Array = definitions.keys()
		ids.sort()
		t.check(not ids.is_empty(), "%s contains content ids to validate" % table_name)
		for raw_id in ids:
			var id := str(raw_id)
			var view := PlaceholderFactory.make(kind, id)
			t.check(view is Node3D, "%s/%s creates a runtime Node3D" % [kind, id])
			if view == null:
				continue
			t.check(_has_mesh(view), "%s/%s has visible mesh geometry" % [kind, id])
			if kind == "creature":
				var parts := PlaceholderFactory.parts_of(view)
				t.check(parts.get("root") is Node3D, "creature/%s exposes a Node3D root animation part" % id)
				t.check(parts.get("body") is Node3D, "creature/%s exposes a Node3D body animation part" % id)
				for part_name in parts:
					t.check(parts[part_name] is Node3D, "creature/%s animation part %s is a Node3D" % [id, str(part_name)])
			view.free()

	var items := data.table("items")
	var item_ids: Array = items.keys()
	item_ids.sort()
	t.check(not item_ids.is_empty(), "items contains content ids to validate")
	for raw_id in item_ids:
		var id := str(raw_id)
		var definition: Dictionary = items[id]
		t.check(not definition.is_empty(), "item/%s has a non-empty definition" % id)
		var preview := ItemModelFactory.make(id, definition)
		t.check(preview is Node3D, "item/%s creates a runtime preview root" % id)
		if preview == null:
			continue
		t.check(_has_mesh(preview), "item/%s has visible mesh geometry" % id)
		preview.free()

func _has_mesh(root: Node) -> bool:
	if root is MeshInstance3D and (root as MeshInstance3D).mesh != null:
		return true
	for child in root.get_children():
		if _has_mesh(child):
			return true
	return false

extends RefCounted
## Integration gate for every imported GLB override.
## Models are instantiated one at a time so the test does not retain the full library in memory.

const MODEL_DIRS := {
	"creatures": "creature",
	"plants": "node",
	"structures": "structure",
}

func _collect_models(path: String, kind: String, out: Array) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	dir.list_dir_begin()
	var entry := dir.get_next()
	while entry != "":
		if entry.begins_with("."):
			entry = dir.get_next()
			continue
		var full_path := path.path_join(entry)
		if dir.current_is_dir():
			_collect_models(full_path, kind, out)
		elif entry.to_lower().ends_with(".glb") or entry.to_lower().ends_with(".gltf"):
			out.append({"kind": kind, "id": entry.get_basename(), "path": full_path})
		entry = dir.get_next()
	dir.list_dir_end()

func run(t: TestCtx) -> void:
	var models: Array = []
	for folder in MODEL_DIRS:
		_collect_models("res://assets/models/" + folder, str(MODEL_DIRS[folder]), models)
	models.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a["path"]) < str(b["path"])
	)
	t.check(not models.is_empty(), "installed model override library is discovered")

	for item in models:
		var kind := str(item["kind"])
		var id := str(item["id"])
		var path := str(item["path"])
		t.check(ModelOverride.find(kind, id) == path, "%s resolves through ModelOverride.find" % path)

		var view := PlaceholderFactory.make(kind, id)
		t.check(view != null, "%s creates a runtime view" % path)
		if view == null:
			continue

		var meshes := view.find_children("*", "MeshInstance3D", true, false)
		t.check(not meshes.is_empty(), "%s contains visible mesh geometry" % path)
		t.check(view.has_meta("parts"), "%s exposes the animation parts contract" % path)
		var body := view.get_node_or_null("body")
		t.check(body is Node3D, "%s exposes the expected body pivot" % path)
		if body is Node3D and body.get_child_count() > 0:
			var imported_root := body.get_child(0) as Node3D
			t.check(imported_root != null and imported_root.scale.length() > 0.001,
				"%s receives a non-zero fitted model scale" % path)
		view.free()

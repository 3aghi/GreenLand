extends RefCounted
## Every script under src/ must compile in the standalone test runner. A script that references an autoload
## by name (Game, EventBus, ...) compiles in the game but not here, and every test touching it then dies silently.

func run(t: TestCtx) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root.get_node_or_null("Game") == null:
		return   # standalone `-s` runner: autoloads are missing, so UI scripts cannot compile; use run_tests_scene.tscn
	var paths: Array[String] = []
	_collect("res://src", paths)
	paths.sort()
	t.check(paths.size() > 100, "script scan found the source tree (%d files)" % paths.size())
	for path in paths:
		var script := load(path) as GDScript
		t.check(script != null and script.can_instantiate(), "%s compiles in the test runner" % path)

func _collect(dir_path: String, out: Array[String]) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null: return
	for sub in dir.get_directories():
		_collect(dir_path + "/" + sub, out)
	for f in dir.get_files():
		if f.ends_with(".gd"): out.append(dir_path + "/" + f)

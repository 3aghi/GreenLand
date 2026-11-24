extends Node
## Same cases as run_tests.gd, but started as a scene so the project's autoloads (Game, EventBus, ...) exist.
## The `-s` runner cannot compile any script that names an autoload (hud, buttons, app flow, ...), so those are
## only covered here:  godot --headless --path . res://tests/run_tests_scene.tscn
func _ready() -> void:
	var ctx := TestCtx.new()
	var files: Array = []
	var dir := DirAccess.open("res://tests/cases")
	if dir != null:
		for f in dir.get_files():
			if f.begins_with("test_") and f.ends_with(".gd") and (OS.get_environment("ONLY").is_empty() or f.contains(OS.get_environment("ONLY"))):
				files.append(f)
	files.sort()
	for f in files:
		var script: GDScript = load("res://tests/cases/" + f)
		ctx.begin(f)
		if script == null or not script.can_instantiate():
			ctx.check(false, "test file does not compile/instantiate, so none of its checks ran")
			continue
		var case = script.new()
		if case == null or not case.has_method("run"):
			ctx.check(false, "test file has no run(t) method")
			continue
		case.run(ctx)
	print(ctx.summary())
	get_tree().quit(0 if ctx.failed == 0 else 1)

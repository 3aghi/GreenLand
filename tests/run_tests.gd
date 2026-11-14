extends SceneTree
## Headless test runner. Usage (after `godot --headless --import` once):
##   godot --headless -s res://tests/run_tests.gd
## Every file tests/cases/test_*.gd must extend RefCounted and define `func run(t: TestCtx) -> void`.

func _init() -> void:
	var ctx := TestCtx.new()
	var files: Array = []
	var dir := DirAccess.open("res://tests/cases")
	if dir != null:
		for f in dir.get_files():
			if f.begins_with("test_") and f.ends_with(".gd"):
				files.append(f)
	files.sort()
	for f in files:
		var script: GDScript = load("res://tests/cases/" + f)
		var case = script.new()
		ctx.begin(f)
		case.run(ctx)
	print(ctx.summary())
	quit(0 if ctx.failed == 0 else 1)

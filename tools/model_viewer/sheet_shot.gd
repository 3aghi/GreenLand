extends Node3D
## Renders a contact sheet (grid of normalised models) so a whole library can be browsed on a phone as images.
## xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1600x1000 res://tools/model_viewer/sheet_shot.tscn -- list.txt out.png
## list.txt: one absolute .glb/.vrm path per line (max COLS*ROWS used). Prints "SHEET i name path" lines for the manifest.
const COLS := 8
const ROWS := 5
const CELL := 2.2
const ROW_GAP := 2.8
var _f := 0
var _out := ""

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var paths := FileAccess.get_file_as_string(args[0]).split("\n", false)
	_out = args[1]
	var i := 0
	for p in paths:
		if i >= COLS * ROWS: break
		var holder := Node3D.new()
		add_child(holder)           # must be in the tree before global transforms are meaningful
		var node := _load(p)
		if node != null:
			holder.add_child(node)
			var box := _bounds(node)
			var longest := maxf(box.size.x, maxf(box.size.y, box.size.z))
			if longest > 0.0001:
				var k := 1.5 / longest
				node.scale = Vector3.ONE * k
				node.position = -box.get_center() * k + Vector3(0, 0.8, 0)
		holder.position = Vector3((i % COLS) * CELL, 0, -(i / COLS) * ROW_GAP)
		holder.rotation.y = -0.55
		print("SHEET %d %s %s" % [i, p.get_file().get_basename(), p])
		i += 1
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = ROWS * ROW_GAP * 1.0
	add_child(cam)
	var cx := (COLS - 1) * CELL * 0.5
	var cz := -(ROWS - 1) * ROW_GAP * 0.5
	cam.position = Vector3(cx, 14, cz + 14)
	cam.look_at(Vector3(cx, 0.9, cz), Vector3.UP)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.16, 0.19, 0.23)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.85, 0.85, 0.9)
	add_child(env)

func _load(path: String) -> Node3D:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(path, state) != OK: return null
	return doc.generate_scene(state) as Node3D

func _bounds(n: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var b := (n.global_transform.affine_inverse() * m.global_transform) * m.get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out

func _process(_d: float) -> void:
	_f += 1
	if _f == 5:
		get_viewport().get_texture().get_image().save_png(_out)
		get_tree().quit()

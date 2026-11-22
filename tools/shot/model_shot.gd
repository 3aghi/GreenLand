extends Node3D
## Debug viewer: loads any .glb/.gltf from disk (not only res://), frames it and saves a PNG.
## Usage: godot --path . res://tools/shot/model_shot.tscn -- model.glb out.png [node_name_to_isolate] [yaw_deg]
## Also prints the top-level node names with AABB sizes, so packs can be split.
var _frames := 0
var _out := "user://model.png"

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var path := args[0]
	_out = args[1]
	var isolate := args[2] if args.size() > 2 and args[2] != "-" else ""
	var yaw := float(args[3]) if args.size() > 3 else 20.0
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(path, state) != OK:
		print("LOAD FAILED ", path)
		get_tree().quit()
		return
	var root := doc.generate_scene(state)
	add_child(root)
	var target: Node3D = root
	if isolate != "":
		var n := root.find_child(isolate, true, false)
		if n != null: target = n as Node3D
	var meshes := root.find_children("*", "MeshInstance3D", true, false)
	if OS.get_environment("GL_UNSKIN") != "":   # debug: drop the skin to see the raw bind-pose mesh
		for mm in meshes:
			(mm as MeshInstance3D).skin = null
			(mm as MeshInstance3D).skeleton = NodePath("")
	if OS.get_environment("GL_OPAQUE") != "":   # debug: see whether alpha hides the mesh
		for mm in meshes:
			for si in (mm as MeshInstance3D).mesh.get_surface_count():
				var bm := (mm as MeshInstance3D).mesh.surface_get_material(si) as BaseMaterial3D
				if bm != null: bm.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	print("meshes ", meshes.size())
	var tops := []
	var cur: Node = root
	while cur.get_child_count() == 1: cur = cur.get_child(0)
	for c in cur.get_children():
		var b := _bounds(c)
		tops.append("%s %.2fx%.2fx%.2f" % [c.name, b.size.x, b.size.y, b.size.z])
	print("TOP ", tops)
	var box := _bounds(target)
	for c in get_children():
		pass
	if isolate != "":
		for m in meshes:
			var mm := m as MeshInstance3D
			var p: Node = mm
			var keep := false
			while p != null:
				if p == target: keep = true
				p = p.get_parent()
			mm.visible = keep
		box = _bounds(target)
	var centre := box.get_center()
	var radius := maxf(box.size.length() * 0.5, 0.01)
	var cam := Camera3D.new()
	cam.fov = 38.0
	add_child(cam)
	var dir := Vector3(sin(deg_to_rad(yaw)), 0.35, cos(deg_to_rad(yaw))).normalized()
	cam.position = centre + dir * radius * 2.4
	cam.look_at(centre, Vector3.UP)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 35, 0)
	add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.55, 0.7, 0.9)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.8, 0.8, 0.85)
	add_child(env)

func _bounds(n: Node) -> AABB:
	var first := true
	var out := AABB()
	for m in n.find_children("*", "MeshInstance3D", true, false) + ([n] if n is MeshInstance3D else []):
		var mi := m as MeshInstance3D
		if not mi.is_inside_tree() or not mi.visible:
			continue
		var tb := mi.global_transform * mi.get_aabb()
		out = tb if first else out.merge(tb)
		first = false
	return out

func _process(_d: float) -> void:
	_frames += 1
	if _frames == 6:
		get_viewport().get_texture().get_image().save_png(_out)
		print("saved ", _out)
		get_tree().quit()

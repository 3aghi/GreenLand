extends Node3D
## usage: -- model.glb out.png yaw [zoom_head]   renders a plain GLB (textures kept) front/side/back, prints skeleton info
var _f := 0
var _out := ""
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	_out = a[1]
	var doc := GLTFDocument.new(); var st := GLTFState.new()
	var err := doc.append_from_file(a[0], st)
	print("load err ", err)
	var root := doc.generate_scene(st); add_child(root)
	var sk := root.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	print("bones ", sk.get_bone_count())
	for n in ["J_Bip_C_Hips", "J_Bip_L_UpperArm", "J_Bip_L_Hand", "J_Bip_L_UpperLeg", "J_Bip_L_Foot", "J_Bip_C_Head"]:
		var i := sk.find_bone(n)
		if i >= 0: print(n, " ", sk.get_bone_global_rest(i).origin)
	var tris := 0
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		for s in m.mesh.get_surface_count():
			var arr := m.mesh.surface_get_arrays(s)
			tris += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
			var mt := m.mesh.surface_get_material(s)
			if _f == 0 and s < 2: print(m.name, " mat ", mt, " ", (mt as BaseMaterial3D).albedo_texture if mt is BaseMaterial3D else "")
	print("tris ", tris)
	var yaw := float(a[2])
	var cam := Camera3D.new(); cam.fov = 28; add_child(cam)
	var zoom := a.size() > 3
	var tgt := Vector3(0, 1.0, 0)
	var dist := 5.0
	if zoom: tgt = Vector3(0, 1.45, 0); dist = 1.4
	var d := Vector3(sin(deg_to_rad(yaw)), 0.05, cos(deg_to_rad(yaw))).normalized()
	cam.position = tgt + d * dist
	cam.look_at(tgt, Vector3.UP)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-35, 30, 0); add_child(sun)
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.55, 0.62, 0.7)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(0.85, 0.85, 0.9)
	add_child(env)
func _process(_d: float) -> void:
	_f += 1
	if _f == 6:
		get_viewport().get_texture().get_image().save_png(_out)
		get_tree().quit()

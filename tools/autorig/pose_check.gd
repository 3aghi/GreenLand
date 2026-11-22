extends Node3D
## godot --path . res://tools/autorig/pose_check.tscn -- rigged.glb out.png yaw   (renders the rigged model in a stress pose)
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var doc := GLTFDocument.new(); var st := GLTFState.new()
	doc.append_from_file(a[0], st)
	var root := doc.generate_scene(st)
	add_child(root)
	var sk: Skeleton3D = root.find_children("*", "Skeleton3D", true, false)[0]
	var pose := {"J_Bip_L_UpperArm": Vector3(0, 0, -70), "J_Bip_R_UpperArm": Vector3(0, 0, 40), "J_Bip_L_LowerArm": Vector3(0, 0, -30),
		"J_Bip_L_UpperLeg": Vector3(-45, 0, 0), "J_Bip_R_UpperLeg": Vector3(35, 0, 0), "J_Bip_R_LowerLeg": Vector3(-50, 0, 0), "J_Bip_C_Spine": Vector3(0, 25, 0), "J_Bip_C_Head": Vector3(0, -30, 0)}
	if OS.get_environment("GL_REST") == "":
		for k in pose: sk.set_bone_pose_rotation(sk.find_bone(k), Quaternion.from_euler(Vector3(deg_to_rad(pose[k].x), deg_to_rad(pose[k].y), deg_to_rad(pose[k].z))))
	var cam := Camera3D.new(); cam.fov = 38; add_child(cam)
	var yaw := deg_to_rad(float(a[2]) if a.size() > 2 else 0.0)
	cam.position = Vector3(sin(yaw) * 5.5, 0.4, cos(yaw) * 5.5); cam.look_at(Vector3(0, 0.3, 0), Vector3.UP)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-40, 35, 0); add_child(sun)
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color("#8FB0E0")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color.WHITE; env.environment.ambient_light_energy = 0.6
	add_child(env)
	await get_tree().process_frame; await get_tree().process_frame; await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(a[1])
	get_tree().quit()

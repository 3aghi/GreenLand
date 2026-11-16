extends Node3D
## usage: -- model.glb out.png yaw pose
var _f := 0
var _out := ""
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	_out = a[1]
	var yaw := float(a[2]); var pose := a[3]
	var doc := GLTFDocument.new(); var st := GLTFState.new()
	doc.append_from_file(a[0], st)
	var root := doc.generate_scene(st); add_child(root)
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		for s in m.mesh.get_surface_count():
			var mt := m.mesh.surface_get_material(s)
			if mt is BaseMaterial3D:
				(mt as BaseMaterial3D).vertex_color_use_as_albedo = true
				(mt as BaseMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	var sk := root.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var P := {}
	match pose:
		"walk": P = {"leg_l":0.6,"shin_l":-0.1,"leg_r":-0.45,"shin_r":-0.7,"arm_l":-0.5,"arm_r":0.5,"fore_l":-0.2,"fore_r":-0.7,"pelvis":0.0}
		"run": P = {"leg_l":1.0,"shin_l":-1.4,"leg_r":-0.7,"shin_r":-0.3,"arm_l":-0.9,"arm_r":0.9,"fore_l":-0.4,"fore_r":-1.5,"spine":0.2}
		"crouch": P = {"leg_l":1.2,"shin_l":-1.8,"leg_r":1.2,"shin_r":-1.8,"spine":0.5,"arm_l":0.8,"arm_r":0.8,"fore_l":-0.6,"fore_r":-0.6}
	for k in P:
		var i := sk.find_bone(k)
		if i >= 0:
			sk.set_bone_pose_rotation(i, Quaternion(Vector3.RIGHT, -float(P[k])))
	if pose == "run" or pose=="walk":
		var ar := sk.find_bone("arm_l"); sk.set_bone_pose_rotation(ar, Quaternion(Vector3.RIGHT, -float(P["arm_l"])))
	var cam := Camera3D.new(); cam.fov = 30; add_child(cam)
	var d := Vector3(sin(deg_to_rad(yaw)), 0.15, cos(deg_to_rad(yaw))).normalized()
	cam.position = Vector3(0, 0.9, 0) + d * (float(a[4]) if a.size() > 4 else 4.6)
	cam.look_at(Vector3(0, 0.9, 0), Vector3.UP)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-35, 30, 0); add_child(sun)
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.55,0.62,0.7)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(0.8,0.8,0.85)
	add_child(env)
func _process(_d: float) -> void:
	_f += 1
	if _f == 6:
		get_viewport().get_texture().get_image().save_png(_out)
		get_tree().quit()

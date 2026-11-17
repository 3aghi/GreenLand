extends Node3D
## xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 900x600 res://tools/shot/landmark_shot.tscn -- landmark_id out.png [dist]
var _f := 0
var _out := ""
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	_out = a[1]
	var wd := WorldDef.shared()
	var lm: Dictionary = wd.find(wd.landmarks(), a[0])
	var p := lm["pos"] as Array
	var seed := 12345
	var v := LandmarkView.new(); add_child(v); v.setup(seed, wd)
	v.refresh(Vector3(float(p[0]), 0, float(p[1])))
	var h := TerrainSampler.height_at(seed, float(p[0]), float(p[1]))
	var ground := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(400, 400); ground.mesh = pm
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.32, 0.5, 0.25); ground.material_override = gm
	ground.position = Vector3(float(p[0]), h, float(p[1])); add_child(ground)
	var cam := Camera3D.new(); cam.fov = 45; add_child(cam)
	var dist := float(a[2]) if a.size() > 2 else 55.0
	cam.position = Vector3(float(p[0]) + dist * 0.6, h + dist * 0.45, float(p[1]) + dist * 0.8)
	cam.look_at(Vector3(float(p[0]), h + 3.0, float(p[1])), Vector3.UP)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-45, 35, 0); add_child(sun)
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.6, 0.75, 0.9)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(0.8, 0.8, 0.85)
	add_child(env)
func _process(_d: float) -> void:
	_f += 1
	if _f == 6:
		get_viewport().get_texture().get_image().save_png(_out); get_tree().quit()

extends Node3D
## xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1200x500 res://tools/shot/vessel_shot.tscn -- out.png
var _f := 0
var _out := ""
func _ready() -> void:
	_out = OS.get_cmdline_user_args()[0]
	var ids := ["vessel_skiff", "vessel_sloop", "vessel_galleon", "vessel_steam_car", "vessel_airship"]
	var x := -14.0
	for id in ids:
		var v := AssetCatalog.make_visual("structure", id)
		v.position = Vector3(x, 0, 0); v.rotation.y = -0.6
		add_child(v)
		x += 7.0 if id != "vessel_galleon" else 10.0
	var ground := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(120, 60); ground.mesh = pm
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.2, 0.45, 0.6); ground.material_override = gm
	add_child(ground)
	var cam := Camera3D.new(); cam.fov = 40; add_child(cam)
	cam.position = Vector3(8, 7, 30); cam.look_at(Vector3(6, 2.5, 0), Vector3.UP)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-45, 35, 0); add_child(sun)
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.6, 0.75, 0.9)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(0.8, 0.8, 0.85)
	add_child(env)
func _process(_d: float) -> void:
	_f += 1
	if _f == 6:
		get_viewport().get_texture().get_image().save_png(_out)
		get_tree().quit()

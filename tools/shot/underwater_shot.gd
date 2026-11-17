extends Node3D
## Debug render of the underwater look. xvfb-run -a godot --path . --rendering-driver opengl3 res://tools/shot/underwater_shot.tscn -- out.png [depth] [cam_dy]
var _out := "user://uw.png"
var _frames := 0

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: _out = a[0]
	var depth := float(a[1]) if a.size() > 1 else 6.0
	var cam_dy := float(a[2]) if a.size() > 2 else 1.5
	var data := GameData.new()
	data.load_all()
	var sim := Simulation.new(data)
	var seed := sim.world.world_seed
	var c := TerrainSampler.coast_along(seed, 0, Vector2(1, 0))
	var sea: Vector2 = c["sea"]
	var diver := Vector3(sea.x + 90.0, -depth, sea.y)
	var mesh := MeshInstance3D.new()
	mesh.mesh = UnderwaterView.build_seabed_mesh(seed, diver.x, diver.z)
	add_child(mesh)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	var cam_depth := 0.0 - (diver.y + cam_dy)
	env.background_color = Color(0.03, 0.2, 0.32)
	env.fog_enabled = true
	env.fog_density = UnderwaterView.fog_density_for(cam_depth)
	env.fog_light_color = Color(0.05, 0.32, 0.45).lerp(Color(0.02, 0.11, 0.24), UnderwaterView.depth_fraction(cam_depth))
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.6, 0.8, 0.9)
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-60, 30, 0)
	add_child(sun)
	var view := PlayerView.new()
	view.setup("p1", "Diver", "female", "starter")
	add_child(view)
	view.position = diver
	view.set_diving(true)
	view.animation.set_state("swim", 2.0)
	var cam := Camera3D.new()
	add_child(cam)
	cam.position = diver + Vector3(-4.5, cam_dy, -1.5)
	cam.look_at(diver + Vector3(0, 0.4, 0))
	cam.make_current()
	var layer := CanvasLayer.new()
	add_child(layer)
	var tint := ColorRect.new()
	tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tint.color = UnderwaterView.tint_for_depth(cam_depth)
	layer.add_child(tint)
	var water := WaterView.new()
	add_child(water)
	water.bind(cam)
	get_window().size = Vector2i(960, 540)

func _process(_d: float) -> void:
	_frames += 1
	if _frames == 12:
		get_viewport().get_texture().get_image().save_png(_out)
		get_tree().quit()

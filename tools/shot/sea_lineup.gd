extends Node3D
## Contact sheet of the sea fauna and seabed nodes. Usage: godot --path . res://tools/shot/sea_lineup.tscn -- out.png
var _frames := 0
var _out := "user://sea_lineup.png"

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: _out = args[0]
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("#2A7FA8")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#9FD0E8")
	e.ambient_light_energy = 0.9
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	add_child(sun)
	var group := args[1] if args.size() > 1 else "creatures"
	var x := 0.0
	if group == "weapons":
		var d := GameData.new(); d.load_all()
		for id in ["torch", "treasure_compass", "tempest_cutlass", "reaper_scythe", "stormcaller_trident", "harpoon", "steel_sword", "legend_bow"]:
			var w := WeaponModels.make(id, d.get_def("items", id))
			if w == null: print("NO MODEL ", id); continue
			w.position = Vector3(x, 0.0, 0)
			w.rotation.z = deg_to_rad(8)
			add_child(w)
			x += 1.1
	if group == "minerals":
		for id in NodeModels.IDS:
			var n := AssetCatalog.make_visual("node", id)
			n.position = Vector3(x, 0, 0)
			n.rotation.y = deg_to_rad(30)
			add_child(n)
			x += 2.4
	for id in (["river_otter", "tide_turtle", "silver_dolphin", "ink_octopus", "tempest_serpent", "kraken"] if group == "creatures" else []):
		var m := AssetCatalog.make_visual("creature", id)
		m.position = Vector3(x, 0, 0)
		m.rotation.y = deg_to_rad(35)
		add_child(m)
		x += 6.5 if id in ["tempest_serpent", "kraken"] else 3.2
	for id in (["seaweed_patch", "kelp_forest", "coral_cluster", "pearl_oyster", "sunken_chest"] if group == "nodes" else []):
		var n := AssetCatalog.make_visual("node", id)
		n.position = Vector3(x, 0, 0)
		n.rotation.y = deg_to_rad(35)
		add_child(n)
		x += 2.6
	var cam := Camera3D.new()
	add_child(cam)
	var w := maxf(x, 6.0)
	cam.position = Vector3(w * 0.5 - 1.0, w * 0.12, w * 0.3)
	cam.look_at(Vector3(w * 0.5 - 1.0, 1.0, 0))
	cam.fov = 55

func _process(_d: float) -> void:
	_frames += 1
	if _frames == 8:
		get_viewport().get_texture().get_image().save_png(_out)
		get_tree().quit()

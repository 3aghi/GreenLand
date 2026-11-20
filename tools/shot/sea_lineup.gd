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
	if group == "armor":
		var d2 := GameData.new(); d2.load_all()
		var sets := [
			{"head": "leather_cap", "chest": "leather_tunic", "legs": "leather_pants", "feet": "leather_boots", "back": "survival_pack"},
			{"head": "iron_helmet", "chest": "iron_plate", "legs": "iron_greaves", "feet": "iron_sabatons", "offhand": "reinforced_shield", "neck": "golden_amulet"},
			{"head": "mythril_helm", "chest": "mythril_plate", "legs": "mythril_greaves", "feet": "mythril_sabatons", "hands": "mythril_gauntlets", "offhand": "mythril_shield"},
			{"head": "dragon_helm", "chest": "dragon_plate", "legs": "dragon_greaves", "hands": "dragon_gauntlets", "back": "shadow_cloak"},
			{"head": "crown_of_isles", "chest": "captains_coat", "feet": "sea_legs_boots", "back": "traveler_cloak"},
		]
		for i in sets.size():
			var av := PlaceholderFactory.make_player("a%d" % i, "female" if i % 2 == 0 else "male", "starter")
			add_child(av)
			av.position = Vector3(x, 0, 0)
			av.rotation.y = deg_to_rad(float(args[2]) if args.size() > 2 else (155 if i != 3 else 20))
			WornArmor.apply(PlaceholderFactory.parts_of(av), sets[i], d2)
			x += 1.6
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
	cam.position = Vector3(w * 0.5 - 1.0, w * 0.12 if group != "armor" else 1.4, w * 0.3 if group != "armor" else 4.2)
	cam.look_at(Vector3(w * 0.5 - 1.0, 0.9 if group == "armor" else 1.0, 0))
	cam.fov = 55

func _process(_d: float) -> void:
	_frames += 1
	if _frames == 8:
		get_viewport().get_texture().get_image().save_png(_out)
		get_tree().quit()

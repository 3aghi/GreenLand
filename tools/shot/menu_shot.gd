extends Node
## Debug harness: shows the lobby (or loading screen), waits, saves a screenshot, quits.
## Usage: xvfb-run -a godot --path . res://tools/shot/menu_shot.tscn -- out.png [menu|loading] [hero_index] [seconds] [quality]
var _t := 0.0
var _out := "user://menu.png"
var _secs := 3.0
var _node: Control

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: _out = args[0]
	var mode := args[1] if args.size() > 1 else "menu"
	var hero := int(args[2]) if args.size() > 2 else 0
	if args.size() > 3: _secs = float(args[3])
	if args.size() > 4: SettingsStore.set_value("graphics", "quality", args[4])
	SettingsStore.set_value("character", "hero", LobbyHeroes.entry(hero)["id"])
	get_window().theme = UIThemeBuilder.build()
	if mode == "loading":
		var l := LoadingUI.new()
		add_child(l)
		l.set_progress(62.0, "loading.preparing")
		_node = l
	else:
		var m := MainMenuUI.new()
		add_child(m)
		_node = m

func _process(delta: float) -> void:
	_t += delta
	if _t >= _secs:
		var img := get_viewport().get_texture().get_image()
		img.save_png(_out)
		print("saved ", _out, " ", img.get_size())
		get_tree().quit()

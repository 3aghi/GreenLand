extends Node
## Debug harness: starts a new offline game, waits, saves a screenshot, quits.
## Usage: xvfb-run -a godot --path . res://tools/shot/shot.tscn -- out.png [gender] [outfit] [seconds] [walk] [cam]
var _t := 0.0
var _out := "user://shot.png"
var _secs := 4.0
var _walk := false
var _cam := ""
var _flow: AppFlow

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: _out = args[0]
	var gender := args[1] if args.size() > 1 else "female"
	var outfit := args[2] if args.size() > 2 else "starter"
	if args.size() > 3: _secs = float(args[3])
	_walk = args.size() > 4 and args[4] == "walk"
	_cam = args[5] if args.size() > 5 else ""
	_panel = args[6] if args.size() > 6 else ""
	SettingsStore.set_value("character", "gender", gender)
	SettingsStore.set_value("character", "outfit", outfit)
	_flow = AppFlow.new()
	add_child(_flow)
	await get_tree().process_frame
	_flow._start_new_game("Tester")

var _panel := ""
var _opened := false

func _process(delta: float) -> void:
	_t += delta
	if _panel != "" and not _opened and _t > 2.0:
		_opened = true
		EventBus.ui_panel_requested.emit(_panel)
		var zarg := OS.get_cmdline_user_args()
		if zarg.size() > 7 and _flow.world_map_panel != null: _flow.world_map_panel._set_zoom(float(zarg[7]))
	if _walk and _flow.joystick != null and _t > 1.5:
		_flow.joystick.value = Vector2(0.0, -1.0)
	if _cam == "close" and _flow.camera_rig != null:
		_flow.camera_rig.distance = 3.4
		_flow.camera_rig.pitch = 0.25
		_flow.camera_rig.yaw = 0.4
	if _t >= _secs:
		var img := get_viewport().get_texture().get_image()
		img.save_png(_out)
		print("saved ", _out, " ", img.get_size())
		var me: Dictionary = Game.client.mirror.players.get(Game.client.player_id, {})
		print("HOTBAR ", me.get("hotbar"), " EQUIP ", me.get("equip"), " INV ", me.get("inv"))
		get_tree().quit()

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
	if OS.get_environment("GL_HERO") != "": SettingsStore.set_value("character", "hero", OS.get_environment("GL_HERO"))
	_flow = AppFlow.new()
	add_child(_flow)
	await get_tree().process_frame
	_flow._start_new_game("Tester")

var _panel := ""
var _opened := false
var _equipped := false

var _teleported := false
var _spawned := false
var _travelled := false

func _process(delta: float) -> void:
	_t += delta
	# Optional far-from-origin probe: GL_START="x,z" teleports the local player after the world is up.
	if not _teleported and _t > 1.5 and OS.get_environment("GL_START") != "" and Game.host != null:
		_teleported = true
		var xz := OS.get_environment("GL_START").split(",")
		var wx := float(xz[0]); var wz := float(xz[1])
		var spid := Game.client.player_id
		var pl: Dictionary = Game.host.sim.world.players[spid]
		pl["pos"] = Vector3(wx, TerrainSampler.height_at(Game.host.sim.world.world_seed, wx, wz), wz)
		Game.host.sim.emit_event({"type": Ids.EVT_PLAYER_TELEPORT, "player": spid, "pos": pl["pos"], "yaw": 0.0, "to": spid})
	# GL_SPAWN=creature_id: drop that creature 7 m in front of (-z) the local player for a close-up (GL_SPAWN_FAR=1 keeps it from attacking).
	if not _spawned and _t > 2.6 and OS.get_environment("GL_SPAWN") != "" and Game.host != null:
		_spawned = true
		var sim = Game.host.sim
		var me: Dictionary = sim.world.players[Game.client.player_id]
		var cdef: Dictionary = sim.data.get_def("creatures", OS.get_environment("GL_SPAWN"))
		var cp: Vector3 = (me["pos"] as Vector3) + Vector3(0, 0, -7.0)
		cp.y = TerrainSampler.height_at(sim.world.world_seed, cp.x, cp.z)
		var cid: String = sim.world.new_id("c")
		var hp := int(cdef.get("hp", 10)) * 50
		var cr := {"id": cid, "type": OS.get_environment("GL_SPAWN"), "pos": cp, "hp": hp, "max_hp": hp, "alive": true, "owner": "", "tamed": false, "map_id": 1, "boss": false, "home": cp, "leash": 2.0}
		sim.world.creatures[cid] = cr
		sim.emit_event({"type": Ids.EVT_CREATURE_SPAWNED, "creature": cr.duplicate(true)})
		me["hp"] = 100000.0
	# GL_MAP=n: travel to map n through the real travel command (level/coins/beacon faked so the gates pass).
	if not _travelled and _t > 1.2 and OS.get_environment("GL_MAP") != "" and Game.host != null:
		_travelled = true
		var tpid := Game.client.player_id
		var tpl: Dictionary = Game.host.sim.world.players[tpid]
		tpl["level"] = 60
		InventoryOps.add(tpl["inv"], "coin", 500)
		Game.host.sim.world.structures["__shot_beacon"] = {"id": "__shot_beacon", "building_id": "beacon", "pos": tpl["pos"], "map_id": int(tpl.get("map_id", 1))}
		print("TRAVEL ", Game.host.sim.submit(tpid, {"type": Ids.CMD_MAP_TRAVEL, "map_id": int(OS.get_environment("GL_MAP"))}))
	if _panel != "" and not _opened and _t > 2.0:
		_opened = true
		EventBus.ui_panel_requested.emit(_panel)
		var zarg := OS.get_cmdline_user_args()
		if zarg.size() > 7 and _flow.world_map_panel != null: _flow.world_map_panel._set_zoom(float(zarg[7]))
	if _walk and _flow.joystick != null and _t > 1.5:
		_flow.joystick.value = Vector2(0.0, -1.0)
	if OS.get_environment("GL_EQUIP") != "" and _t > 2.0 and not _equipped:   # GL_EQUIP=iron_helmet,steel_plate,... : give + equip (armour-on-Lyra check)
		_equipped = true
		var pl: Dictionary = Game.host.sim.world.players.values()[0]
		for iid in OS.get_environment("GL_EQUIP").split(","):
			pl["inv"][iid] = 1
			var slot := str(Game.host.sim.data.get_def("items", iid).get("slot", ""))
			Game.client.send_command({"type": Ids.CMD_EQUIP, "item_id": iid, "slot": slot})
	if _cam == "close" and _flow.camera_rig != null:
		_flow.camera_rig.distance = 3.4
		_flow.camera_rig.pitch = 0.25
		_flow.camera_rig.yaw = 0.4
	if _cam == "front" and _flow.camera_rig != null:   # look at the hero's face
		_flow.camera_rig.distance = 3.0
		_flow.camera_rig.pitch = 0.15
		_flow.camera_rig.yaw = PI + 0.35
	if _t >= _secs:
		var img := get_viewport().get_texture().get_image()
		img.save_png(_out)
		print("saved ", _out, " ", img.get_size())
		var me: Dictionary = Game.client.mirror.players.get(Game.client.player_id, {})
		print("HOTBAR ", me.get("hotbar"), " EQUIP ", me.get("equip"), " INV ", me.get("inv"))
		get_tree().quit()

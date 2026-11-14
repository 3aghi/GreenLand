# STATUS: DONE
# PHASE: 5
# DEPENDS:
# SPEC: Loads server settings from user://server.cfg, environment and command-line overrides.
class_name ServerConfig
extends RefCounted

var port := 7777
var world_name := "world1"
var max_players := 16
var autosave_interval := 120.0
var admin_token := ""
var world_seed := 0

func load_config() -> void:
	var config := ConfigFile.new()
	if config.load("user://server.cfg") == OK:
		port = int(config.get_value("server", "port", port))
		world_name = str(config.get_value("server", "world_name", world_name))
		max_players = int(config.get_value("server", "max_players", max_players))
		autosave_interval = float(config.get_value("server", "autosave_interval", autosave_interval))
		admin_token = str(config.get_value("server", "admin_token", admin_token))
		world_seed = int(config.get_value("server", "world_seed", world_seed))
	_apply_environment()
	_apply_arguments(OS.get_cmdline_user_args())
	port = clampi(port, 1024, 65535)
	max_players = clampi(max_players, 1, 64)
	autosave_interval = clampf(autosave_interval, 15.0, 3600.0)

func save_config() -> bool:
	var config := ConfigFile.new()
	config.set_value("server", "port", port)
	config.set_value("server", "world_name", world_name)
	config.set_value("server", "max_players", max_players)
	config.set_value("server", "autosave_interval", autosave_interval)
	config.set_value("server", "admin_token", admin_token)
	config.set_value("server", "world_seed", world_seed)
	return config.save("user://server.cfg") == OK

func _apply_environment() -> void:
	if OS.has_environment("GREENLAND_PORT"): port = int(OS.get_environment("GREENLAND_PORT"))
	if OS.has_environment("GREENLAND_WORLD"): world_name = OS.get_environment("GREENLAND_WORLD")
	if OS.has_environment("GREENLAND_ADMIN_TOKEN"): admin_token = OS.get_environment("GREENLAND_ADMIN_TOKEN")

func _apply_arguments(args: PackedStringArray) -> void:
	var index := 0
	while index < args.size():
		var arg := str(args[index])
		if arg == "--server":
			index += 1
			continue
		if index + 1 >= args.size(): break
		var value := str(args[index + 1])
		match arg:
			"--port": port = int(value)
			"--world": world_name = value
			"--max-players": max_players = int(value)
			"--admin-token": admin_token = value
		index += 2

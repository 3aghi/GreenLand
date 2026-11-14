# STATUS: DONE
# PHASE: 5
# DEPENDS: net/game_host.gd, net/enet_transport.gd, server/server_config.gd, server/world_persistence.gd
# SPEC: Headless dedicated server with shared Simulation/GameHost, token validation and periodic atomic saves.
class_name DedicatedServer
extends Node

var config := ServerConfig.new()
var data: GameData
var sim: Simulation
var transport: ENetTransport
var host: GameHost
var accounts := AccountStore.new()
var anti_cheat := AntiCheat.new()
var admin := AdminConsole.new()
var _save_timer := 0.0
var running := false

func _ready() -> void:
	start_server()

func start_server() -> bool:
	config.load_config()
	data = GameData.new()
	if not data.load_all():
		push_error("Green Land data validation failed")
		return false
	if not accounts.load_store():
		push_error("Account store could not be loaded")
		return false
	if _run_account_cli(OS.get_cmdline_user_args()): return false
	var snapshot := WorldPersistence.load_world(config.world_name)
	var world: WorldState = WorldState.from_dict(snapshot) if not snapshot.is_empty() else WorldState.new()
	if snapshot.is_empty():
		if config.world_seed != 0: world.world_seed = config.world_seed
		else: world.world_seed = randi()
	sim = Simulation.new(data, world)
	if snapshot.is_empty(): WorldGenerator.generate_initial(sim)
	transport = ENetTransport.new()
	var err := transport.start_host(config.port, config.max_players)
	if err != OK:
		push_error("ENet server failed: %s" % error_string(err))
		return false
	host = GameHost.new(sim, transport)
	host.account_store = accounts
	host.anti_cheat = anti_cheat
	admin.configure(config.admin_token, host, accounts, config.world_name)
	running = true
	print("Green Land dedicated server '%s' listening on UDP %d" % [config.world_name, config.port])
	return true

func _process(delta: float) -> void:
	if not running or host == null: return
	host.update(delta)
	_save_timer += delta
	if _save_timer >= config.autosave_interval:
		_save_timer = 0.0
		_save_world()

func _run_account_cli(args: PackedStringArray) -> bool:
	for index in args.size():
		var operation := str(args[index])
		if operation not in ["--create-account", "--issue-token"]: continue
		if index + 2 >= args.size():
			push_error("Account command requires username and password")
			return true
		var username := str(args[index + 1])
		var password := str(args[index + 2])
		var result := accounts.register(username, password) if operation == "--create-account" else accounts.login(username, password)
		print(JSON.stringify(result))
		return true
	return false

func _save_world() -> void:
	if sim != null and not WorldPersistence.save_world(config.world_name, sim.snapshot()):
		push_error("Green Land world autosave failed")

func shutdown() -> void:
	if not running: return
	_save_world()
	running = false
	if transport != null: transport.close()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST: shutdown()

func _exit_tree() -> void:
	shutdown()

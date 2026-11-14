# STATUS: DONE
# PHASE: 4
# DEPENDS: net/enet_transport.gd, net/lan_discovery.gd, core/game.gd
# SPEC: Creates LAN host/client sessions and owns discovery lifecycle without changing GameHost/Client.
class_name SessionManager
extends Node

var discovery: LanDiscovery
var last_error := OK
var lan_port := 47778

func _ready() -> void:
	discovery = LanDiscovery.new()
	discovery.name = "LanDiscovery"
	add_child(discovery)

func start_lan_host(player_name: String, port: int) -> bool:
	return start_lan_host_ex(player_name, port, "Green Land", false)

## Host a local Wi-Fi / hotspot world. Optionally load previous lan_world save.
func start_lan_host_ex(player_name: String, port: int, server_name: String, load_save: bool) -> bool:
	Game.stop()
	lan_port = clampi(port, 1024, 65535)
	var host_transport := ENetTransport.new()
	last_error = host_transport.start_host(lan_port)
	if last_error != OK:
		host_transport.close()
		return false
	var world: WorldState = null
	if load_save and SaveSystem.has_slot("lan_world"):
		var snap: Dictionary = SaveSystem.load_world("lan_world")
		if not snap.is_empty():
			world = WorldState.from_dict(snap)
	var sim := Simulation.new(Game.data, world)
	if world == null:
		sim.world.world_seed = randi()
		sim.rng.seed = sim.world.world_seed
		WorldGenerator.generate_initial(sim)
	Game.host = GameHost.new(sim, host_transport)
	Game.current_slot = "lan_world"
	var client_transport := ENetTransport.new()
	Game.client = GameClient.new(client_transport)
	last_error = Game.client.join(player_name, "127.0.0.1", lan_port, "", str(SettingsStore.get_value("character", "gender", "male")), str(SettingsStore.get_value("character", "outfit", "starter")))
	if last_error != OK:
		Game.stop()
		return false
	Game.mode = Game.Mode.LAN_HOST
	var announce_name := server_name.strip_edges()
	if announce_name.is_empty():
		announce_name = "Green Land"
	discovery.start_host(announce_name, lan_port, 1)
	return true

func join_lan(player_name: String, address: String, port: int) -> bool:
	Game.stop()
	if address.strip_edges().is_empty():
		last_error = ERR_INVALID_PARAMETER
		return false
	var transport := ENetTransport.new()
	Game.client = GameClient.new(transport)
	last_error = Game.client.join(player_name, address.strip_edges(), clampi(port, 1024, 65535), "", str(SettingsStore.get_value("character", "gender", "male")), str(SettingsStore.get_value("character", "outfit", "starter")))
	if last_error != OK:
		Game.stop()
		return false
	Game.mode = Game.Mode.LAN_CLIENT
	discovery.start_listening()
	return true

func start_discovery() -> int:
	return discovery.start_listening()

func discovered_hosts() -> Array:
	return discovery.get_hosts() if discovery != null else []

func _process(_delta: float) -> void:
	if Game.mode == Game.Mode.LAN_HOST and Game.host != null and discovery != null:
		discovery.update_player_count(Game.host.sim.world.players.size())

func stop_discovery() -> void:
	if discovery != null: discovery.stop()

func _exit_tree() -> void:
	stop_discovery()

func join_online(player_name: String, address: String, port: int, token: String) -> bool:
	Game.stop()
	if token.is_empty() or address.strip_edges().is_empty():
		last_error = ERR_INVALID_PARAMETER
		return false
	var transport := ENetTransport.new()
	Game.client = GameClient.new(transport)
	last_error = Game.client.join(player_name, address.strip_edges(), clampi(port, 1024, 65535), token, str(SettingsStore.get_value("character", "gender", "male")), str(SettingsStore.get_value("character", "outfit", "starter")))
	if last_error != OK:
		Game.stop()
		return false
	Game.mode = Game.Mode.ONLINE_CLIENT
	return true

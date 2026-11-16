# STATUS: DONE
# PHASE: 0
# DEPENDS: src/core/game_data.gd, src/sim/simulation.gd, src/net/game_host.gd, src/net/game_client.gd
# SPEC: Autoload 'Game'. Owns the running session: GameData, the host (simulation) and the client.
#   Single player = a host and a client joined through an in-process LoopbackTransport.
#   LAN and online sessions are created by SessionManager.
extends Node

enum Mode { NONE, SINGLE_PLAYER, LAN_HOST, LAN_CLIENT, ONLINE_CLIENT, DEDICATED_SERVER }

var data: GameData = null
var mode: int = Mode.NONE
var host: GameHost = null
var client: GameClient = null
var current_slot: String = "autosave"
var current_realm_id: String = "realm_01"
var session_manager: SessionManager

func _ready() -> void:
	# Finish interrupted offline realm transfers before opening a realm snapshot.
	RealmPersistence.recover_pending_transactions()
	data = GameData.new()
	session_manager = SessionManager.new()
	session_manager.name = "SessionManager"
	add_child(session_manager)
	if not data.load_all():
		for e in data.errors:
			push_error(str(e))

func _process(delta: float) -> void:
	if host != null:
		host.update(delta)
	if client != null:
		client.update_net_stats(delta)
		client.transport.poll()

## Start an offline game. If saved_snapshot is not empty the world is restored from it.
func start_single_player(player_name: String, saved_snapshot: Dictionary = {}, gender: String = "male", outfit_id: String = "starter") -> void:
	stop()
	var resolved_snapshot := saved_snapshot
	if resolved_snapshot.is_empty():
		resolved_snapshot = RealmPersistence.load_realm(current_realm_id)
	var world: WorldState = null
	if not resolved_snapshot.is_empty():
		world = WorldState.from_dict(resolved_snapshot)
	var sim := Simulation.new(data, world)
	var pair := LoopbackTransport.create_pair()
	host = GameHost.new(sim, pair[0])
	client = GameClient.new(pair[1])
	pair[0].start_host(0)
	mode = Mode.SINGLE_PLAYER
	client.join(player_name, "", 0, "", gender, outfit_id)

## PHASE 4: host a game that other phones on the same Wi-Fi / hotspot can join.
func start_lan_host(player_name: String, port: int = 47778) -> bool:
	return session_manager.start_lan_host(player_name, port)

## PHASE 4: join a LAN host by address.
func join_lan(player_name: String, address: String, port: int = 47778) -> bool:
	return session_manager.join_lan(player_name, address, port)

## PHASE 5: join an online dedicated server.
func join_online(player_name: String, address: String, port: int, token: String) -> bool:
	return session_manager.join_online(player_name, address, port, token)

func local_player_id() -> String:
	if client == null:
		return ""
	return client.player_id

func save_current() -> bool:
	if host == null:
		return false
	var snapshot := host.sim.snapshot()
	var legacy_saved := SaveSystem.save_world(current_slot, snapshot)
	var realm_saved := RealmPersistence.save_realm(current_realm_id, snapshot)
	var profile_saved := true
	var pid := local_player_id()
	if not pid.is_empty() and snapshot.get("players", {}).has(pid):
		profile_saved = RealmPersistence.sync_portable_character(pid, snapshot["players"][pid], current_realm_id)
	return legacy_saved and realm_saved and profile_saved

## Lobby realm selection changes this save namespace; in-world region navigation does not.
func available_realms() -> Array:
	if data == null:
		return []
	var ids := data.table("realms").keys()
	ids.sort()
	var realms: Array = []
	for realm_id in ids:
		var definition: Dictionary = data.get_def("realms", str(realm_id))
		if bool(definition.get("enabled", true)):
			var entry := definition.duplicate(true)
			entry["id"] = str(realm_id)
			realms.append(entry)
	return realms

func select_realm(realm_id: String) -> bool:
	if host != null or data == null or not data.has_def("realms", realm_id):
		return false
	if not bool(data.get_def("realms", realm_id).get("enabled", true)):
		return false
	current_realm_id = realm_id
	return true

func stop() -> void:
	if session_manager != null: session_manager.stop_discovery()
	if client != null:
		client.transport.close()
	if host != null:
		host.transport.close()
	client = null
	host = null
	mode = Mode.NONE

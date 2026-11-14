# STATUS: DONE
# PHASE: 4
# DEPENDS: net/protocol.gd
# SPEC: UDP broadcast discovery announcements and host list; manual IP remains the fallback.
class_name LanDiscovery
extends Node

signal hosts_changed(hosts: Array)
const DISCOVERY_PORT := 47777
const ANNOUNCE_INTERVAL := 1.5
const GAME_ID := "green_land"

var udp: PacketPeerUDP
var hosting := false
var listening := false
var game_name := "Green Land"
var game_port := 0
var player_count := 1
var max_players := 64
var _timer := 0.0
var _hosts: Dictionary = {}

func start_host(name: String, port: int, current_players: int = 1) -> int:
	stop()
	udp = PacketPeerUDP.new()
	var err := udp.bind(0, "0.0.0.0")
	if err != OK:
		udp = null
		return err
	udp.set_broadcast_enabled(true)
	hosting = true
	listening = true
	game_name = name
	game_port = port
	player_count = current_players
	return OK

func start_listening() -> int:
	stop()
	udp = PacketPeerUDP.new()
	var err := udp.bind(DISCOVERY_PORT, "0.0.0.0")
	if err != OK:
		udp = null
		return err
	udp.set_broadcast_enabled(true)
	listening = true
	return OK

func update_player_count(value: int) -> void:
	player_count = clampi(value, 1, max_players)

func _process(delta: float) -> void:
	if udp == null: return
	_timer += delta
	if hosting and _timer >= ANNOUNCE_INTERVAL:
		_timer = 0.0
		_announce()
	while udp.get_available_packet_count() > 0:
		var packet := udp.get_packet()
		var msg: Variant = bytes_to_var(packet)
		if msg is Dictionary: _receive_announcement(msg, udp.get_packet_ip())

func _announce() -> void:
	var message := {"game": GAME_ID, "version": Protocol.VERSION, "name": game_name, "port": game_port, "players": player_count, "max_players": max_players}
	udp.set_dest_address("255.255.255.255", DISCOVERY_PORT)
	udp.put_packet(var_to_bytes(message))

func _receive_announcement(msg: Dictionary, ip: String) -> void:
	if str(msg.get("game", "")) != GAME_ID or int(msg.get("version", 0)) != Protocol.VERSION: return
	if ip.is_empty() or int(msg.get("port", 0)) <= 0: return
	_hosts[ip] = {"ip": ip, "name": str(msg.get("name", "Green Land")), "port": int(msg.port), "players": int(msg.get("players", 0)), "max_players": int(msg.get("max_players", MAX_PLAYERS_FALLBACK)), "seen": Time.get_ticks_msec()}
	_prune_hosts()
	hosts_changed.emit(get_hosts())

func get_hosts() -> Array:
	_prune_hosts()
	return _hosts.values()

func _prune_hosts() -> void:
	var now := Time.get_ticks_msec()
	for ip in _hosts.keys():
		if now - int(_hosts[ip].get("seen", 0)) > 5000: _hosts.erase(ip)

func stop() -> void:
	if udp != null: udp.close()
	udp = null
	hosting = false
	listening = false
	_hosts.clear()
	_timer = 0.0

func _exit_tree() -> void:
	stop()

const MAX_PLAYERS_FALLBACK := 16

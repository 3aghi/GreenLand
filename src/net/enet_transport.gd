# STATUS: DONE
# PHASE: 4
# DEPENDS: net/transport.gd, net/protocol.gd
# SPEC: UDP ENet transport with reliable Dictionary packets and peer lifecycle signals.
# API: start_host(port), connect_to(address, port), send, broadcast, poll, close
class_name ENetTransport
extends Transport

const MAX_CLIENTS := 64
var _peer: ENetMultiplayerPeer
var _host := false
var _known_peers: Dictionary = {}
var _client_connected := false
var _connect_started_ms := 0
var _closed := false

func start_host(port: int, max_clients: int = MAX_CLIENTS) -> int:
	close()
	_peer = ENetMultiplayerPeer.new()
	var err := _peer.create_server(port, clampi(max_clients, 1, MAX_CLIENTS), 2)
	if err != OK:
		_peer = null
		return err
	_host = true
	_closed = false
	return OK

func connect_to(address: String, port: int) -> int:
	close()
	_peer = ENetMultiplayerPeer.new()
	var err := _peer.create_client(address, port, 2)
	if err != OK:
		_peer = null
		return err
	_host = false
	_closed = false
	_connect_started_ms = Time.get_ticks_msec()
	return OK

func send(peer_id: int, msg: Dictionary) -> void:
	if _peer == null or _closed: return
	_peer.set_transfer_mode(MultiplayerPeer.TRANSFER_MODE_RELIABLE)
	_peer.set_transfer_channel(0)
	_peer.set_target_peer(peer_id)
	_peer.put_packet(var_to_bytes(msg))

func broadcast(msg: Dictionary) -> void:
	if _peer == null or not _host or _closed: return
	_peer.set_transfer_mode(MultiplayerPeer.TRANSFER_MODE_RELIABLE)
	_peer.set_transfer_channel(0)
	_peer.set_target_peer(0)
	_peer.put_packet(var_to_bytes(msg))

func poll() -> void:
	if _peer == null or _closed: return
	_peer.poll()
	_update_peer_signals()
	while _peer.get_available_packet_count() > 0:
		var peer_id := _peer.get_packet_peer()
		var packet := _peer.get_packet()
		var value: Variant = bytes_to_var(packet)
		if value is Dictionary:
			message_received.emit(peer_id, value)

func _update_peer_signals() -> void:
	if _host:
		var current: Array = Array(_peer.get_peers())
		for peer_id in current:
			if not _known_peers.has(peer_id):
				_known_peers[peer_id] = true
				peer_connected.emit(int(peer_id))
		for peer_id in _known_peers.keys():
			if not current.has(peer_id):
				_known_peers.erase(peer_id)
				peer_disconnected.emit(int(peer_id))
	else:
		var status := _peer.get_connection_status()
		if status == MultiplayerPeer.CONNECTION_CONNECTED and not _client_connected:
			_client_connected = true
			_connect_started_ms = 0
			peer_connected.emit(Protocol.SERVER_PEER_ID)
		elif status == MultiplayerPeer.CONNECTION_DISCONNECTED:
			if _client_connected or (_connect_started_ms > 0 and Time.get_ticks_msec() - _connect_started_ms > 10000):
				_client_connected = false
				_connect_started_ms = 0
				peer_disconnected.emit(Protocol.SERVER_PEER_ID)

func close() -> void:
	if _peer != null:
		_peer.close()
	_peer = null
	_known_peers.clear()
	_client_connected = false
	_connect_started_ms = 0
	_closed = true

func is_host() -> bool:
	return _host

func peers() -> Array:
	if _peer == null or not _host: return [Protocol.SERVER_PEER_ID] if _client_connected else []
	return Array(_peer.get_peers())

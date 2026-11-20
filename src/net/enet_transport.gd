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
var _joined_ids: Array = []
var _left_ids: Array = []

func start_host(port: int, max_clients: int = MAX_CLIENTS) -> int:
	close()
	_peer = ENetMultiplayerPeer.new()
	var err := _peer.create_server(port, clampi(max_clients, 1, MAX_CLIENTS), 2)
	if err != OK:
		_peer = null
		return err
	# ENetMultiplayerPeer has no get_peers(); peers are reported through its own signals.
	_peer.peer_connected.connect(func(id: int) -> void: _joined_ids.append(id))
	_peer.peer_disconnected.connect(func(id: int) -> void: _left_ids.append(id))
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
		while not _joined_ids.is_empty():
			var joined := int(_joined_ids.pop_front())
			_known_peers[joined] = true
			peer_connected.emit(joined)
		while not _left_ids.is_empty():
			var left := int(_left_ids.pop_front())
			_known_peers.erase(left)
			peer_disconnected.emit(left)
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
	_joined_ids.clear()
	_left_ids.clear()
	_client_connected = false
	_connect_started_ms = 0
	_closed = true

func is_host() -> bool:
	return _host

func peers() -> Array:
	if _peer == null or not _host: return [Protocol.SERVER_PEER_ID] if _client_connected else []
	return _known_peers.keys()

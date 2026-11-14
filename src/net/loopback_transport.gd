# STATUS: DONE
# PHASE: 0
# DEPENDS: src/net/transport.gd
# SPEC: In-process transport pair used for single player: a "server side" and a "client side" that
#   hand messages to each other through queues. Messages are deep-copied so host and client never
#   share mutable data (same as a real network). Delivery happens in poll(), never inside send().
class_name LoopbackTransport
extends Transport

var _other: LoopbackTransport = null
var _inbox: Array = []
var _is_host: bool = false
var _connected: bool = false
var _connect_pending: bool = false
var _peer_id: int = 0

static func create_pair() -> Array:
	var server := LoopbackTransport.new()
	var client := LoopbackTransport.new()
	server._is_host = true
	server._other = client
	client._other = server
	server._peer_id = 2
	client._peer_id = Protocol.SERVER_PEER_ID
	return [server, client]

func start_host(_port: int, _max_clients: int = 64) -> int:
	_is_host = true
	return OK

func connect_to(_address: String, _port: int) -> int:
	if _other == null:
		return ERR_UNCONFIGURED
	_connect_pending = true
	return OK

func send(_target_peer: int, msg: Dictionary) -> void:
	if _other != null and _connected:
		_other._inbox.append(msg.duplicate(true))

func broadcast(msg: Dictionary) -> void:
	send(_peer_id, msg)

func poll() -> void:
	if _connect_pending and _other != null:
		_connect_pending = false
		_connected = true
		_other._connected = true
		peer_connected.emit(_peer_id)
		_other.peer_connected.emit(_other._peer_id)
	var batch := _inbox
	_inbox = []
	for m in batch:
		message_received.emit(_peer_id, m)

func close() -> void:
	_connected = false
	if _other != null:
		_other._connected = false
		_other._other = null
	_other = null

func is_host() -> bool:
	return _is_host

func peers() -> Array:
	return [_peer_id] if _connected else []

# STATUS: DONE
# PHASE: 0
# DEPENDS: src/net/protocol.gd
# SPEC: Abstract message pipe between one host and its clients. Implementations: LoopbackTransport
#   (offline, phase 0), ENetTransport (LAN and online UDP, phases 4-5). Game code never touches
#   sockets directly. Messages are Dictionaries (see Protocol). Call poll() every frame; incoming
#   messages are delivered through message_received. The host's peer id is Protocol.SERVER_PEER_ID.
class_name Transport
extends RefCounted

signal message_received(peer_id: int, msg: Dictionary)
signal peer_connected(peer_id: int)
signal peer_disconnected(peer_id: int)

## Host side: begin accepting clients. Returns an Error code.
func start_host(_port: int, _max_clients: int = 64) -> int:
	return ERR_UNAVAILABLE

## Client side: connect to a host. Returns an Error code; success is signalled by peer_connected.
func connect_to(_address: String, _port: int) -> int:
	return ERR_UNAVAILABLE

func send(_peer_id: int, _msg: Dictionary) -> void:
	pass

## Host side: send to every connected client.
func broadcast(_msg: Dictionary) -> void:
	pass

func poll() -> void:
	pass

func close() -> void:
	pass

func is_host() -> bool:
	return false

func peers() -> Array:
	return []

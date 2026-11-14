# STATUS: DONE
# PHASE: 0
# DEPENDS: src/sim/simulation.gd, src/net/transport.gd, src/net/protocol.gd
# SPEC: Runs a Simulation and serves it to clients over any Transport. Used identically by
#   single player (loopback), a LAN host phone and the dedicated online server. Responsibilities:
#   handshake (hello -> welcome with full snapshot), routing client commands into
#   Simulation.submit, and fanning events out (public events to everyone, events carrying a "to"
#   player id only to that player). Phase 4 adds interest management (only send nearby events).
class_name GameHost
extends RefCounted

var sim: Simulation
var transport: Transport
var interest_manager := InterestManager.new()
var account_store: AccountStore
var anti_cheat: AntiCheat

var _peer_player: Dictionary = {}   # int peer id -> String player id
var _player_peer: Dictionary = {}   # String player id -> int peer id

func _init(p_sim: Simulation, p_transport: Transport) -> void:
	sim = p_sim
	transport = p_transport
	transport.message_received.connect(_on_message)
	transport.peer_disconnected.connect(_on_peer_disconnected)

## Call every frame with the frame delta.
func update(dt: float) -> void:
	transport.poll()
	sim.advance(dt)
	_flush_events()

func _flush_events() -> void:
	var events := sim.drain_events()
	if events.is_empty():
		return
	var public_events: Array = []
	var private_events: Dictionary = {}
	for ev in events:
		if ev.has("to"):
			var peer: int = int(_player_peer.get(ev["to"], -1))
			if peer != -1:
				if not private_events.has(peer):
					private_events[peer] = []
				private_events[peer].append(ev)
		else:
			public_events.append(ev)
	if not public_events.is_empty():
		for player_id in _player_peer:
			var peer_id := int(_player_peer[player_id])
			var visible := interest_manager.filter_events(sim, str(player_id), public_events)
			if not visible.is_empty(): transport.send(peer_id, {"t": Protocol.EVENTS, "events": visible})
	for peer in private_events:
		transport.send(peer, {"t": Protocol.EVENTS, "events": private_events[peer]})

func _on_message(peer_id: int, msg: Dictionary) -> void:
	match str(msg.get("t", "")):
		Protocol.HELLO:
			_handle_hello(peer_id, msg)
		Protocol.CMD:
			_handle_cmd(peer_id, msg)
		Protocol.PING:
			transport.send(peer_id, {"t": Protocol.PONG, "ts": msg.get("ts", 0)})

func _handle_hello(peer_id: int, msg: Dictionary) -> void:
	if int(msg.get("v", 0)) != Protocol.VERSION:
		transport.send(peer_id, {"t": Protocol.KICK, "reason": "version_mismatch"})
		return
    # Phase 5: derive the player id from the verified account token instead of the peer id.
	var player_name := str(msg.get("name", "Player")).strip_edges()
	if player_name.is_empty():
		player_name = "Player"
	var pid := "p_%d" % peer_id
	if account_store != null:
		var account_id := account_store.validate_token(str(msg.get("token", "")))
		if account_id.is_empty():
			transport.send(peer_id, {"t": Protocol.KICK, "reason": "invalid_token"})
			return
		pid = "u_" + account_id
		player_name = account_store.username_for(account_id)
	else:
		# LAN / offline host: stable account key from username so reconnect restores the same character
		var key := player_name.to_lower().replace(" ", "_")
		for ch in ["/", "\\", ":", "*", "?", "\"", "<", ">", "|"]:
			key = key.replace(ch, "")
		if key.is_empty():
			key = "player"
		pid = "lan_" + key
	if _player_peer.has(pid):
		kick_player(pid, "replaced_session")
	sim.add_player(pid, player_name, str(msg.get("gender", "male")), str(msg.get("outfit", "starter")))
	_peer_player[peer_id] = pid
	_player_peer[pid] = peer_id
	transport.send(peer_id, {
		"t": Protocol.WELCOME,
		"player_id": pid,
		"snapshot": sim.snapshot(),
		"tick": sim.world.tick,
	})

func _handle_cmd(peer_id: int, msg: Dictionary) -> void:
	var pid: String = _peer_player.get(peer_id, "")
	if pid == "":
		return
	var cmd = msg.get("cmd", {})
	if typeof(cmd) != TYPE_DICTIONARY:
		return
	cmd = cmd.duplicate(true)
	cmd["_seq"] = int(msg.get("seq", 0))
	if anti_cheat != null:
		var verdict := anti_cheat.validate(pid, cmd, sim)
		if not bool(verdict.get("ok", false)):
			transport.send(peer_id, {"t": Protocol.REJECT, "seq": msg.get("seq", 0), "error": verdict.get("error", "anti_cheat")})
			if bool(verdict.get("kick", false)): kick_player(pid, "anti_cheat")
			return
	var res := sim.submit(pid, cmd)
	if not res.get("ok", false):
		transport.send(peer_id, {"t": Protocol.REJECT, "seq": msg.get("seq", 0), "error": res.get("error", "unknown")})

func kick_player(player_id: String, reason: String) -> bool:
	if not _player_peer.has(player_id): return false
	var peer_id := int(_player_peer[player_id])
	transport.send(peer_id, {"t": Protocol.KICK, "reason": reason})
	_player_peer.erase(player_id)
	_peer_player.erase(peer_id)
	sim.set_player_online(player_id, false)
	if anti_cheat != null: anti_cheat.clear_player(player_id)
	return true

func _on_peer_disconnected(peer_id: int) -> void:
	var pid: String = _peer_player.get(peer_id, "")
	_peer_player.erase(peer_id)
	if pid != "":
		_player_peer.erase(pid)
		sim.set_player_online(pid, false)
		if anti_cheat != null: anti_cheat.clear_player(pid)

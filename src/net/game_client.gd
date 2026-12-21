# STATUS: DONE
# PHASE: 0
# DEPENDS: src/net/transport.gd, src/net/protocol.gd, src/sim/world_state.gd, src/core/ids.gd
# SPEC: Client side of a session. Sends commands, keeps `mirror` (a WorldState copy that is
#   rebuilt from the welcome snapshot and then updated by events) and re-emits every event so
#   views and UI can react. Views read `mirror`; they never mutate it and never run gameplay
#   rules. Every new simulation event type that changes state MUST get a case in _apply_event.
class_name GameClient
extends RefCounted

signal welcomed(player_id: String)
signal event_received(ev: Dictionary)
signal rejected(seq: int, error: String)
signal kicked(reason: String)
signal disconnected

var transport: Transport
var mirror: WorldState = WorldState.new()
var player_id: String = ""
var connected: bool = false
var net_stats := NetStats.new()
var _ping_timer := 0.0

var _seq: int = 0
var _hello_name: String = "Player"
var _hello_token := ""
var _hello_gender := "male"
var _hello_outfit := "starter"

func _init(p_transport: Transport) -> void:
	transport = p_transport
	transport.message_received.connect(_on_message)
	transport.peer_connected.connect(_on_peer_connected)
	transport.peer_disconnected.connect(_on_peer_disconnected)

## Connect to the host (address/port are ignored by loopback) and send the hello handshake.
func join(player_name: String, address: String, port: int, token: String = "", gender: String = "male", outfit_id: String = "starter") -> int:
	_hello_name = player_name
	_hello_token = token
	_hello_gender = "female" if gender == "female" else "male"
	_hello_outfit = outfit_id
	return transport.connect_to(address, port)

## Returns the sequence number so callers can match a later `rejected` signal.
func send_command(cmd: Dictionary) -> int:
	_seq += 1
	var message := {"t": Protocol.CMD, "seq": _seq, "cmd": cmd}
	net_stats.record_sent(var_to_bytes(message).size())
	transport.send(Protocol.SERVER_PEER_ID, message)
	return _seq

func _on_peer_connected(peer_id: int) -> void:
	if peer_id == Protocol.SERVER_PEER_ID:
		var hello := {"t": Protocol.HELLO, "v": Protocol.VERSION, "name": _hello_name, "token": _hello_token, "gender": _hello_gender, "outfit": _hello_outfit}
		net_stats.record_sent(var_to_bytes(hello).size())
		transport.send(peer_id, hello)

func _on_peer_disconnected(peer_id: int) -> void:
	if peer_id == Protocol.SERVER_PEER_ID:
		connected = false
		disconnected.emit()

func update_net_stats(delta: float) -> void:
	if not connected: return
	_ping_timer += delta
	if _ping_timer >= 2.0:
		_ping_timer = 0.0
		var timestamp := Time.get_ticks_msec()
		net_stats.begin_ping(timestamp)
		var ping := {"t": Protocol.PING, "ts": timestamp}
		net_stats.record_sent(var_to_bytes(ping).size())
		transport.send(Protocol.SERVER_PEER_ID, ping)

func _on_message(_peer_id: int, msg: Dictionary) -> void:
	net_stats.record_received(var_to_bytes(msg).size())
	match str(msg.get("t", "")):
		Protocol.WELCOME:
			mirror = WorldState.from_dict(msg["snapshot"])
			player_id = str(msg["player_id"])
			connected = true
			welcomed.emit(player_id)
		Protocol.EVENTS:
			for ev in msg["events"]:
				_apply_event(ev)
				event_received.emit(ev)
		Protocol.REJECT:
			net_stats.record_rejected()
			rejected.emit(int(msg.get("seq", 0)), str(msg.get("error", "")))
		Protocol.PONG:
			net_stats.finish_ping(int(msg.get("ts", 0)))
		Protocol.KICK:
			connected = false
			kicked.emit(str(msg.get("reason", "")))

func _player(pid: String) -> Dictionary:
	return mirror.players.get(pid, {})

func _node(nid: String) -> Dictionary:
	return mirror.nodes.get(nid, {})

func _apply_event(ev: Dictionary) -> void:
	match str(ev.get("type", "")):
		Ids.EVT_TIME:
			mirror.day = int(ev.get("day", mirror.day))
			mirror.hour = float(ev.get("hour", mirror.hour))
			mirror.tick = int(ev.get("tick", mirror.tick))
		Ids.EVT_WEATHER:
			mirror.flags["weather"] = str(ev.get("weather", "clear"))
			mirror.flags["temperature"] = float(ev.get("temperature", 20.0))
		Ids.EVT_PLAYER_JOINED:
			var joined: Dictionary = ev["player"]
			mirror.players[str(joined["id"])] = joined
		Ids.EVT_PLAYER_LEFT:
			var left := _player(str(ev["player"]))
			if not left.is_empty():
				left["online"] = false
		Ids.EVT_PLAYER_MOVED, Ids.EVT_PLAYER_TELEPORT:
			var moved := _player(str(ev["player"]))
			if not moved.is_empty():
				moved["pos"] = ev["pos"]
				moved["yaw"] = ev.get("yaw", moved.get("yaw", 0.0))
		Ids.EVT_VITALS:
			var vit := _player(str(ev["player"]))
			if not vit.is_empty():
				vit["hp"] = ev["hp"]
				vit["food"] = ev["food"]
				vit["water"] = ev["water"]
				if ev.has("stamina"): vit["stamina"] = ev["stamina"]
				if ev.has("tired"): vit["tired"] = ev["tired"]
		Ids.EVT_INVENTORY:
			var owner := _player(str(ev["player"]))
			if not owner.is_empty():
				owner["inv"] = ev["inv"]
				if ev.has("hotbar"):
					owner["hotbar"] = ev["hotbar"]
		Ids.EVT_NODE_SPAWNED:
			var spawned: Dictionary = ev["node"]
			mirror.nodes[str(spawned["id"])] = spawned
		Ids.EVT_NODE_REMOVED:
			mirror.nodes.erase(str(ev["node"]))
		Ids.EVT_NODE_DAMAGED:
			var hit := _node(str(ev["node"]))
			if not hit.is_empty():
				hit["hp"] = ev["hp"]
		Ids.EVT_NODE_DEPLETED:
			var gone := _node(str(ev["node"]))
			if not gone.is_empty():
				gone["alive"] = false
				gone["hp"] = 0
				gone["respawn_tick"] = ev["respawn_tick"]
		Ids.EVT_NODE_RESPAWNED:
			var back := _node(str(ev["node"]))
			if not back.is_empty():
				back["alive"] = true
				back["hp"] = back["max_hp"]
		Ids.EVT_STRUCTURE_PLACED:
			var placed: Dictionary = ev["structure"]
			mirror.structures[str(placed["id"])] = placed
		Ids.EVT_STRUCTURE_MOVED:
			var moved: Dictionary = mirror.structures.get(str(ev["structure"]), {})
			if not moved.is_empty():
				moved["pos"] = ev["pos"]
				moved["yaw"] = ev["yaw"]
		Ids.EVT_STRUCTURE_UPDATED:
			var updated: Dictionary = ev["structure"]
			mirror.structures[str(updated["id"])] = updated
		Ids.EVT_PLAYER_STATE:
			var pstate := _player(str(ev["player"]))
			if not pstate.is_empty():
				for key in ev["fields"]: pstate[key] = ev["fields"][key]
		Ids.EVT_PET_LEVEL:
			var leveled: Dictionary = mirror.creatures.get(str(ev["creature"]), {})
			if not leveled.is_empty():
				leveled["pet_level"] = ev["level"]
				leveled["max_hp"] = ev["max_hp"]
		Ids.EVT_STRUCTURE_REMOVED:
			mirror.structures.erase(str(ev["structure"]))
		Ids.EVT_STORAGE:
			var chest: Dictionary = mirror.structures.get(str(ev["structure"]), {})
			if not chest.is_empty(): chest["inv"] = ev["inv"]
		Ids.EVT_EQUIPMENT:
			var equipped := _player(str(ev["player"]))
			if not equipped.is_empty():
				equipped["equip"] = ev["equip"]
				if ev.has("dur"): equipped["dur"] = ev["dur"]
				if ev.has("affixes"): equipped["affixes"] = ev["affixes"]
				if ev.has("upgrades"): equipped["upgrades"] = ev["upgrades"]
		Ids.EVT_LOOK:
			var looked := _player(str(ev["player"]))
			if not looked.is_empty():
				looked["equip"] = ev["equip"]
				looked["show_armor"] = bool(ev.get("show_armor", true))
		Ids.EVT_XP:
			var leveled := _player(str(ev["player"]))
			if not leveled.is_empty():
				leveled["xp"] = ev["xp"]
				leveled["level"] = ev["level"]
				leveled["max_hp"] = ev["max_hp"]
				leveled["skills"] = ev["skills"]
				leveled["skill_xp"] = ev["skill_xp"]
		Ids.EVT_STATUS_EFFECT:
			var affected := _player(str(ev["player"]))
			if not affected.is_empty(): affected["effects"] = ev["effects"]
		Ids.EVT_QUEST_UPDATED:
			var quest_owner := _player(str(ev["player"]))
			if not quest_owner.is_empty():
				var quest_states: Dictionary = quest_owner.get("quests", {})
				quest_states[str(ev["quest_id"])] = ev["state"]
				quest_owner["quests"] = quest_states
		Ids.EVT_DISCOVERED:
			var explorer := _player(str(ev["player"]))
			if not explorer.is_empty():
				var found: Dictionary = explorer.get("discoveries", {})
				found[str(ev["discovery"])] = true
				explorer["discoveries"] = found
		Ids.EVT_CREATURE_SPAWNED:
			var born: Dictionary = ev["creature"]
			mirror.creatures[str(born["id"])] = born
		Ids.EVT_CREATURE_MOVED:
			var moving: Dictionary = mirror.creatures.get(str(ev["creature"]), {})
			if not moving.is_empty(): moving["pos"] = ev["pos"]
		Ids.EVT_CREATURE_DAMAGED:
			var wounded: Dictionary = mirror.creatures.get(str(ev["creature"]), {})
			if not wounded.is_empty(): wounded["hp"] = ev["hp"]
		Ids.EVT_CREATURE_DIED:
			var dead: Dictionary = mirror.creatures.get(str(ev["creature"]), {})
			if not dead.is_empty(): dead["alive"] = false
		Ids.EVT_CREATURE_TAMED:
			var pet: Dictionary = mirror.creatures.get(str(ev["creature"]), {})
			if not pet.is_empty():
				pet["tamed"] = true
				pet["owner"] = ev["owner"]
				pet["role"] = ev["role"]
				pet["pet_command"] = ev["pet_command"]
		Ids.EVT_CREATURE_STATE:
			var cstate: Dictionary = mirror.creatures.get(str(ev["creature"]), {})
			if not cstate.is_empty():
				cstate["stunned"] = ev["stunned"]
				cstate["tame_progress"] = ev["tame_progress"]
		Ids.EVT_MOUNTED:
			var mounted_player := _player(str(ev["player"]))
			if not mounted_player.is_empty():
				mounted_player["mount_id"] = ev["creature"]
				mounted_player["mount_can_fly"] = bool(ev.get("can_fly", false))   # MusicDirector: flight theme
		Ids.EVT_DISMOUNTED:
			var dismounted_player := _player(str(ev["player"]))
			if not dismounted_player.is_empty():
				dismounted_player["mount_id"] = ""
				dismounted_player["mount_can_fly"] = false
	# Generic hooks so module events need no edit here: "mirror_flags" {k: v} merges into mirror.flags;
	# "player_fields" {k: v} with "player" merges into that player's dictionary.
	if ev.has("mirror_flags") and ev["mirror_flags"] is Dictionary:
		for key in ev["mirror_flags"]: mirror.flags[key] = ev["mirror_flags"][key]
	if ev.has("player_fields") and ev.has("player") and ev["player_fields"] is Dictionary:
		var target := _player(str(ev["player"]))
		if not target.is_empty():
			for key in ev["player_fields"]: target[key] = ev["player_fields"][key]

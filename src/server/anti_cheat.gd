# STATUS: DONE
# PHASE: 5
# DEPENDS: net/game_host.gd
# SPEC: Host-side command rate/shape validation and escalating invalid-command strikes.
class_name AntiCheat
extends RefCounted

const COMMANDS_PER_SECOND := 60
const STRIKE_LIMIT := 12
var _windows: Dictionary = {}
var _strikes: Dictionary = {}

func validate(player_id: String, command: Dictionary, sim: Simulation) -> Dictionary:
	var now_tick := sim.world.tick
	var window: Dictionary = _windows.get(player_id, {"start": now_tick, "count": 0})
	if now_tick - int(window.start) >= Simulation.TICK_RATE:
		window = {"start": now_tick, "count": 0}
	window["count"] = int(window.count) + 1
	_windows[player_id] = window
	if int(window.count) > COMMANDS_PER_SECOND:
		return _strike(player_id, "command_rate")
	if command.size() > 24 or str(command.get("type", "")).length() > 48:
		return _strike(player_id, "malformed_command")
	if command.has("text") and str(command.text).length() > 180:
		return _strike(player_id, "oversized_text")
	return {"ok": true, "kick": false, "error": ""}

func _strike(player_id: String, reason: String) -> Dictionary:
	var count := int(_strikes.get(player_id, 0)) + 1
	_strikes[player_id] = count
	return {"ok": false, "kick": count >= STRIKE_LIMIT, "error": reason, "strikes": count}

func clear_player(player_id: String) -> void:
	_windows.erase(player_id)
	_strikes.erase(player_id)

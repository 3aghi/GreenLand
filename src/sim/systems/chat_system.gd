# STATUS: DONE
# PHASE: 4
# DEPENDS: sim/simulation.gd
# SPEC: Global text chat with per-player rate limit, length bound and profanity-filter hook.
class_name ChatSystem
extends SimSystem

const MAX_LENGTH := 180
const RATE_LIMIT_TICKS := 20
const FILTER_WORDS := ["<slur>"] # Replace/add project moderation terms here.

func setup(sim: Simulation) -> void:
	sim.register_command(Ids.CMD_CHAT, _cmd_chat)

func _cmd_chat(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var player: Dictionary = sim.world.players[pid]
	if sim.world.tick < int(player.get("chat_next_tick", 0)): return Simulation.fail("chat_rate_limited")
	var message := str(cmd.get("text", "")).strip_edges()
	if message.is_empty(): return Simulation.fail("empty_message")
	if message.begins_with("/ai") or message.begins_with("/trade") or message.begins_with("/buy") or message.begins_with("/sell"):                       # testing shortcut: /ai friend | enemy | neutral | dismiss | list (AiPlayerSystem)
		var reply := AiPlayerSystem.chat_command(sim, pid, message)
		if reply != "": sim.emit_event({"type": Ids.EVT_CHAT, "player": pid, "name": "AI", "text": reply, "to": pid})
		return Simulation.ok()
	if message.length() > MAX_LENGTH: return Simulation.fail("message_too_long")
	message = _filter_text(message)
	if message.is_empty(): return Simulation.fail("empty_message")
	player["chat_next_tick"] = sim.world.tick + RATE_LIMIT_TICKS
	sim.emit_event({"type": Ids.EVT_CHAT, "player": pid, "name": str(player.get("name", "Player")), "text": message})
	if not bool(player.get("is_ai", false)): AiResident.on_chat(sim, pid, message)          # AI residents hear and answer
	return Simulation.ok()

func _filter_text(value: String) -> String:
	var filtered := value
	for word in FILTER_WORDS:
		filtered = filtered.replace(str(word), "•••")
	return filtered

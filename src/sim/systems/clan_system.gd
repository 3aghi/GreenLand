# STATUS: PARTIAL
# PHASE: 7
# DEPENDS: sim/simulation.gd
# SPEC: Lightweight clan/guild system (Utopia Origin style foundation).
#   Players can create a clan, invite, leave. Shared storage is a future step.
#   State lives in world.flags["clans"] and player["clan_id"].
class_name ClanSystem
extends SimSystem

func setup(sim: Simulation) -> void:
	sim.register_command("clan_create", _cmd_create)
	sim.register_command("clan_leave", _cmd_leave)
	sim.register_command("clan_invite", _cmd_invite)
	sim.register_command("clan_join", _cmd_join)

func _clans(sim: Simulation) -> Dictionary:
	if not sim.world.flags.has("clans"):
		sim.world.flags["clans"] = {}
	return sim.world.flags["clans"]

func _cmd_create(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var name := str(cmd.get("name", "")).strip_edges()
	if name.length() < 3 or name.length() > 24:
		return Simulation.fail("bad_name")
	var player: Dictionary = sim.world.players[pid]
	if not str(player.get("clan_id", "")).is_empty():
		return Simulation.fail("already_in_clan")
	var clans := _clans(sim)
	for cid in clans:
		if str(clans[cid].get("name", "")).to_lower() == name.to_lower():
			return Simulation.fail("name_taken")
	var id := sim.world.new_id("clan")
	clans[id] = {"id": id, "name": name, "leader": pid, "members": [pid], "created_tick": sim.world.tick}
	player["clan_id"] = id
	sim.emit_event({"type": "EVT_CLAN_CREATED", "clan": clans[id].duplicate(true), "to": pid})
	return Simulation.ok({"clan_id": id})

func _cmd_leave(sim: Simulation, pid: String, _cmd: Dictionary) -> Dictionary:
	var player: Dictionary = sim.world.players[pid]
	var cid := str(player.get("clan_id", ""))
	if cid.is_empty():
		return Simulation.fail("not_in_clan")
	var clans := _clans(sim)
	if not clans.has(cid):
		player["clan_id"] = ""
		return Simulation.ok()
	var clan: Dictionary = clans[cid]
	var members: Array = clan.get("members", [])
	members.erase(pid)
	clan["members"] = members
	player["clan_id"] = ""
	if members.is_empty():
		clans.erase(cid)
	elif str(clan.get("leader", "")) == pid:
		clan["leader"] = str(members[0])
	sim.emit_event({"type": "EVT_CLAN_LEFT", "player": pid, "clan_id": cid, "to": pid})
	return Simulation.ok()

func _cmd_invite(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var target := str(cmd.get("target", ""))
	if not sim.world.players.has(target):
		return Simulation.fail("no_player")
	var player: Dictionary = sim.world.players[pid]
	var cid := str(player.get("clan_id", ""))
	if cid.is_empty():
		return Simulation.fail("not_in_clan")
	var clans := _clans(sim)
	if not clans.has(cid) or str(clans[cid].get("leader", "")) != pid:
		return Simulation.fail("not_leader")
	sim.world.players[target]["clan_invite"] = cid
	sim.emit_event({"type": "EVT_CLAN_INVITE", "from": pid, "clan_id": cid, "to": target})
	return Simulation.ok()

func _cmd_join(sim: Simulation, pid: String, _cmd: Dictionary) -> Dictionary:
	var player: Dictionary = sim.world.players[pid]
	var cid := str(player.get("clan_invite", ""))
	if cid.is_empty():
		return Simulation.fail("no_invite")
	if not str(player.get("clan_id", "")).is_empty():
		return Simulation.fail("already_in_clan")
	var clans := _clans(sim)
	if not clans.has(cid):
		return Simulation.fail("clan_gone")
	var members: Array = clans[cid].get("members", [])
	if not members.has(pid):
		members.append(pid)
	clans[cid]["members"] = members
	player["clan_id"] = cid
	player.erase("clan_invite")
	sim.emit_event({"type": "EVT_CLAN_JOINED", "player": pid, "clan_id": cid, "to": pid})
	return Simulation.ok()

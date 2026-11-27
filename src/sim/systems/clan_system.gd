# STATUS: DONE
# PHASE: 7
# DEPENDS: sim/simulation.gd
# SPEC: Lightweight clan/guild system (Utopia Origin style foundation).
#   Roles: leader > officer > member. Leader promotes/demotes/transfers; officers invite and kick members.
#   Shared vault: any member deposits, officers+ withdraw (clan["vault"] = {item: count}).
#   State lives in world.flags["clans"] and player["clan_id"].
class_name ClanSystem
extends SimSystem

func setup(sim: Simulation) -> void:
	sim.register_command("clan_create", _cmd_create)
	sim.register_command("clan_leave", _cmd_leave)
	sim.register_command("clan_invite", _cmd_invite)
	sim.register_command("clan_join", _cmd_join)
	sim.register_command("clan_promote", _cmd_promote)
	sim.register_command("clan_demote", _cmd_demote)
	sim.register_command("clan_kick", _cmd_kick)
	sim.register_command("clan_transfer", _cmd_transfer)
	sim.register_command("clan_deposit", _cmd_deposit)
	sim.register_command("clan_withdraw", _cmd_withdraw)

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
	(clan.get("officers", []) as Array).erase(pid)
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
	if not clans.has(cid) or role_rank(clans[cid], pid) < 2:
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


## 3 = leader, 2 = officer, 1 = member, 0 = not in this clan.
static func role_rank(clan: Dictionary, pid: String) -> int:
	if str(clan.get("leader", "")) == pid: return 3
	if (clan.get("officers", []) as Array).has(pid): return 2
	if (clan.get("members", []) as Array).has(pid): return 1
	return 0

## Resolve the caller's clan and the minimum rank needed; returns {clan} or {error}.
func _clan_for(sim: Simulation, pid: String, need: int) -> Dictionary:
	var cid := str(sim.world.players[pid].get("clan_id", ""))
	if cid.is_empty(): return {"error": "not_in_clan"}
	var clans := _clans(sim)
	if not clans.has(cid): return {"error": "clan_gone"}
	if role_rank(clans[cid], pid) < need: return {"error": "not_leader" if need >= 3 else "not_officer"}
	return {"clan": clans[cid]}

func _cmd_promote(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var r := _clan_for(sim, pid, 3)
	if r.has("error"): return Simulation.fail(str(r["error"]))
	var clan: Dictionary = r["clan"]
	var target := str(cmd.get("target", ""))
	if role_rank(clan, target) != 1: return Simulation.fail("not_member")
	var officers: Array = clan.get("officers", [])
	officers.append(target)
	clan["officers"] = officers
	return Simulation.ok()

func _cmd_demote(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var r := _clan_for(sim, pid, 3)
	if r.has("error"): return Simulation.fail(str(r["error"]))
	var clan: Dictionary = r["clan"]
	var target := str(cmd.get("target", ""))
	if role_rank(clan, target) != 2: return Simulation.fail("not_officer")
	(clan.get("officers", []) as Array).erase(target)
	return Simulation.ok()

func _cmd_kick(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var r := _clan_for(sim, pid, 2)
	if r.has("error"): return Simulation.fail(str(r["error"]))
	var clan: Dictionary = r["clan"]
	var target := str(cmd.get("target", ""))
	if role_rank(clan, target) == 0 or role_rank(clan, target) >= role_rank(clan, pid): return Simulation.fail("cannot_kick")
	(clan["members"] as Array).erase(target)
	(clan.get("officers", []) as Array).erase(target)
	if sim.world.players.has(target): sim.world.players[target]["clan_id"] = ""
	sim.emit_event({"type": "EVT_CLAN_LEFT", "player": target, "clan_id": str(clan["id"]), "to": target})
	return Simulation.ok()

func _cmd_transfer(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var r := _clan_for(sim, pid, 3)
	if r.has("error"): return Simulation.fail(str(r["error"]))
	var clan: Dictionary = r["clan"]
	var target := str(cmd.get("target", ""))
	if target == pid or role_rank(clan, target) == 0: return Simulation.fail("not_member")
	(clan.get("officers", []) as Array).erase(target)
	var officers: Array = clan.get("officers", [])
	officers.append(pid)
	clan["officers"] = officers
	clan["leader"] = target
	return Simulation.ok()

func _cmd_deposit(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var r := _clan_for(sim, pid, 1)
	if r.has("error"): return Simulation.fail(str(r["error"]))
	var item := str(cmd.get("item_id", ""))
	var n := int(cmd.get("count", 1))
	var inv: Dictionary = sim.world.players[pid]["inv"]
	if n < 1 or InventoryOps.count(inv, item) < n: return Simulation.fail("missing_item")
	InventoryOps.remove(inv, item, n)
	var vault: Dictionary = (r["clan"] as Dictionary).get("vault", {})
	vault[item] = int(vault.get(item, 0)) + n
	(r["clan"] as Dictionary)["vault"] = vault
	return Simulation.ok()

func _cmd_withdraw(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var r := _clan_for(sim, pid, 2)
	if r.has("error"): return Simulation.fail(str(r["error"]))
	var item := str(cmd.get("item_id", ""))
	var n := int(cmd.get("count", 1))
	var vault: Dictionary = (r["clan"] as Dictionary).get("vault", {})
	if n < 1 or int(vault.get(item, 0)) < n: return Simulation.fail("vault_empty")
	vault[item] = int(vault[item]) - n
	if int(vault[item]) == 0: vault.erase(item)
	InventoryOps.add(sim.world.players[pid]["inv"], item, n)
	return Simulation.ok()

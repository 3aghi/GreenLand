extends RefCounted
## Clan roles (leader/officer/member) and the shared vault.

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "content loads")
	var sim := Simulation.new(data)
	for id in ["l", "o", "m", "x"]: sim.add_player(id, id)
	t.check(bool(sim.submit("l", {"type": "clan_create", "name": "Wolves"}).get("ok", false)), "clan created")
	var cid := str(sim.world.players["l"]["clan_id"])
	for id in ["o", "m"]:
		sim.submit("l", {"type": "clan_invite", "target": id})
		sim.submit(id, {"type": "clan_join"})
	t.eq(str(sim.submit("m", {"type": "clan_promote", "target": "o"}).get("error", "")), "not_leader", "members cannot promote")
	t.check(bool(sim.submit("l", {"type": "clan_promote", "target": "o"}).get("ok", false)), "leader promotes an officer")
	t.check(bool(sim.submit("o", {"type": "clan_invite", "target": "x"}).get("ok", false)), "officers can invite")
	t.eq(str(sim.submit("o", {"type": "clan_kick", "target": "l"}).get("error", "")), "cannot_kick", "officer cannot kick the leader")
	sim.world.players["m"]["inv"] = {"plank": 10}
	t.check(bool(sim.submit("m", {"type": "clan_deposit", "item_id": "plank", "count": 6}).get("ok", false)), "member deposits")
	t.eq(str(sim.submit("m", {"type": "clan_withdraw", "item_id": "plank", "count": 1}).get("error", "")), "not_officer", "member cannot withdraw")
	t.check(bool(sim.submit("o", {"type": "clan_withdraw", "item_id": "plank", "count": 4}).get("ok", false)), "officer withdraws")
	t.eq(int(sim.world.flags["clans"][cid]["vault"].get("plank", 0)), 2, "vault keeps the rest")
	t.eq(str(sim.submit("o", {"type": "clan_withdraw", "item_id": "plank", "count": 9}).get("error", "")), "vault_empty", "cannot overdraw")
	t.check(bool(sim.submit("l", {"type": "clan_transfer", "target": "o"}).get("ok", false)), "leadership transfers")
	t.eq(ClanSystem.role_rank(sim.world.flags["clans"][cid], "l"), 2, "old leader becomes officer")
	t.check(bool(sim.submit("o", {"type": "clan_kick", "target": "m"}).get("ok", false)), "new leader kicks a member")
	t.eq(str(sim.world.players["m"]["clan_id"]), "", "kicked member is clanless")

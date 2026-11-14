extends RefCounted
## Account tokens, bans, atomic world persistence and anti-cheat rate checks.

func run(t: TestCtx) -> void:
	var store := AccountStore.new()
	t.check(store.load_store(), "account store loads or initializes")
	var username := "test_" + str(Time.get_ticks_msec())
	var registered := store.register(username, "GreenLand-Test-Password")
	t.check(bool(registered.get("ok", false)), "account registration succeeds: " + str(registered))
	var account_id := str(registered.get("account_id", ""))
	var login := store.login(username, "GreenLand-Test-Password")
	t.check(bool(login.get("ok", false)), "account login returns token")
	var token := str(login.get("token", ""))
	t.eq(store.validate_token(token), account_id, "valid bearer token resolves account")
	store.set_banned(account_id, true)
	t.eq(store.validate_token(token), "", "banned account token is rejected")
	store.set_banned(account_id, false)

	var snapshot := {"world_seed": 321, "players": {"u1": {"pos": Vector3(1, 2, 3)}}}
	t.check(WorldPersistence.save_world("phase5_test", snapshot), "world snapshot saves atomically")
	var loaded := WorldPersistence.load_world("phase5_test")
	t.eq(int(loaded.get("world_seed", 0)), 321, "world snapshot reloads seed")
	t.eq(loaded.players.u1.pos, Vector3(1, 2, 3), "world snapshot preserves Vector3")

	var data := GameData.new()
	t.check(data.load_all(), "content loads for anti-cheat test")
	var sim := Simulation.new(data)
	sim.add_player("guarded", "Guarded")
	var anti := AntiCheat.new()
	var verdict: Dictionary = {}
	for i in AntiCheat.COMMANDS_PER_SECOND + 1:
		verdict = anti.validate("guarded", {"type": Ids.CMD_CHAT, "text": "ok"}, sim)
	t.check(not bool(verdict.get("ok", true)), "command flood is rejected")

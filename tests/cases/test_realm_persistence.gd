extends RefCounted
## Offline-first realm persistence, account-global home ownership and transfer recovery.

func run(t: TestCtx) -> void:
	var suffix := str(Time.get_ticks_usec())
	var realm_a := "test_a_" + suffix
	var realm_b := "test_b_" + suffix
	var account := "test_account_" + suffix
	var op := "transfer_" + suffix
	var source := {"world_seed": 44, "players": {"hero": {"id": "hero", "level": 12, "inv": {"wood": 8}}}, "nodes": {"n1": {"hp": 2}}, "structures": {}, "flags": {}}
	var destination := {"world_seed": 44, "players": {}, "nodes": {}, "structures": {}, "flags": {}}

	t.check(RealmPersistence.save_realm(realm_a, source), "source realm snapshot persists")
	t.check(RealmPersistence.save_realm(realm_b, destination), "destination realm snapshot persists")
	var loaded := RealmPersistence.load_realm(realm_a)
	t.eq(int(loaded.get("world_seed", 0)), 44, "realm snapshot round-trips")
	t.eq(int(loaded["players"]["hero"]["level"]), 12, "portable player data survives save")

	var first_claim := RealmPersistence.claim_home(account, realm_b, "home_1")
	t.check(bool(first_claim.get("ok", false)), "account can claim its first home")
	var repeated_claim := RealmPersistence.claim_home(account, realm_b, "home_1")
	t.check(bool(repeated_claim.get("ok", false)) and bool(repeated_claim.get("duplicate", false)), "same home claim is idempotent")
	var second_claim := RealmPersistence.claim_home(account, realm_a, "home_2")
	t.eq(str(second_claim.get("error", "")), "account_already_owns_home", "second home across another realm is blocked")
	t.eq(str(RealmPersistence.load_account_profile(account).get("home_realm_id", "")), realm_b, "global home owner remains in original realm")

	var queued := RealmPersistence.enqueue_sync(account, "op_1", realm_a, "resource_gathered", {"node": "n1", "amount": 2})
	t.check(bool(queued.get("ok", false)), "offline sync operation enters durable outbox")
	var queued_again := RealmPersistence.enqueue_sync(account, "op_1", realm_a, "resource_gathered", {"node": "n1", "amount": 2})
	t.check(bool(queued_again.get("ok", false)) and bool(queued_again.get("duplicate", false)), "outbox retries are idempotent")
	t.eq(RealmPersistence.pending_sync(account).size(), 1, "pending outbox exposes one unique operation")

	var moved := RealmPersistence.transfer_character(realm_a, realm_b, "hero", op)
	t.check(bool(moved.get("ok", false)), "character transfers between persisted realms")
	var a_after := RealmPersistence.load_realm(realm_a)
	var b_after := RealmPersistence.load_realm(realm_b)
	t.check(not a_after["players"].has("hero"), "source realm no longer contains transferred character")
	t.check(b_after["players"].has("hero"), "destination realm contains the same character")
	t.eq(int(b_after["players"]["hero"]["level"]), 12, "character progression is portable across realms")
	var retried := RealmPersistence.transfer_character(realm_a, realm_b, "hero", op)
	t.check(bool(retried.get("ok", false)) and bool(retried.get("duplicate", false)), "transfer retry does not duplicate the character")
	t.eq(RealmPersistence.load_realm(realm_b)["players"].size(), 1, "destination has exactly one character record")

	# The API rejects path traversal rather than allowing a caller-controlled file path.
	t.check(not RealmPersistence.save_realm("../outside", source), "realm IDs cannot escape the save directory")

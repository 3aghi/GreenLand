extends RefCounted
## Offline-first realm persistence, account-global home ownership and transfer recovery.

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "game data including realm directory loads")
	var realms := data.table("realms")
	t.eq(realms.size(), 10, "ten configurable realm entries are available")
	var canonical_worlds: Dictionary = {}
	for realm_id in realms:
		canonical_worlds[str(realms[realm_id].get("canonical_world_id", ""))] = true
	t.eq(canonical_worlds.size(), 1, "all ten realm entries share one canonical world topology")
	t.check(canonical_worlds.has("greenland_world"), "realm directory points to the canonical WorldDef world ID")
	var canonical_world := WorldDef.load_default()
	t.eq(canonical_world.world_id(), "greenland_world", "canonical world definition has the stable world ID")
	var expected_topology_hash := canonical_world.topology_hash()
	var expected_region_ids := _sorted_ids(canonical_world.regions())
	var expected_landmark_ids := _sorted_ids(canonical_world.landmarks())
	var configured_realm_ids: Array = realms.keys()
	configured_realm_ids.sort()
	var canonical_realm_ids: Array = canonical_world.realm_ids().duplicate()
	canonical_realm_ids.sort()
	t.eq(configured_realm_ids, canonical_realm_ids, "realm directory and canonical world expose the same realm IDs")
	for realm_id in realms:
		var realm_config: Dictionary = realms[realm_id]
		t.eq(str(realm_config.get("canonical_world_id", "")), canonical_world.world_id(),
			"realm %s resolves to the actual canonical world ID" % str(realm_id))
		var realm_world := WorldDef.load_default()
		t.eq(realm_world.topology_hash(), expected_topology_hash,
			"realm %s uses the same shared canonical topology" % str(realm_id))
		t.eq(_sorted_ids(realm_world.regions()), expected_region_ids,
			"realm %s preserves all authored region IDs" % str(realm_id))
		t.eq(_sorted_ids(realm_world.landmarks()), expected_landmark_ids,
			"realm %s preserves all authored landmark IDs" % str(realm_id))

	var suffix := str(Time.get_ticks_usec())
	var realm_a := "test_a_" + suffix
	var realm_b := "test_b_" + suffix
	var account := "test_account_" + suffix
	var op := "transfer_" + suffix
	var source := {"world_seed": 44, "players": {"hero": {"id": "hero", "level": 12, "inv": {"wood": 8}}}, "nodes": {"n1": {"hp": 2}}, "structures": {}, "flags": {"realm_marker": "source"}}
	var destination := {"world_seed": 44, "players": {}, "nodes": {}, "structures": {}, "flags": {"realm_marker": "destination"}}

	t.check(RealmPersistence.save_realm(realm_a, source), "source realm snapshot persists")
	t.check(RealmPersistence.save_realm(realm_b, destination), "destination realm snapshot persists")
	var loaded := RealmPersistence.load_realm(realm_a)
	t.eq(int(loaded.get("world_seed", 0)), 44, "realm snapshot round-trips")
	t.eq(int(loaded["players"]["hero"]["level"]), 12, "portable player data survives save")
	var loaded_destination := RealmPersistence.load_realm(realm_b)
	t.eq(str(loaded.get("flags", {}).get("realm_marker", "")), "source", "source realm keeps its own mutable world state")
	t.eq(str(loaded_destination.get("flags", {}).get("realm_marker", "")), "destination", "destination realm keeps independent mutable world state")
	t.check(loaded.get("nodes", {}).has("n1") and loaded_destination.get("nodes", {}).is_empty(), "resource depletion/state does not leak between realms")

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
	t.eq(str(a_after.get("flags", {}).get("realm_marker", "")), "source", "character transfer preserves source realm world state")
	t.eq(str(b_after.get("flags", {}).get("realm_marker", "")), "destination", "character transfer does not overwrite destination realm world state")
	t.check(a_after.get("nodes", {}).has("n1") and b_after.get("nodes", {}).is_empty(), "realm-local resource state stays in its original realm after transfer")
	var retried := RealmPersistence.transfer_character(realm_a, realm_b, "hero", op)
	t.check(bool(retried.get("ok", false)) and bool(retried.get("duplicate", false)), "transfer retry does not duplicate the character")
	t.eq(RealmPersistence.load_realm(realm_b)["players"].size(), 1, "destination has exactly one character record")

	# Full home aggregate relocation keeps nested storage/production data and consumes the stone once.
	var home_source := RealmPersistence.load_realm(realm_b)
	home_source["homes"] = {"home_1": {"home_id": "home_1", "owner_account_id": account, "structure_ids": ["house_1"], "storage": {"wood": 90}, "production": {"crop": "sunpetal", "progress": 0.75}, "permissions": {"friend": "visitor"}}}
	home_source["structures"] = {"house_1": {"id": "house_1", "owner": account, "home_id": "home_1", "building_id": "house"}}
	var home_destination := RealmPersistence.load_realm(realm_a)
	home_destination["homes"] = {}
	home_destination["structures"] = {}
	t.check(RealmPersistence.save_realm(realm_b, home_source), "source home aggregate is stored")
	t.check(RealmPersistence.save_realm(realm_a, home_destination), "destination home realm is stored")
	var portable_player := {"id": account, "inv": {"home_relocation_stone": 1, "wood": 7}, "level": 12}
	t.check(RealmPersistence.sync_portable_character(account, portable_player, realm_b), "portable profile with relocation stone is saved")
	var relocated := RealmPersistence.relocate_home(account, realm_b, realm_a, "home_1", "home_relocation_stone", "home_move_" + suffix)
	t.check(bool(relocated.get("ok", false)), "complete home aggregate relocates")
	var moved_home_world := RealmPersistence.load_realm(realm_a)
	var old_home_world := RealmPersistence.load_realm(realm_b)
	t.check(moved_home_world["homes"].has("home_1") and not old_home_world["homes"].has("home_1"), "home identity moves to destination only")
	t.eq(int(moved_home_world["homes"]["home_1"]["storage"]["wood"]), 90, "home storage contents move intact")
	t.eq(float(moved_home_world["homes"]["home_1"]["production"]["progress"]), 0.75, "home production state moves intact")
	t.eq(str(moved_home_world["homes"]["home_1"]["permissions"]["friend"]), "visitor", "home permissions move intact")
	t.check(moved_home_world["structures"].has("house_1") and not old_home_world["structures"].has("house_1"), "all linked structures move with the home")
	var profile_after_move := RealmPersistence.load_account_profile(account)
	t.eq(str(profile_after_move.get("home_realm_id", "")), realm_a, "global home location updates")
	t.eq(int(profile_after_move["character"]["inv"].get("home_relocation_stone", 0)), 0, "relocation stone is consumed after commit")
	var retry_move := RealmPersistence.relocate_home(account, realm_b, realm_a, "home_1", "home_relocation_stone", "home_move_" + suffix)
	t.check(bool(retry_move.get("ok", false)) and bool(retry_move.get("duplicate", false)), "home relocation retry is idempotent")
	t.eq(int(RealmPersistence.load_account_profile(account)["character"]["inv"].get("wood", 0)), 7, "unrelated inventory is preserved")

	# Missing relocation stone fails before the transaction and does not move the home.
	var fail_account := "test_fail_account_" + suffix
	RealmPersistence.save_account_profile(fail_account, {"home_id": "home_fail", "home_realm_id": realm_b, "character": {"inv": {"wood": 4}}})
	var fail_world := RealmPersistence.load_realm(realm_b)
	fail_world["homes"]["home_fail"] = {"home_id": "home_fail", "owner_account_id": fail_account, "structure_ids": [], "storage": {"stone": 2}}
	RealmPersistence.save_realm(realm_b, fail_world)
	var failed_move := RealmPersistence.relocate_home(fail_account, realm_b, realm_a, "home_fail", "home_relocation_stone", "home_fail_" + suffix)
	t.eq(str(failed_move.get("error", "")), "missing_relocation_stone", "missing stone blocks relocation")
	t.check(RealmPersistence.load_realm(realm_b)["homes"].has("home_fail"), "failed relocation leaves source home intact")

	# The API rejects path traversal rather than allowing a caller-controlled file path.
	t.check(not RealmPersistence.save_realm("../outside", source), "realm IDs cannot escape the save directory")
	_cleanup_file("user://realms/worlds/" + realm_a + "/world.gls")
	_cleanup_file("user://realms/worlds/" + realm_b + "/world.gls")
	_cleanup_file("user://realms/accounts/" + account + "/profile.gls")
	_cleanup_file("user://realms/accounts/" + account + "/outbox.gls")
	_cleanup_file("user://realms/accounts/" + fail_account + "/profile.gls")
	_cleanup_file("user://realms/transactions/" + op + ".txn")
	_cleanup_file("user://realms/transactions/home_move_" + suffix + ".txn")

static func _cleanup_file(path: String) -> void:
	var absolute := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(absolute)

static func _sorted_ids(entries: Array) -> Array:
	var ids: Array = []
	for entry in entries:
		ids.append(str(entry.get("id", "")))
	ids.sort()
	return ids

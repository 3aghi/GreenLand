# STATUS: DONE
# PHASE: 9
# DEPENDS: net/world_persistence.gd
# SPEC: Offline realm persistence (account profile + per-realm world saves) from the Orion realm work.
# Realm-scoped persistence and account-global character profiles for offline-first play.
# Realm snapshots are independent; portable character progress is stored once per account.
# Every write uses a journal-friendly atomic replacement (temp + backup + rollback).
class_name RealmPersistence
extends RefCounted

const ROOT := "user://realms/"
const FORMAT := 1
const PORTABLE_FIELDS := [
	"id", "name", "gender", "outfit", "inv", "equip", "show_armor", "hotbar",
	"level", "xp", "skills", "quests", "quest_flags", "pets",
	"pet_collection", "mounts", "abilities", "runes", "spellbook", "affixes", "upgrades"
]

static func save_realm(realm_id: String, snapshot: Dictionary) -> bool:
	if not _valid_id(realm_id) or snapshot.is_empty():
		return false
	var payload := {"format": FORMAT, "realm_id": realm_id, "snapshot": snapshot.duplicate(true)}
	return _write_atomic(_realm_path(realm_id), payload)

static func load_realm(realm_id: String) -> Dictionary:
	if not _valid_id(realm_id):
		return {}
	var payload := _read_container(_realm_path(realm_id))
	if int(payload.get("format", 0)) > FORMAT or str(payload.get("realm_id", realm_id)) != realm_id:
		return {}
	var snapshot = payload.get("snapshot", {})
	return snapshot.duplicate(true) if typeof(snapshot) == TYPE_DICTIONARY else {}

static func save_account_profile(account_id: String, profile: Dictionary) -> bool:
	if not _valid_id(account_id):
		return false
	var current := load_account_profile(account_id)
	var merged := current.duplicate(true)
	merged.merge(profile.duplicate(true), true)
	merged["account_id"] = account_id
	merged["profile_version"] = maxi(1, int(merged.get("profile_version", 1)))
	return _write_atomic(_profile_path(account_id), {"format": FORMAT, "profile": merged})

static func load_account_profile(account_id: String) -> Dictionary:
	if not _valid_id(account_id):
		return {}
	var payload := _read_container(_profile_path(account_id))
	if int(payload.get("format", 0)) > FORMAT:
		return {}
	var profile = payload.get("profile", {})
	return profile.duplicate(true) if typeof(profile) == TYPE_DICTIONARY else {}

# A home claim is account-global, not tied to a particular realm save.
# Repeating the same claim is idempotent; claiming a second home is rejected.
static func claim_home(account_id: String, realm_id: String, home_id: String) -> Dictionary:
	if not _valid_id(account_id) or not _valid_id(realm_id) or not _valid_id(home_id):
		return {"ok": false, "error": "invalid_identity"}
	var profile := load_account_profile(account_id)
	var existing := str(profile.get("home_id", ""))
	if not existing.is_empty():
		if existing == home_id and str(profile.get("home_realm_id", "")) == realm_id:
			return {"ok": true, "duplicate": true, "home_id": home_id}
		return {"ok": false, "error": "account_already_owns_home"}
	profile["home_id"] = home_id
	profile["home_realm_id"] = realm_id
	profile["home_claimed_at"] = int(Time.get_unix_time_from_system())
	if not save_account_profile(account_id, profile):
		return {"ok": false, "error": "profile_write_failed"}
	return {"ok": true, "duplicate": false, "home_id": home_id}

# Persist portable character fields in the account profile without copying realm state.
static func sync_portable_character(account_id: String, player: Dictionary, realm_id: String) -> bool:
	if not _valid_id(account_id) or not _valid_id(realm_id) or player.is_empty():
		return false
	var portable: Dictionary = {}
	for field in PORTABLE_FIELDS:
		if player.has(field):
			portable[field] = player[field].duplicate(true) if typeof(player[field]) in [TYPE_ARRAY, TYPE_DICTIONARY] else player[field]
	portable["current_realm_id"] = realm_id
	return save_account_profile(account_id, {"character": portable, "last_realm_id": realm_id})

# Durable outbox for later server sync. Operation IDs are idempotency keys.
static func enqueue_sync(account_id: String, operation_id: String, realm_id: String, kind: String, payload: Dictionary) -> Dictionary:
	if not _valid_id(account_id) or not _valid_id(operation_id) or not _valid_id(realm_id) or kind.strip_edges().is_empty():
		return {"ok": false, "error": "invalid_operation"}
	var path := _outbox_path(account_id)
	var entries := _read_array(path)
	for entry in entries:
		if str(entry.get("operation_id", "")) != operation_id:
			continue
		if str(entry.get("kind", "")) == kind and str(entry.get("realm_id", "")) == realm_id and entry.get("payload", {}) == payload:
			return {"ok": true, "duplicate": true}
		return {"ok": false, "error": "operation_id_conflict"}
	entries.append({
		"operation_id": operation_id,
		"realm_id": realm_id,
		"kind": kind,
		"payload": payload.duplicate(true),
		"created_at": int(Time.get_unix_time_from_system()),
		"attempts": 0,
		"status": "pending"
	})
	if not _write_atomic(path, {"format": FORMAT, "entries": entries}):
		return {"ok": false, "error": "outbox_write_failed"}
	return {"ok": true, "duplicate": false}

static func pending_sync(account_id: String) -> Array:
	if not _valid_id(account_id):
		return []
	var out: Array = []
	for entry in _read_array(_outbox_path(account_id)):
		if str(entry.get("status", "pending")) == "pending":
			out.append(entry.duplicate(true))
	return out

# Transactional offline character transfer. The journal contains the intended after-images.
# Startup recovery replays those after-images, so a crash cannot permanently duplicate or lose
# the character between the source and destination realm files.
static func transfer_character(source_realm: String, destination_realm: String, player_id: String, operation_id: String) -> Dictionary:
	if not _valid_id(source_realm) or not _valid_id(destination_realm) or not _valid_id(player_id) or not _valid_id(operation_id):
		return {"ok": false, "error": "invalid_identity"}
	if source_realm == destination_realm:
		return {"ok": false, "error": "already_in_realm"}
	var journal_path := _transaction_path(operation_id)
	if FileAccess.file_exists(journal_path):
		var existing := _read_container(journal_path)
		if str(existing.get("kind", "")) != "character_transfer" or str(existing.get("player_id", "")) != player_id or str(existing.get("source_realm", "")) != source_realm or str(existing.get("destination_realm", "")) != destination_realm:
			return {"ok": false, "error": "operation_id_conflict"}
		if str(existing.get("status", "")) == "committed":
			_sync_transfer_profile(existing)
			return {"ok": true, "duplicate": true}
		if not _apply_transfer_after_images(existing):
			return {"ok": false, "error": "recovery_required"}
		_sync_transfer_profile(existing)
		existing["status"] = "committed"
		_write_atomic(journal_path, existing)
		return {"ok": true, "duplicate": true}
	var source := load_realm(source_realm)
	var destination := load_realm(destination_realm)
	if source.is_empty() or destination.is_empty():
		return {"ok": false, "error": "realm_not_found"}
	var source_players: Dictionary = source.get("players", {})
	var destination_players: Dictionary = destination.get("players", {})
	if not source_players.has(player_id):
		return {"ok": false, "error": "character_not_in_source"}
	if destination_players.has(player_id):
		return {"ok": false, "error": "character_already_in_destination"}
	var character: Dictionary = source_players[player_id].duplicate(true)
	var source_after := source.duplicate(true)
	var destination_after := destination.duplicate(true)
	source_after["players"].erase(player_id)
	destination_after["players"][player_id] = character
	destination_after["players"][player_id]["current_realm_id"] = destination_realm
	var journal := {
		"format": FORMAT, "operation_id": operation_id, "kind": "character_transfer",
		"status": "prepared", "source_realm": source_realm, "destination_realm": destination_realm,
		"player_id": player_id, "source_after": source_after, "destination_after": destination_after
	}
	if not _write_atomic(journal_path, journal):
		return {"ok": false, "error": "journal_write_failed"}
	if not _apply_transfer_after_images(journal):
		return {"ok": false, "error": "recovery_required"}
	if not _sync_transfer_profile(journal):
		return {"ok": false, "error": "profile_sync_required"}
	journal["status"] = "committed"
	if not _write_atomic(journal_path, journal):
		return {"ok": false, "error": "commit_marker_write_failed"}
	return {"ok": true, "duplicate": false}


# Relocate the complete home aggregate. The account profile owns the single-home invariant;
# realm snapshots own the aggregate and its structures. The stone is consumed only in the
# journaled profile after-images, so validation failures never charge the player.
static func relocate_home(account_id: String, source_realm: String, destination_realm: String, home_id: String, stone_item_id: String, operation_id: String) -> Dictionary:
	if not _valid_id(account_id) or not _valid_id(source_realm) or not _valid_id(destination_realm) or not _valid_id(home_id) or not _valid_id(stone_item_id) or not _valid_id(operation_id):
		return {"ok": false, "error": "invalid_identity"}
	if source_realm == destination_realm:
		return {"ok": false, "error": "already_in_home_realm"}
	var journal_path := _transaction_path(operation_id)
	if FileAccess.file_exists(journal_path):
		var prior := _read_container(journal_path)
		if str(prior.get("kind", "")) != "home_relocation" or str(prior.get("account_id", "")) != account_id or str(prior.get("home_id", "")) != home_id or str(prior.get("source_realm", "")) != source_realm or str(prior.get("destination_realm", "")) != destination_realm or str(prior.get("stone_item_id", "")) != stone_item_id:
			return {"ok": false, "error": "operation_id_conflict"}
		if str(prior.get("status", "")) == "committed":
			return {"ok": true, "duplicate": true}
		if not _apply_home_after_images(prior):
			return {"ok": false, "error": "recovery_required"}
		prior["status"] = "committed"
		if not _write_atomic(journal_path, prior):
			return {"ok": false, "error": "commit_marker_write_failed"}
		return {"ok": true, "duplicate": true}
	var profile := load_account_profile(account_id)
	if str(profile.get("home_id", "")) != home_id or str(profile.get("home_realm_id", "")) != source_realm:
		return {"ok": false, "error": "home_ownership_mismatch"}
	var character: Dictionary = profile.get("character", {})
	var inventory: Dictionary = character.get("inv", {})
	if int(inventory.get(stone_item_id, 0)) < 1:
		return {"ok": false, "error": "missing_relocation_stone"}
	var source := load_realm(source_realm)
	var destination := load_realm(destination_realm)
	if source.is_empty() or destination.is_empty():
		return {"ok": false, "error": "realm_not_found"}
	var source_homes: Dictionary = source.get("homes", {})
	var destination_homes: Dictionary = destination.get("homes", {})
	if not source_homes.has(home_id) or destination_homes.has(home_id):
		return {"ok": false, "error": "home_aggregate_missing_or_duplicate"}
	var raw_aggregate = source_homes[home_id]
	if typeof(raw_aggregate) != TYPE_DICTIONARY:
		return {"ok": false, "error": "home_aggregate_invalid"}
	var aggregate: Dictionary = raw_aggregate.duplicate(true)
	if str(aggregate.get("owner_account_id", "")) != account_id:
		return {"ok": false, "error": "home_aggregate_owner_mismatch"}
	var raw_structure_ids = aggregate.get("structure_ids", [])
	if typeof(raw_structure_ids) != TYPE_ARRAY:
		return {"ok": false, "error": "home_structure_list_invalid"}
	var structure_ids: Array = raw_structure_ids
	var source_structures: Dictionary = source.get("structures", {})
	var destination_structures: Dictionary = destination.get("structures", {})
	var seen_structures: Dictionary = {}
	for structure_id in structure_ids:
		var sid := str(structure_id)
		if seen_structures.has(sid) or not source_structures.has(sid) or destination_structures.has(sid):
			return {"ok": false, "error": "home_structure_validation_failed"}
		seen_structures[sid] = true
		var structure: Dictionary = source_structures[sid]
		if str(structure.get("owner_account_id", structure.get("owner", ""))) != account_id:
			return {"ok": false, "error": "home_structure_owner_mismatch"}
		if structure.has("home_id") and str(structure.get("home_id", "")) != home_id:
			return {"ok": false, "error": "home_structure_link_mismatch"}
	# Prepare complete after-images before writing anything.
	var source_after := source.duplicate(true)
	var destination_after := destination.duplicate(true)
	if not source_after.has("homes"):
		source_after["homes"] = {}
	if not destination_after.has("homes"):
		destination_after["homes"] = {}
	if not source_after.has("structures"):
		source_after["structures"] = {}
	if not destination_after.has("structures"):
		destination_after["structures"] = {}
	source_after["homes"].erase(home_id)
	destination_after["homes"][home_id] = aggregate
	for structure_id in structure_ids:
		var sid := str(structure_id)
		var moved_structure: Dictionary = source_after["structures"][sid].duplicate(true)
		moved_structure["realm_id"] = destination_realm
		destination_after["structures"][sid] = moved_structure
		source_after["structures"].erase(sid)
	var profile_after := profile.duplicate(true)
	var character_after: Dictionary = profile_after.get("character", {}).duplicate(true)
	var inventory_after: Dictionary = character_after.get("inv", {}).duplicate(true)
	inventory_after[stone_item_id] = int(inventory_after[stone_item_id]) - 1
	if int(inventory_after[stone_item_id]) <= 0:
		inventory_after.erase(stone_item_id)
	character_after["inv"] = inventory_after
	profile_after["character"] = character_after
	profile_after["home_realm_id"] = destination_realm
	profile_after["home_relocated_at"] = int(Time.get_unix_time_from_system())
	var journal := {
		"format": FORMAT, "operation_id": operation_id, "kind": "home_relocation",
		"status": "prepared", "account_id": account_id, "home_id": home_id, "stone_item_id": stone_item_id,
		"source_realm": source_realm, "destination_realm": destination_realm,
		"source_after": source_after, "destination_after": destination_after,
		"profile_after": profile_after
	}
	if not _write_atomic(journal_path, journal):
		return {"ok": false, "error": "journal_write_failed"}
	if not _apply_home_after_images(journal):
		return {"ok": false, "error": "recovery_required"}
	journal["status"] = "committed"
	if not _write_atomic(journal_path, journal):
		return {"ok": false, "error": "commit_marker_write_failed"}
	return {"ok": true, "duplicate": false, "home_id": home_id, "realm_id": destination_realm}

static func _apply_home_after_images(journal: Dictionary) -> bool:
	var source_realm := str(journal.get("source_realm", ""))
	var destination_realm := str(journal.get("destination_realm", ""))
	var account_id := str(journal.get("account_id", ""))
	var source_after = journal.get("source_after", {})
	var destination_after = journal.get("destination_after", {})
	var profile_after = journal.get("profile_after", {})
	if not _valid_id(source_realm) or not _valid_id(destination_realm) or not _valid_id(account_id):
		return false
	if typeof(source_after) != TYPE_DICTIONARY or typeof(destination_after) != TYPE_DICTIONARY or typeof(profile_after) != TYPE_DICTIONARY:
		return false
	if not save_realm(destination_realm, destination_after):
		return false
	if not save_realm(source_realm, source_after):
		return false
	return save_account_profile(account_id, profile_after)

static func recover_pending_transactions() -> int:
	var dir := DirAccess.open(ROOT + "transactions/")
	if dir == null:
		return 0
	var recovered := 0
	for filename in dir.get_files():
		if not filename.ends_with(".txn"):
			continue
		var journal := _read_container(ROOT + "transactions/" + filename)
		var kind := str(journal.get("kind", ""))
		if str(journal.get("status", "")) == "committed":
			continue
		var applied := false
		if kind == "character_transfer":
			applied = _apply_transfer_after_images(journal) and _sync_transfer_profile(journal)
		elif kind == "home_relocation":
			applied = _apply_home_after_images(journal)
		if applied:
			journal["status"] = "committed"
			if _write_atomic(ROOT + "transactions/" + filename, journal):
				recovered += 1
	return recovered

static func _sync_transfer_profile(journal: Dictionary) -> bool:
	var player_id := str(journal.get("player_id", ""))
	var destination_realm := str(journal.get("destination_realm", ""))
	var destination_after = journal.get("destination_after", {})
	if not _valid_id(player_id) or not _valid_id(destination_realm) or typeof(destination_after) != TYPE_DICTIONARY:
		return false
	var players: Dictionary = destination_after.get("players", {})
	if not players.has(player_id):
		return false
	return sync_portable_character(player_id, players[player_id], destination_realm)

static func _apply_transfer_after_images(journal: Dictionary) -> bool:
	var source_realm := str(journal.get("source_realm", ""))
	var destination_realm := str(journal.get("destination_realm", ""))
	var source_after = journal.get("source_after", {})
	var destination_after = journal.get("destination_after", {})
	if not _valid_id(source_realm) or not _valid_id(destination_realm):
		return false
	if typeof(source_after) != TYPE_DICTIONARY or typeof(destination_after) != TYPE_DICTIONARY:
		return false
	# Destination first, source second. A prepared journal is replayed before any realm is opened.
	if not save_realm(destination_realm, destination_after):
		return false
	if not save_realm(source_realm, source_after):
		return false
	return true

static func _read_array(path: String) -> Array:
	var payload := _read_container(path)
	var entries = payload.get("entries", [])
	return entries.duplicate(true) if typeof(entries) == TYPE_ARRAY else []

static func _read_container(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var parsed = str_to_var(file.get_as_text())
	file.close()
	return parsed if typeof(parsed) == TYPE_DICTIONARY else {}

static func _write_atomic(path: String, payload: Dictionary) -> bool:
	var absolute := ProjectSettings.globalize_path(path)
	var parent := absolute.get_base_dir()
	if not DirAccess.dir_exists_absolute(parent) and DirAccess.make_dir_recursive_absolute(parent) != OK:
		return false
	var temp := absolute + ".tmp"
	var backup := absolute + ".bak"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(var_to_str(payload))
	file.flush()
	file.close()
	if FileAccess.file_exists(backup):
		DirAccess.remove_absolute(backup)
	var had_old := FileAccess.file_exists(absolute)
	if had_old and DirAccess.rename_absolute(absolute, backup) != OK:
		DirAccess.remove_absolute(temp)
		return false
	if DirAccess.rename_absolute(temp, absolute) != OK:
		if had_old and FileAccess.file_exists(backup):
			DirAccess.rename_absolute(backup, absolute)
		DirAccess.remove_absolute(temp)
		return false
	if FileAccess.file_exists(backup):
		DirAccess.remove_absolute(backup)
	return true

static func _valid_id(value: String) -> bool:
	if value.is_empty() or value.length() > 64:
		return false
	for i in value.length():
		var c := value.unicode_at(i)
		if not ((c >= 48 and c <= 57) or (c >= 65 and c <= 90) or (c >= 97 and c <= 122) or c == 45 or c == 95):
			return false
	return true

static func _realm_path(realm_id: String) -> String:
	return ROOT + "worlds/" + realm_id + "/world.gls"

static func _profile_path(account_id: String) -> String:
	return ROOT + "accounts/" + account_id + "/profile.gls"

static func _outbox_path(account_id: String) -> String:
	return ROOT + "accounts/" + account_id + "/outbox.gls"

static func _transaction_path(operation_id: String) -> String:
	return ROOT + "transactions/" + operation_id + ".txn"

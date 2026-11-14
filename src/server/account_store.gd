# STATUS: DONE
# PHASE: 5
# DEPENDS:
# SPEC: File-backed account registration/login, salted password hashes, expiring bearer tokens and bans.
class_name AccountStore
extends RefCounted

const PATH := "user://server/accounts.json"
const TOKEN_LIFETIME := 300
var accounts: Dictionary = {}
var tokens: Dictionary = {}

func load_store() -> bool:
	accounts.clear()
	tokens.clear()
	if not FileAccess.file_exists(PATH): return save_store()
	var file := FileAccess.open(PATH, FileAccess.READ)
	if file == null: return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not parsed is Dictionary: return false
	accounts = parsed.get("accounts", {})
	tokens = parsed.get("tokens", {})
	return true

func register(username: String, password: String) -> Dictionary:
	var clean := username.strip_edges()
	if clean.length() < 3 or clean.length() > 24: return {"ok": false, "error": "bad_username"}
	if password.length() < 8 or password.length() > 128: return {"ok": false, "error": "weak_password"}
	for account_id in accounts:
		if str(accounts[account_id].get("username", "")).to_lower() == clean.to_lower(): return {"ok": false, "error": "username_taken"}
	var account_id := Crypto.new().generate_random_bytes(12).hex_encode()
	var salt := Crypto.new().generate_random_bytes(16).hex_encode()
	accounts[account_id] = {"username": clean, "salt": salt, "password_hash": _hash_password(salt, password), "banned": false, "created": int(Time.get_unix_time_from_system())}
	if not save_store(): accounts.erase(account_id); return {"ok": false, "error": "storage_error"}
	return {"ok": true, "account_id": account_id}

func login(username: String, password: String) -> Dictionary:
	for account_id in accounts:
		var account: Dictionary = accounts[account_id]
		if str(account.get("username", "")).to_lower() != username.strip_edges().to_lower(): continue
		if bool(account.get("banned", false)): return {"ok": false, "error": "banned"}
		if _hash_password(str(account.get("salt", "")), password) != str(account.get("password_hash", "")): break
		var token := Crypto.new().generate_random_bytes(32).hex_encode()
		tokens[_hash_token(token)] = {"account_id": str(account_id), "expires": int(Time.get_unix_time_from_system()) + TOKEN_LIFETIME}
		if not save_store(): return {"ok": false, "error": "storage_error"}
		return {"ok": true, "token": token, "account_id": str(account_id), "username": str(account.username)}
	return {"ok": false, "error": "invalid_credentials"}

func validate_token(token: String) -> String:
	if token.is_empty(): return ""
	var key := _hash_token(token)
	if not tokens.has(key): return ""
	var entry: Dictionary = tokens[key]
	if int(entry.get("expires", 0)) < int(Time.get_unix_time_from_system()):
		tokens.erase(key)
		save_store()
		return ""
	var account_id := str(entry.get("account_id", ""))
	if not accounts.has(account_id) or bool(accounts[account_id].get("banned", false)): return ""
	tokens.erase(key)
	save_store()
	return account_id

func username_for(account_id: String) -> String:
	return str(accounts.get(account_id, {}).get("username", "Player"))

func revoke_token(token: String) -> void:
	tokens.erase(_hash_token(token))
	save_store()

func set_banned(account_id: String, banned: bool) -> bool:
	if not accounts.has(account_id): return false
	accounts[account_id]["banned"] = banned
	if banned:
		for key in tokens.keys():
			if str(tokens[key].get("account_id", "")) == account_id: tokens.erase(key)
	return save_store()

func save_store() -> bool:
	var dir := "user://server"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var path := PATH
	var temp := path + ".tmp"
	var backup := path + ".bak"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null: return false
	file.store_string(JSON.stringify({"accounts": accounts, "tokens": tokens}, "\t"))
	var err := file.get_error()
	file.close()
	if err != OK: return false
	var absolute_path := ProjectSettings.globalize_path(path)
	var absolute_temp := ProjectSettings.globalize_path(temp)
	var absolute_backup := ProjectSettings.globalize_path(backup)
	if FileAccess.file_exists(backup): DirAccess.remove_absolute(absolute_backup)
	if FileAccess.file_exists(path) and DirAccess.rename_absolute(absolute_path, absolute_backup) != OK: return false
	if DirAccess.rename_absolute(absolute_temp, absolute_path) != OK:
		if FileAccess.file_exists(backup): DirAccess.rename_absolute(absolute_backup, absolute_path)
		return false
	if FileAccess.file_exists(backup): DirAccess.remove_absolute(absolute_backup)
	return true

func _hash_password(salt: String, password: String) -> String:
	var digest := (salt + ":" + password).to_utf8_buffer()
	for iteration in 4096:
		var context := HashingContext.new()
		context.start(HashingContext.HASH_SHA256)
		context.update(digest)
		digest = context.finish()
	return digest.hex_encode()

func _hash_token(token: String) -> String:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(token.to_utf8_buffer())
	return context.finish().hex_encode()

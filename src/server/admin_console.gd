# STATUS: DONE
# PHASE: 5
# DEPENDS: server/account_store.gd, net/game_host.gd, server/world_persistence.gd
# SPEC: Token-protected server administration commands for status, save, kick and account bans.
class_name AdminConsole
extends RefCounted

var admin_token := ""
var host: GameHost
var accounts: AccountStore
var world_name := "world1"

func configure(token: String, p_host: GameHost, p_accounts: AccountStore, p_world: String) -> void:
	admin_token = token
	host = p_host
	accounts = p_accounts
	world_name = p_world

func execute(token: String, line: String) -> Dictionary:
	if admin_token.is_empty() or token != admin_token: return {"ok": false, "error": "unauthorized"}
	var parts := line.strip_edges().split(" ", false)
	if parts.is_empty(): return {"ok": false, "error": "empty_command"}
	match parts[0]:
		"register":
			if parts.size() < 3: return {"ok": false, "error": "usage_register_username_password"}
			return accounts.register(parts[1], parts[2])
		"login":
			if parts.size() < 3: return {"ok": false, "error": "usage_login_username_password"}
			return accounts.login(parts[1], parts[2])
		"status":
			return {"ok": true, "players": host.sim.world.players.size(), "tick": host.sim.world.tick, "world": world_name}
		"save":
			return {"ok": WorldPersistence.save_world(world_name, host.sim.snapshot())}
		"kick":
			if parts.size() < 2: return {"ok": false, "error": "usage_kick_player_id"}
			return {"ok": host.kick_player(parts[1], "admin_kick")}
		"ban", "unban":
			if parts.size() < 2: return {"ok": false, "error": "usage_account_id"}
			return {"ok": accounts.set_banned(parts[1], parts[0] == "ban")}
	return {"ok": false, "error": "unknown_command"}

# STATUS: DONE
# PHASE: 9
# DEPENDS: sim/simulation.gd, player counters (kills, gathered, crafted, codex), data table "daily_templates" + "daily_config"
# SPEC: Three small quests per real day per player (idea #8 of docs/team/IDEAS_ROADMAP.md), chosen deterministically from
#   the player's level tier. Progress = counter growth since the quest was assigned, so nothing else has to know about it.
#   Finishing all three extends a streak; streak rewards (map, regional materials, ingots) bring the player back day after day.
#   player["daily"] = {"day": int, "streak": int, "quests": [{template, kind, target, count, base, done, label_args}], "bonus_paid": bool}
class_name DailyQuestSystem
extends SimSystem

const CHECK_EVERY_TICKS := 40

## Real calendar day number (local time). Tests override it.
static var day_override := -1

static func today() -> int:
	if day_override >= 0: return day_override
	var bias := int(Time.get_time_zone_from_system().get("bias", 0))
	return int((Time.get_unix_time_from_system() + bias * 60.0) / 86400.0)

func tick(sim: Simulation, _dt: float) -> void:
	if sim.world.tick % CHECK_EVERY_TICKS != 23: return
	for pid in sim.world.players:
		var player: Dictionary = sim.world.players[pid]
		if not bool(player.get("online", true)): continue
		update(sim, str(pid), player)

static func _total(d: Variant) -> int:
	var n := 0
	for k in (d as Dictionary): n += int(d[k])
	return n

static func _counter(player: Dictionary, kind: String, target: String) -> int:
	match kind:
		"kill": return _total(player.get("kills", {})) if target == "" else int((player.get("kills", {}) as Dictionary).get(target, 0))
		"gather": return int((player.get("gathered", {}) as Dictionary).get(target, 0)) + int((player.get("harvested", {}) as Dictionary).get(target, 0))
		"craft": return _total(player.get("crafted", {}))
		"discover": return ((player.get("codex", {}) as Dictionary).get("seen", {}) as Dictionary).size()
	return 0

## Assigns the day's quests when the day changed, then checks completion. Public for tests.
func update(sim: Simulation, pid: String, player: Dictionary) -> void:
	var cfg: Dictionary = sim.data.get_def("daily_config", "main")
	if not bool(cfg.get("enabled", true)): return
	var daily: Dictionary = player.get("daily", {})
	var day := today()
	if int(daily.get("day", -1)) != day:
		# the streak survives only if yesterday's quests were all finished
		var streak := int(daily.get("streak", 0))
		if int(daily.get("day", -1)) != day - 1 or not bool(daily.get("bonus_paid", false)): streak = 0
		daily = {"day": day, "streak": streak, "quests": _assign(sim, pid, player, day), "bonus_paid": false}
		player["daily"] = daily
		_publish(sim, pid, daily)
		sim.emit_event({"type": "daily_assigned", "player": pid, "to": pid})
		return
	var changed := false
	var all_done := true
	for q in daily["quests"]:
		if not bool(q["done"]) and _counter(player, str(q["kind"]), str(q["target"])) - int(q["base"]) >= int(q["count"]):
			q["done"] = true
			changed = true
			_reward(sim, pid, player, cfg.get("quest_reward", {}), 1.0)
			sim.emit_event({"type": "daily_done", "player": pid, "template": str(q["template"]), "to": pid})
		if not bool(q["done"]): all_done = false
	if all_done and not bool(daily.get("bonus_paid", false)):
		daily["bonus_paid"] = true
		daily["streak"] = int(daily["streak"]) + 1
		changed = true
		_reward(sim, pid, player, cfg.get("all_done_reward", {}), 1.0)
		for step in cfg.get("streak_rewards", []):
			if int(step["streak"]) == int(daily["streak"]) or (int(step.get("every", 0)) > 0 and int(daily["streak"]) % int(step["every"]) == 0):
				_reward(sim, pid, player, step.get("reward", {}), 1.0)
				sim.emit_event({"type": "daily_streak", "player": pid, "streak": int(daily["streak"]), "to": pid})
	if changed: _publish(sim, pid, daily)

func _assign(sim: Simulation, pid: String, player: Dictionary, day: int) -> Array:
	var level := int(player.get("level", 1))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s:%d:%d" % [pid, day, sim.world.world_seed])
	var ids: Array = sim.data.table("daily_templates").keys()
	ids.sort()
	var picked: Array = []
	var pool := ids.duplicate()
	var cfg: Dictionary = sim.data.get_def("daily_config", "main")
	for i in mini(int(cfg.get("quests_per_day", 3)), pool.size()):
		var idx := rng.randi_range(0, pool.size() - 1)
		var tid: String = pool[idx]
		pool.remove_at(idx)
		var def := sim.data.get_def("daily_templates", tid)
		var tier: Dictionary = {}
		for t in def["tiers"]:
			tier = t
			if level <= int(t["max_level"]): break
		var target := ""
		if tier.has("targets"):
			var targets: Array = tier["targets"]
			target = str(targets[rng.randi_range(0, targets.size() - 1)])
		var count := rng.randi_range(int(tier["count"][0]), int(tier["count"][1]))
		picked.append({"template": tid, "kind": str(def["kind"]), "target": target, "count": count, "base": _counter(player, str(def["kind"]), target), "done": false})
	return picked

func _reward(sim: Simulation, pid: String, player: Dictionary, reward: Dictionary, mult: float) -> void:
	var level := int(player.get("level", 1))
	var coin := int(float(int(reward.get("coin", 0)) + int(reward.get("coin_per_level", 0)) * level) * mult)
	var xp := int(float(int(reward.get("xp", 0)) + int(reward.get("xp_per_level", 0)) * level) * mult)
	if coin > 0: InventoryOps.add(player["inv"], "coin", coin)
	for item in reward.get("items", {}): InventoryOps.add(player["inv"], str(item), int(reward["items"][item]))
	player["xp"] = int(player.get("xp", 0)) + xp
	sim.emit_event({"type": Ids.EVT_INVENTORY, "player": pid, "inv": player["inv"].duplicate(true), "hotbar": player.get("hotbar", []).duplicate(true), "to": pid})

func _publish(sim: Simulation, pid: String, daily: Dictionary) -> void:
	sim.emit_event({"type": Ids.EVT_PLAYER_STATE, "player": pid, "fields": {"daily": daily.duplicate(true)}, "to": pid})

# STATUS: DONE
# PHASE: 7
# DEPENDS: equipment_system.gd, data/progression.json ("pvp")
# SPEC: Peace/Chaos like Utopia: Origin. Safe zones around beacons/portal shops:
#   - Target in safe zone cannot be damaged (name shows white / safe).
#   - Nobody can attack out of a sanctuary either.
#   Going chaos takes 15 s ("arming"); everyone nearby is warned when it starts. A chaos player may hit ANYONE, and a
#   peace player may hit a chaos player (self defence); two peace players can never hurt each other.
#   The victim's whole backpack goes into a death bag the killer can open at once (SurvivalSystem).
class_name PvpSystem
extends SimSystem

func setup(sim: Simulation) -> void:
	sim.register_command(Ids.CMD_SET_PVP, _cmd_set)
	sim.register_command(Ids.CMD_ATTACK_PLAYER, _cmd_attack)

## Portal / shop safe radius (Utopia Origin style sanctuary).
static func safe_radius(sim: Simulation) -> float:
	return float(sim.data.get_def("progression", "pvp").get("safe_zone_radius", 18.0))

static func is_in_safe_zone(sim: Simulation, pos: Vector3) -> bool:
	var r := safe_radius(sim)
	for sid in sim.world.structures:
		var st: Dictionary = sim.world.structures[sid]
		var bid := str(st.get("building_id", ""))
		var def := sim.data.get_def("buildings", bid)
		if not (bool(def.get("beacon", false)) or bool(def.get("safe_zone", false)) or bid in ["beacon", "portal_shop", "hearth_cornerstone"]):
			continue
		var spos: Vector3 = st.get("pos", Vector3.ZERO)
		if Vector2(pos.x - spos.x, pos.z - spos.z).length() <= r:
			return true
	# NPC shop flags
	var npcs: Dictionary = sim.world.flags.get("npcs", {})
	for nid in npcs:
		var n: Dictionary = npcs[nid]
		if not bool(n.get("safe_zone", true)):
			continue
		var npos: Vector3 = n.get("pos", Vector3.ZERO)
		if Vector2(pos.x - npos.x, pos.z - npos.z).length() <= r * 0.7:
			return true
	return false

func tick(sim: Simulation, _dt: float) -> void:
	if sim.world.tick % 10 != 0: return
	for pid in sim.world.players:
		var p: Dictionary = sim.world.players[pid]
		var arm_at := int(p.get("pvp_arm_tick", 0))
		if arm_at <= 0 or sim.world.tick < arm_at: continue
		p["pvp_arm_tick"] = 0
		p["pvp"] = true
		sim.emit_event({"type": Ids.EVT_PLAYER_STATE, "player": str(pid), "fields": {"pvp": true, "pvp_arming": 0}, "to": str(pid)})
		warn_nearby(sim, str(pid), "toast.pvp_now_chaos")

## Players within earshot get a heads-up so they can run: who, how far.
static func warn_nearby(sim: Simulation, pid: String, key: String) -> void:
	var radius := float(sim.data.get_def("progression", "pvp").get("warn_radius", 60.0))
	var me: Dictionary = sim.world.players.get(pid, {})
	var mp: Vector3 = me.get("pos", Vector3.ZERO)
	for other_id in sim.world.players:
		if str(other_id) == pid: continue
		var other: Dictionary = sim.world.players[other_id]
		if not bool(other.get("online", true)) or int(other.get("map_id", 1)) != int(me.get("map_id", 1)): continue
		var op: Vector3 = other.get("pos", Vector3.ZERO)
		var dist := Vector2(op.x - mp.x, op.z - mp.z).length()
		if dist > radius: continue
		sim.emit_event({"type": "toast", "player": str(other_id), "text": key, "args": [str(me.get("name", "?")), int(dist)], "to": str(other_id)})

func _cmd_set(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var cfg := sim.data.get_def("progression", "pvp")
	var player: Dictionary = sim.world.players[pid]
	var enabled := bool(cmd.get("enabled", false))
	if enabled:
		if int(player.get("level", 1)) < int(cfg.get("min_level", 10)): return Simulation.fail("pvp_locked")
		if bool(player.get("pvp", false)) or int(player.get("pvp_arm_tick", 0)) > 0: return Simulation.ok()
		var arm_s := float(cfg.get("arm_seconds", 15.0))
		player["pvp_arm_tick"] = sim.world.tick + int(arm_s * Simulation.TICK_RATE)
		sim.emit_event({"type": Ids.EVT_PLAYER_STATE, "player": pid, "fields": {"pvp_arming": arm_s}, "to": pid})
		warn_nearby(sim, pid, "toast.pvp_arming_near")
		return Simulation.ok({"arming": arm_s})
	if int(player.get("pvp_arm_tick", 0)) > 0:           # changed my mind during the countdown
		player["pvp_arm_tick"] = 0
		sim.emit_event({"type": Ids.EVT_PLAYER_STATE, "player": pid, "fields": {"pvp_arming": 0}, "to": pid})
		return Simulation.ok()
	if sim.world.tick < int(player.get("pvp_lock_tick", 0)): return Simulation.fail("pvp_cooldown")
	player["pvp"] = false
	sim.emit_event({"type": Ids.EVT_PLAYER_STATE, "player": pid, "fields": {"pvp": false}, "to": pid})
	return Simulation.ok()

func _cmd_attack(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var target_id := str(cmd.get("target_player", ""))
	if target_id == pid or not sim.world.players.has(target_id): return Simulation.fail("no_such_player")
	var cfg := sim.data.get_def("progression", "pvp")
	var player: Dictionary = sim.world.players[pid]
	var target: Dictionary = sim.world.players[target_id]
	# Chaos players hit anyone; peace players may only answer a chaos player. Two peace players never fight.
	if not bool(player.get("pvp", false)) and not bool(target.get("pvp", false)): return Simulation.fail("peace")
	if not str(player.get("dungeon", "")).is_empty() or not str(target.get("dungeon", "")).is_empty(): return Simulation.fail("in_dungeon")
	if float(target.get("hp", 0.0)) <= 0.0: return Simulation.fail("already_dead")
	if not bool(target.get("online", true)): return Simulation.fail("no_such_player")
	if int(player.get("map_id", 1)) != int(target.get("map_id", 1)): return Simulation.fail("wrong_map")
	var stats := EquipmentSystem.stats_of(sim, pid)
	var pos: Vector3 = player.get("pos", Vector3.ZERO)
	var tpos: Vector3 = target.get("pos", Vector3.ZERO)
	# Safe zone: cannot kill someone standing at portal/shop
	if is_in_safe_zone(sim, tpos):
		return Simulation.fail("safe_zone")
	if is_in_safe_zone(sim, pos):         # no sniping out of a sanctuary: its protection works both ways
		return Simulation.fail("safe_zone")
	# Bow / crossbow / sickle reach an airborne rider (see MountKnockoff); everything else keeps the normal weapon reach.
	var unseat_reach := MountKnockoff.unseating_reach(sim, pid, target)
	if Vector2(pos.x - tpos.x, pos.z - tpos.z).length() > maxf(float(stats.reach), unseat_reach) + 0.8: return Simulation.fail("too_far")
	if sim.world.tick < int(player.get("attack_next_tick", 0)): return Simulation.fail("cooldown")
	# Ranged weapons spend ammo like they do against creatures; every swing costs stamina.
	var weapon := sim.data.get_def("items", str(player.get("equip", {}).get("weapon", "")))
	var ammo_damage := 0.0
	if bool(weapon.get("ranged", false)):
		var ammo_id := CombatSystem.pick_ammo(sim, player, weapon)
		if ammo_id.is_empty() or not InventoryOps.remove(player["inv"], ammo_id, 1): return Simulation.fail("no_ammo")
		ammo_damage = float(sim.data.get_def("items", ammo_id).get("damage", 0.0))
		CombatSystem.emit_shot(sim, pid, target_id, "player", tpos, ammo_id, str(player.get("equip", {}).get("weapon", "")))
		CombatSystem.maybe_recover_arrow(sim, pid, weapon, ammo_id, tpos)
	if not SurvivalSystem.spend_stamina(player, Rules.STAMINA_ATTACK_COST * 0.5): return Simulation.fail("no_stamina")
	player["attack_next_tick"] = sim.world.tick + maxi(1, int(float(stats.speed) * Simulation.TICK_RATE))
	var lock := sim.world.tick + int(float(cfg.get("toggle_cooldown_s", 120.0)) * Simulation.TICK_RATE)
	player["pvp_lock_tick"] = lock
	target["pvp_lock_tick"] = lock
	var target_stats := EquipmentSystem.stats_of(sim, target_id)
	var crit := ProgressionSystem.crit_roll(sim, player)
	var raw := (float(stats.damage) + ammo_damage) * ProgressionSystem.damage_bonus(sim, player) * float(cfg.get("damage_mult", 0.6))
	if StatusEffectSystem.has(player, "strength"): raw *= Rules.STRENGTH_MULT
	if crit: raw *= float(sim.data.get_def("progression", "combat").get("crit_multiplier", 1.75))
	var damage := roundf(maxf(1.0, raw - float(target_stats.armor) * 0.5))
	ProgressionSystem.wear(sim, pid, "weapon")
	target["last_attacker"] = pid                       # lets an AI player remember who beat it (revenge)
	target["last_attacked_tick"] = sim.world.tick
	target["hp"] = maxf(0.0, float(target.get("hp", 1.0)) - damage)
	sim.emit_event({"type": Ids.EVT_PLAYER_HURT, "player": target_id, "damage": damage, "cause": pid})
	sim.emit_event({"type": Ids.EVT_VITALS, "player": target_id, "hp": target["hp"], "food": target["food"], "water": target["water"], "to": target_id})
	if unseat_reach > 0.0 and float(target["hp"]) > 0.0:
		MountKnockoff.unseat(sim, pid, target_id)
	if float(target["hp"]) <= 0.0:
		var kills: Dictionary = player.get("kills", {})
		kills["player"] = int(kills.get("player", 0)) + 1
		player["kills"] = kills
		# Farming one victim over and over gives nothing: the reward only counts once per victim per window.
		var kill_log: Dictionary = player.get("pvp_kill_log", {})
		if sim.world.tick >= int(kill_log.get(target_id, 0)):
			player["xp"] = int(player.get("xp", 0)) + int(cfg.get("kill_xp", 25))
			kill_log[target_id] = sim.world.tick + int(float(cfg.get("farm_window_s", 600.0)) * Simulation.TICK_RATE)
			player["pvp_kill_log"] = kill_log
	return Simulation.ok()

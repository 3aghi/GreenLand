# STATUS: DONE
# PHASE: 2
# DEPENDS: sim/systems/equipment_system.gd, sim/systems/creature_ai_system.gd
# SPEC: Host-authoritative creature combat with reach, cooldown, rarity and loot validation.
# API: func setup(sim: Simulation) -> void
class_name CombatSystem
extends SimSystem

func setup(sim: Simulation) -> void:
	sim.register_command(Ids.CMD_ATTACK, _cmd_attack)

func _cmd_attack(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var target_id := str(cmd.get("target_id", ""))
	if not sim.world.creatures.has(target_id): return Simulation.fail("no_such_creature")
	var creature: Dictionary = sim.world.creatures[target_id]
	if not bool(creature.get("alive", true)): return Simulation.fail("creature_dead")
	if bool(creature.get("tamed", false)): return Simulation.fail("creature_tamed")
	var player: Dictionary = sim.world.players[pid]
	var stats := EquipmentSystem.stats_of(sim, pid)
	var player_pos: Vector3 = player.get("pos", Vector3.ZERO)
	var target_pos: Vector3 = creature.get("pos", Vector3.ZERO)
	if Vector2(player_pos.x - target_pos.x, player_pos.z - target_pos.z).length() > float(stats.reach) + 0.8:
		return Simulation.fail("too_far")
	if int(creature.get("map_id", 1)) != int(player.get("map_id", 1)) and int(creature.get("map_id", 1)) != 0:
		if str(player.get("dungeon", "")).is_empty():
			return Simulation.fail("wrong_map")
	if not SurvivalSystem.spend_stamina(player, Rules.STAMINA_ATTACK_COST * 0.5):
		return Simulation.fail("no_stamina")
	var cooldown_ticks := maxi(1, int(float(stats.speed) * Simulation.TICK_RATE))
	if sim.world.tick < int(player.get("attack_next_tick", 0)): return Simulation.fail("cooldown")
	creature["provoked"] = true
	var weapon_id := str(player.get("equip", {}).get("weapon", ""))
	var weapon := sim.data.get_def("items", weapon_id)
	var ammo_def := {}
	var shot_ammo := ""
	if bool(weapon.get("ranged", false)):
		var ammo_id := pick_ammo(sim, player, weapon)
		if ammo_id.is_empty() or not InventoryOps.remove(player["inv"], ammo_id, 1): return Simulation.fail("no_ammo")
		ammo_def = sim.data.get_def("items", ammo_id)
		shot_ammo = ammo_id
	var skill_level := int(player.get("skills", {}).get("combat", 1))
	var damage := maxf(1.0, float(stats.damage) * (1.0 + float(skill_level - 1) * 0.02) * ProgressionSystem.damage_bonus(sim, player))
	damage += float(ammo_def.get("damage", 0.0))          # special arrows add their own punch
	var charged := bool(cmd.get("charged", false)) and float(weapon.get("charge_mult", 0.0)) > 1.0
	if charged: damage *= float(weapon["charge_mult"])    # long-press heavy swing / drawn shot
	var crit := ProgressionSystem.crit_roll(sim, player)
	if StatusEffectSystem.has(player, "strength"): damage *= Rules.STRENGTH_MULT
	if crit: damage *= float(sim.data.get_def("progression", "combat").get("crit_multiplier", 1.75))
	damage = roundf(damage)
	ProgressionSystem.wear(sim, pid, "weapon")
	player["attack_next_tick"] = sim.world.tick + (cooldown_ticks * 3 / 2 if charged else cooldown_ticks)
	if not shot_ammo.is_empty():
		emit_shot(sim, pid, target_id, "creature", target_pos, shot_ammo, weapon_id)
		maybe_recover_arrow(sim, pid, weapon, shot_ammo, target_pos)
	deal_damage(sim, pid, target_id, damage, crit, true)
	EnchantSystem.on_hit(sim, pid, target_id, damage)
	var splash := maxf(float(weapon.get("aoe", 0.0)), float(ammo_def.get("aoe", 0.0)))
	if splash > 0.0: _splash(sim, pid, target_id, target_pos, splash, damage * SPLASH_SHARE)
	return Simulation.ok()

## Each weapon fires its own ammo class ("arrow" bows, "bolt" crossbows, ...). A weapon of tier N also fires every
## lower-tier ammo of its class (a stronger bow can use the previous level's arrows); higher-tier ammo is too heavy
## for it. The best usable ammo in the backpack is used first.
static func pick_ammo(sim: Simulation, player: Dictionary, weapon: Dictionary) -> String:
	return pick_ammo_from(sim.data, player.get("inv", {}), weapon)

static func pick_ammo_from(data: GameData, inv: Dictionary, weapon: Dictionary) -> String:
	var cls := str(weapon.get("ammo_class", ""))
	if cls.is_empty(): return ""
	var best := ""
	var best_key := -1.0
	for item_id in inv:
		if int(inv[item_id]) <= 0: continue
		var def := data.get_def("items", str(item_id))
		if str(def.get("category", "")) != "ammo" or str(def.get("ammo_class", "")) != cls: continue
		var tier := int(def.get("ammo_tier", 1))
		if tier > int(weapon.get("ammo_tier", 1)): continue
		var key := float(tier) * 1000.0 + float(def.get("damage", 0.0))
		if key > best_key:
			best_key = key
			best = str(item_id)
	return best

## Plain bows (weapon `ammo_recover`) leave some arrows lying where they struck; crossbow bolts and gun shots are always spent.
## The arrows are reserved for the shooter for a while (loot pile rules) and can be picked up like any pile.
static func maybe_recover_arrow(sim: Simulation, pid: String, weapon: Dictionary, ammo_id: String, at: Vector3) -> void:
	var chance := float(weapon.get("ammo_recover", 0.0))
	if chance <= 0.0 or sim.rng.randf() >= chance: return
	var shooter: Dictionary = sim.world.players.get(pid, {})
	LootPileSystem.add_to_nearby(sim, at, int(shooter.get("map_id", 1)), ammo_id, 1, pid, "arrows")

## Public event for the shot's flight visuals (arrow / bolt / blast travelling from the shooter to the target).
static func emit_shot(sim: Simulation, pid: String, target_id: String, kind: String, target_pos: Vector3, ammo_id: String, weapon_id: String) -> void:
	var shooter: Dictionary = sim.world.players.get(pid, {})
	sim.emit_event({"type": Ids.EVT_SHOT, "player": pid, "target": target_id, "target_kind": kind, "from": shooter.get("pos", Vector3.ZERO), "to": target_pos, "ammo": ammo_id, "weapon": weapon_id})

const SPLASH_SHARE := 0.6
const SPLASH_MAX_VICTIMS := 6

## Sweeping / exploding hits: every other hostile creature near the target takes a share of the damage.
static func _splash(sim: Simulation, pid: String, primary: String, centre: Vector3, radius: float, damage: float) -> void:
	var map_id := int(sim.world.players[pid].get("map_id", 1))
	var victims: Array = []
	for cid in sim.world.creatures:
		if str(cid) == primary: continue
		var c: Dictionary = sim.world.creatures[cid]
		if not bool(c.get("alive", true)) or bool(c.get("tamed", false)): continue
		if int(c.get("map_id", 1)) != map_id and int(c.get("map_id", 1)) != 0: continue
		var cp: Vector3 = c.get("pos", Vector3.ZERO)
		if Vector2(cp.x - centre.x, cp.z - centre.z).length() <= radius: victims.append(str(cid))
		if victims.size() >= SPLASH_MAX_VICTIMS: break
	for cid in victims: deal_damage(sim, pid, cid, roundf(maxf(1.0, damage)), false, false)

## Shared by melee, abilities and pets. Applies damage to a creature, handles death, loot, xp, kills.
## `pid` gets the credit. Pets pass emit_attack=false.
static func deal_damage(sim: Simulation, pid: String, target_id: String, damage: float, crit: bool, emit_attack: bool) -> void:
	if not sim.world.creatures.has(target_id) or not sim.world.players.has(pid): return
	var creature: Dictionary = sim.world.creatures[target_id]
	if not bool(creature.get("alive", true)): return
	var player: Dictionary = sim.world.players[pid]
	creature["provoked"] = true
	var cdef := sim.data.get_def("creatures", str(creature.get("type", "")))
	var stun_weapon := emit_attack and bool(cdef.get("tameable", false)) and not bool(creature.get("tamed", false)) \
		and (bool(sim.data.get_def("items", str(player.get("equip", {}).get("weapon", ""))).get("stun", false)) or bool(sim.data.get_def("items", str(player.get("equip", {}).get("weapon", ""))).get("stun_tool", false)))
	creature["hp"] = maxf(0.0, float(creature.get("hp", 1.0)) - damage)
	if stun_weapon:
		# Utopia-style taming: club blows never kill, they stun the animal when it is weak.
		var max_hp := float(creature.get("max_hp", 10.0))
		creature["hp"] = maxf(1.0, float(creature["hp"]))
		if float(creature["hp"]) <= max_hp * 0.3 and not bool(creature.get("stunned", false)):
			creature["stunned"] = true
			creature["stunned_until"] = sim.world.tick + 45 * Simulation.TICK_RATE
			sim.emit_event({"type": Ids.EVT_CREATURE_STATE, "creature": target_id, "stunned": true, "tame_progress": float(creature.get("tame_progress", 0.0))})
	if emit_attack:
		sim.emit_event({"type": Ids.EVT_ATTACK, "player": pid, "target": target_id, "damage": damage, "crit": crit})
	if float(creature["hp"]) <= 0.0:
		creature["alive"] = false
		if bool(creature.get("dungeon_boss", false)):
			# Mark THIS creature's dungeon as cleared (it used to flag starter_ruins for every dungeon's boss).
			var cleared_bag: Dictionary = sim.world.flags.get("dungeons", {})
			var cleared_id := str(creature.get("dungeon", "starter_ruins"))
			if cleared_bag.has(cleared_id): (cleared_bag[cleared_id] as Dictionary)["cleared"] = true
		var def := sim.data.get_def("creatures", str(creature.get("type", "")))
		var kills: Dictionary = player.get("kills", {})
		var creature_type := str(creature.get("type", ""))
		kills[creature_type] = int(kills.get(creature_type, 0)) + 1
		player["kills"] = kills
		var kill_xp := int(def.get("xp", 10))
		player["xp"] = int(player.get("xp", 0)) + kill_xp
		SkillSystem.add_xp(player, "combat", kill_xp)
		var drops := LootRoller.roll(sim, str(def.get("loot_table", "")))
		if drops.is_empty() and def.get("loot", {}):
			for item_id in def["loot"]:
				drops[str(item_id)] = int(def["loot"][item_id])
		if bool(creature.get("boss", false)):
			drops["coin"] = int(drops.get("coin", 0)) + 30
			drops["crystal"] = int(drops.get("crystal", 0)) + 1
		# The loot stays on the ground where the creature fell; the killer has a head start to pick it up.
		var cpos: Vector3 = creature.get("pos", player.get("pos", Vector3.ZERO))
		var pile_id := LootPileSystem.spawn_pile(sim, cpos, int(creature.get("map_id", player.get("map_id", 1))), drops, pid, "creature")
		sim.emit_event({"type": Ids.EVT_CREATURE_DIED, "creature": target_id, "killer": pid, "drops": drops, "pile": pile_id})
		PetSystem.on_kill(sim, pid, creature.get("pos", Vector3.ZERO))
	else:
		sim.emit_event({"type": Ids.EVT_CREATURE_DAMAGED, "creature": target_id, "hp": creature["hp"], "damage": damage, "crit": crit, "by": pid})

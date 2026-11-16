# STATUS: DONE
# MODULE: PETUI - capture, companion management, feeding, star fusion, skills and mount/guard bonuses.
# Commands: petui_capture, petui_feed, petui_merge, petui_release, petui_rename, petui_skill.
# All persistent state lives in sim.world.creatures / sim.world.players.
class_name PetManagementSystem
extends SimSystem

const MAX_STARS := 5
const DEFAULT_MOUNT_CARRY_BONUS := 18.0
const CARE_INTERVAL_TICKS := 1200 # one in-game minute at 20 ticks/second
const FARM_PRODUCT_INTERVAL_TICKS := 6000 # five in-game minutes
const MAX_STORED_PRODUCTS_PER_PET := 20

# Production is intentionally species-driven and stored on the pet until collected.
# A farm pet only produces while cared for; this avoids free passive resources from
# abandoned/neglected animals and keeps the simulation deterministic.
const FARM_PRODUCTS := {
	"chicken": {"item": "egg", "amount": 1, "hunger_min": 25.0},
	"cow": {"item": "milk", "amount": 1, "hunger_min": 35.0},
	"pig": {"item": "truffle", "amount": 1, "hunger_min": 40.0},
	"rabbit": {"item": "rabbit_fur", "amount": 1, "hunger_min": 30.0}
}

func setup(sim: Simulation) -> void:
	sim.register_command("petui_capture", _cmd_capture)
	sim.register_command("petui_feed", _cmd_feed)
	sim.register_command("petui_merge", _cmd_merge)
	sim.register_command("petui_release", _cmd_release)
	sim.register_command("petui_rename", _cmd_rename)
	sim.register_command("petui_skill", _cmd_skill)
	sim.register_command("petui_collect_products", _cmd_collect_products)

func tick(sim: Simulation, _dt: float) -> void:
	_tick_pet_care_and_production(sim)
	# Mount load bonus is cheap to calculate and is mirrored once per second.
	for pid in sim.world.players:
		var player: Dictionary = sim.world.players[pid]
		var bonus := 0.0
		var mount_id := str(player.get("mount_id", ""))
		if not mount_id.is_empty() and sim.world.creatures.has(mount_id):
			var mount: Dictionary = sim.world.creatures[mount_id]
			if (mount.get("expedition", {}) as Dictionary).is_empty() and bool(mount.get("alive", true)) and bool(mount.get("tamed", false)) and str(mount.get("owner", "")) == str(pid):
				var profile := sim.data.get_def("pet_profiles", str(mount.get("type", "")))
				bonus = float(profile.get("mount_carry_bonus", DEFAULT_MOUNT_CARRY_BONUS))
		var guard_bonus := _guard_bonus(sim, str(pid), player)
		var previous := float(player.get("petui_mount_capacity_bonus", -1.0))
		var previous_guard := float(player.get("petui_defense_bonus", -1.0))
		if not is_equal_approx(previous, bonus) or not is_equal_approx(previous_guard, guard_bonus):
			player["petui_mount_capacity_bonus"] = bonus
			player["petui_defense_bonus"] = guard_bonus
			sim.emit_event({"type": Ids.EVT_PLAYER_STATE, "player": str(pid), "fields": {"petui_mount_capacity_bonus": bonus, "petui_defense_bonus": guard_bonus}, "to": str(pid)})
	# Ensure older saves and pets captured before this module existed have safe defaults.
	for cid in sim.world.creatures:
		var pet: Dictionary = sim.world.creatures[cid]
		if not bool(pet.get("tamed", false)): continue
		if not pet.has("pet_star"): pet["pet_star"] = 0
		if not pet.has("pet_xp"): pet["pet_xp"] = 0
		if not pet.has("pet_level"): pet["pet_level"] = 1
		if not pet.has("pet_name"): pet["pet_name"] = ""
		if not pet.has("pet_bond"): pet["pet_bond"] = 0
		if not pet.has("pet_hunger"): pet["pet_hunger"] = 100.0
		if not pet.has("pet_happiness"): pet["pet_happiness"] = 100.0
		if not pet.has("pet_stamina"): pet["pet_stamina"] = 100.0
		if not pet.has("pet_products"): pet["pet_products"] = {}
		if not pet.has("pet_last_product_tick"): pet["pet_last_product_tick"] = sim.world.tick
		if not pet.has("pet_skill_cooldowns"): pet["pet_skill_cooldowns"] = {}
		if not pet.has("base_max_hp"): pet["base_max_hp"] = float(pet.get("max_hp", 20.0))


func _tick_pet_care_and_production(sim: Simulation) -> void:
	if sim.world.tick % CARE_INTERVAL_TICKS != 0:
		return
	for cid in sim.world.creatures:
		var pet: Dictionary = sim.world.creatures[cid]
		if not bool(pet.get("alive", true)) or not bool(pet.get("tamed", false)):
			continue
		var owner_id := str(pet.get("owner", ""))
		if owner_id.is_empty():
			continue
		var changed := false
		if not pet.has("pet_hunger"): pet["pet_hunger"] = 100.0
		if not pet.has("pet_happiness"): pet["pet_happiness"] = 100.0
		if not pet.has("pet_stamina"): pet["pet_stamina"] = 100.0
		if not pet.has("pet_products"): pet["pet_products"] = {}
		if not pet.has("pet_last_product_tick"): pet["pet_last_product_tick"] = sim.world.tick
		var hunger := maxf(0.0, float(pet.get("pet_hunger", 100.0)) - 1.5)
		var happiness := float(pet.get("pet_happiness", 100.0))
		if hunger < 25.0:
			happiness = maxf(0.0, happiness - 2.0)
		else:
			happiness = minf(100.0, happiness + 0.25)
		var stamina := minf(100.0, float(pet.get("pet_stamina", 100.0)) + 3.0)
		if not is_equal_approx(hunger, float(pet.get("pet_hunger", 100.0))): changed = true
		if not is_equal_approx(happiness, float(pet.get("pet_happiness", 100.0))): changed = true
		if not is_equal_approx(stamina, float(pet.get("pet_stamina", 100.0))): changed = true
		pet["pet_hunger"] = hunger
		pet["pet_happiness"] = happiness
		pet["pet_stamina"] = stamina

		if str(pet.get("role", "")) == "farm":
			var product_def: Dictionary = FARM_PRODUCTS.get(str(pet.get("type", "")), {})
			if not product_def.is_empty() and hunger >= float(product_def.get("hunger_min", 25.0)) and happiness >= 20.0:
				if sim.world.tick - int(pet.get("pet_last_product_tick", sim.world.tick)) >= FARM_PRODUCT_INTERVAL_TICKS:
					var products: Dictionary = pet.get("pet_products", {})
					var item_id := str(product_def.get("item", ""))
					var current := int(products.get(item_id, 0))
					if current < MAX_STORED_PRODUCTS_PER_PET:
						products[item_id] = mini(MAX_STORED_PRODUCTS_PER_PET, current + int(product_def.get("amount", 1)))
						pet["pet_products"] = products
						pet["pet_last_product_tick"] = sim.world.tick
						changed = true
		if changed:
			sim.emit_event({"type": Ids.EVT_CREATURE_SPAWNED, "creature": pet.duplicate(true)})

func _cmd_collect_products(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var cid := str(cmd.get("creature_id", ""))
	var pet := _owned_pet(sim, pid, cid)
	if pet.is_empty(): return Simulation.fail("not_your_pet")
	if str(pet.get("role", "")) != "farm": return Simulation.fail("farm_pet_only")
	var products: Dictionary = pet.get("pet_products", {})
	var collected: Dictionary = {}
	for item_id in products:
		var amount := int(products[item_id])
		if amount <= 0 or sim.data.get_def("items", str(item_id)).is_empty():
			continue
		InventoryOps.add(sim.world.players[pid]["inv"], str(item_id), amount)
		collected[str(item_id)] = amount
	if collected.is_empty(): return Simulation.fail("no_pet_products")
	pet["pet_products"] = {}
	var player: Dictionary = sim.world.players[pid]
	sim.emit_event({"type": Ids.EVT_INVENTORY, "player": pid, "inv": player["inv"].duplicate(true), "hotbar": player.get("hotbar", []).duplicate(true), "gained": collected, "to": pid})
	_emit_pet(sim, pid, cid, pet, "products_collected")
	return Simulation.ok()

func _guard_bonus(sim: Simulation, pid: String, player: Dictionary) -> float:
	var owner_pos: Vector3 = player.get("pos", Vector3.ZERO)
	var best_star := 0
	for cid in sim.world.creatures:
		var pet: Dictionary = sim.world.creatures[cid]
		if not bool(pet.get("alive", true)) or not bool(pet.get("tamed", false)): continue
		if str(pet.get("owner", "")) != pid or str(pet.get("role", "")) != "companion": continue
		if not (pet.get("expedition", {}) as Dictionary).is_empty(): continue
		if str(pet.get("pet_command", "follow")) != "follow": continue
		var pos: Vector3 = pet.get("pos", Vector3.ZERO)
		if Vector2(pos.x - owner_pos.x, pos.z - owner_pos.z).length() > 10.0: continue
		best_star = maxi(best_star, int(pet.get("pet_star", 0)))
	return float(best_star) * 0.75

func _owned_pet(sim: Simulation, pid: String, cid: String) -> Dictionary:
	if not sim.world.creatures.has(cid): return {}
	var pet: Dictionary = sim.world.creatures[cid]
	if not bool(pet.get("alive", true)) or not bool(pet.get("tamed", false)): return {}
	if not (pet.get("expedition", {}) as Dictionary).is_empty(): return {}
	if str(pet.get("owner", "")) != pid: return {}
	return pet


func _cmd_capture(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var cid := str(cmd.get("creature_id", ""))
	if not sim.world.creatures.has(cid): return Simulation.fail("no_such_creature")
	var creature: Dictionary = sim.world.creatures[cid]
	if not bool(creature.get("alive", true)): return Simulation.fail("creature_dead")
	if bool(creature.get("tamed", false)): return Simulation.fail("already_tamed")
	if not bool(creature.get("tame_ready", false)) or float(creature.get("tame_progress", 0.0)) < 1.0: return Simulation.fail("not_ready_to_capture")
	var def := sim.data.get_def("creatures", str(creature.get("type", "")))
	if not bool(def.get("tameable", false)): return Simulation.fail("not_tameable")
	var player: Dictionary = sim.world.players[pid]
	var ppos: Vector3 = player.get("pos", Vector3.ZERO)
	var cpos: Vector3 = creature.get("pos", Vector3.ZERO)
	if Vector2(ppos.x - cpos.x, ppos.z - cpos.z).length() > Rules.INTERACT_REACH: return Simulation.fail("too_far")
	var role := str(def.get("taming", {}).get("role", "companion"))
	var capture_item := "saddle" if role == "mount" else ("petui_collar" if role == "farm" else "petui_snare")
	# The saddle remains reusable equipment for VehicleSystem; snares/collars are consumed.
	if role == "mount":
		if InventoryOps.count(player["inv"], capture_item) < 1: return Simulation.fail("need_capture_tool")
	elif not InventoryOps.remove(player["inv"], capture_item, 1):
		return Simulation.fail("need_capture_tool")
	creature["tamed"] = true
	creature["tame_ready"] = false
	creature["stunned"] = false
	creature["hp"] = float(creature.get("max_hp", 10.0))
	creature["owner"] = pid
	creature["role"] = role
	creature["pet_command"] = "follow"
	creature["pet_level"] = int(creature.get("pet_level", 1))
	creature["pet_xp"] = int(creature.get("pet_xp", 0))
	creature["pet_star"] = int(creature.get("pet_star", 0))
	creature["pet_bond"] = int(creature.get("pet_bond", 0))
	creature["pet_name"] = str(creature.get("pet_name", ""))
	creature["base_max_hp"] = float(creature.get("max_hp", 10.0))
	creature["pet_skill_cooldowns"] = creature.get("pet_skill_cooldowns", {})
	var tamed: Dictionary = player.get("tamed", {})
	var creature_type := str(creature.get("type", ""))
	tamed[creature_type] = int(tamed.get(creature_type, 0)) + 1
	player["tamed"] = tamed
	player["xp"] = int(player.get("xp", 0)) + 10
	SkillSystem.add_xp(player, "taming", 10)
	sim.emit_event({"type": Ids.EVT_CREATURE_TAMED, "creature": cid, "owner": pid, "role": role, "pet_command": "follow"})
	sim.emit_event({"type": Ids.EVT_CREATURE_SPAWNED, "creature": creature.duplicate(true)})
	_emit_action(sim, pid, "captured")
	_emit_inventory(sim, pid, player)
	return Simulation.ok()

func _cmd_feed(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var cid := str(cmd.get("creature_id", ""))
	var pet := _owned_pet(sim, pid, cid)
	if pet.is_empty(): return Simulation.fail("not_your_pet")
	var item_id := str(cmd.get("item_id", ""))
	var item := sim.data.get_def("items", item_id)
	if item.is_empty(): return Simulation.fail("unknown_item")
	var cdef := sim.data.get_def("creatures", str(pet.get("type", "")))
	var preferred: Array = cdef.get("taming", {}).get("foods", [])
	if str(item.get("category", "")) != "food" and not preferred.has(item_id): return Simulation.fail("wrong_pet_food")
	var player: Dictionary = sim.world.players[pid]
	if not InventoryOps.remove(player["inv"], item_id, 1): return Simulation.fail("missing_item")
	var max_hp := float(pet.get("max_hp", 20.0))
	var heal := maxf(8.0, float(item.get("heal", 0.0)) + float(item.get("food", 0.0)) * 0.5)
	pet["hp"] = minf(max_hp, float(pet.get("hp", max_hp)) + heal)
	pet["pet_bond"] = mini(100, int(pet.get("pet_bond", 0)) + (15 if preferred.size() > 0 and item_id == str(preferred[0]) else 8))
	pet["pet_hunger"] = minf(100.0, float(pet.get("pet_hunger", 50.0)) + maxf(20.0, float(item.get("food", 0.0)) * 2.0 + 25.0))
	pet["pet_happiness"] = minf(100.0, float(pet.get("pet_happiness", 50.0)) + 8.0)
	pet["pet_xp"] = int(pet.get("pet_xp", 0)) + 8
	_update_level(sim, cid, pet, pid)
	_emit_pet(sim, pid, cid, pet, "fed")
	_emit_inventory(sim, pid, player)
	return Simulation.ok()

func _cmd_merge(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var target_id := str(cmd.get("target_id", ""))
	var sacrifice_id := str(cmd.get("sacrifice_id", ""))
	if target_id == sacrifice_id or target_id.is_empty() or sacrifice_id.is_empty(): return Simulation.fail("bad_merge_pair")
	var target := _owned_pet(sim, pid, target_id)
	var sacrifice := _owned_pet(sim, pid, sacrifice_id)
	if target.is_empty() or sacrifice.is_empty(): return Simulation.fail("not_your_pet")
	if str(target.get("type", "")) != str(sacrifice.get("type", "")): return Simulation.fail("different_pet_species")
	if str(target.get("role", "")) != str(sacrifice.get("role", "")): return Simulation.fail("different_pet_role")
	if int(target.get("pet_star", 0)) != int(sacrifice.get("pet_star", 0)): return Simulation.fail("different_pet_stars")
	if int(target.get("pet_star", 0)) >= MAX_STARS: return Simulation.fail("pet_max_stars")
	if str(target.get("mounted_by", "")) != "" or str(sacrifice.get("mounted_by", "")) != "": return Simulation.fail("pet_is_mounted")
	var new_star := int(target.get("pet_star", 0)) + 1
	target["pet_star"] = new_star
	target["pet_xp"] = int(target.get("pet_xp", 0)) + int(sacrifice.get("pet_xp", 0)) / 4
	_recalculate_pet_hp(sim, target, true)
	_update_level(sim, target_id, target, pid)
	sim.world.creatures.erase(sacrifice_id)
	# Reuse the existing creature upsert event so every client receives the full authoritative pet record.
	sim.emit_event({"type": Ids.EVT_CREATURE_SPAWNED, "creature": target.duplicate(true)})
	# This is a despawn (fusion material consumed), not a kill: no loot or XP is awarded.
	sim.emit_event({"type": Ids.EVT_CREATURE_DIED, "creature": sacrifice_id, "petui_consumed": true})
	_emit_action(sim, pid, "merged")
	return Simulation.ok()

func _cmd_release(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var cid := str(cmd.get("creature_id", ""))
	var pet := _owned_pet(sim, pid, cid)
	if pet.is_empty(): return Simulation.fail("not_your_pet")
	if str(pet.get("mounted_by", "")) != "" or str(sim.world.players[pid].get("mount_id", "")) == cid:
		return Simulation.fail("pet_is_mounted")
	sim.world.creatures.erase(cid)
	# Releasing hides the old local creature view without granting a kill reward.
	sim.emit_event({"type": Ids.EVT_CREATURE_DIED, "creature": cid, "petui_released": true})
	_emit_action(sim, pid, "released")
	return Simulation.ok()

func _cmd_rename(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var cid := str(cmd.get("creature_id", ""))
	var pet := _owned_pet(sim, pid, cid)
	if pet.is_empty(): return Simulation.fail("not_your_pet")
	var new_name := str(cmd.get("name", "")).strip_edges()
	if new_name.length() < 2 or new_name.length() > 18 or new_name.contains("\n") or new_name.contains("\r"):
		return Simulation.fail("bad_pet_name")
	pet["pet_name"] = new_name
	_emit_pet(sim, pid, cid, pet, "renamed")
	return Simulation.ok()

func _cmd_skill(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var cid := str(cmd.get("creature_id", ""))
	var pet := _owned_pet(sim, pid, cid)
	if pet.is_empty(): return Simulation.fail("not_your_pet")
	if str(pet.get("role", "")) != "companion": return Simulation.fail("companion_only")
	var skill_id := str(cmd.get("skill_id", "pounce"))
	var star := int(pet.get("pet_star", 0))
	var required_star := 1 if skill_id == "pounce" else (2 if skill_id == "mend" else 99)
	if star < required_star: return Simulation.fail("pet_skill_locked")
	var cooldowns: Dictionary = pet.get("pet_skill_cooldowns", {})
	var cooldown_ticks := 8 * Simulation.TICK_RATE if skill_id == "pounce" else 30 * Simulation.TICK_RATE
	if sim.world.tick < int(cooldowns.get(skill_id, 0)): return Simulation.fail("cooldown")
	var player: Dictionary = sim.world.players[pid]
	var pet_pos: Vector3 = pet.get("pos", Vector3.ZERO)
	var owner_pos: Vector3 = player.get("pos", Vector3.ZERO)
	if Vector2(pet_pos.x - owner_pos.x, pet_pos.z - owner_pos.z).length() > 20.0: return Simulation.fail("pet_too_far")
	if skill_id == "pounce":
		var target_id := str(cmd.get("target_id", ""))
		if target_id.is_empty(): target_id = _nearest_hostile(sim, pet_pos, owner_pos)
		if target_id.is_empty() or not sim.world.creatures.has(target_id): return Simulation.fail("no_hostile_target")
		var target: Dictionary = sim.world.creatures[target_id]
		if not bool(target.get("alive", true)) or bool(target.get("tamed", false)): return Simulation.fail("invalid_target")
		var target_def := sim.data.get_def("creatures", str(target.get("type", "")))
		if str(target_def.get("behavior", "")) != "hostile" and not bool(target.get("provoked", false)): return Simulation.fail("invalid_target")
		var target_pos: Vector3 = target.get("pos", Vector3.ZERO)
		if Vector2(target_pos.x - pet_pos.x, target_pos.z - pet_pos.z).length() > 8.0: return Simulation.fail("target_too_far")
		var pet_def := sim.data.get_def("creatures", str(pet.get("type", "")))
		var level := int(pet.get("pet_level", 1))
		var damage := maxf(3.0, float(pet_def.get("damage", 4.0))) * (1.0 + 0.12 * float(level - 1)) * (1.0 + 0.10 * float(star)) * 1.5
		CombatSystem.deal_damage(sim, pid, target_id, damage, false, false)
	else:
		var heal := float(player.get("max_hp", Rules.PLAYER_MAX_HP)) * (0.12 + 0.02 * float(star))
		player["hp"] = minf(float(player.get("max_hp", Rules.PLAYER_MAX_HP)), float(player.get("hp", 0.0)) + heal)
		sim.emit_event({"type": Ids.EVT_VITALS, "player": pid, "hp": player["hp"], "food": player["food"], "water": player["water"], "to": pid})
	cooldowns[skill_id] = sim.world.tick + cooldown_ticks
	pet["pet_skill_cooldowns"] = cooldowns
	_emit_pet(sim, pid, cid, pet, "skill")
	return Simulation.ok()

func _nearest_hostile(sim: Simulation, pet_pos: Vector3, owner_pos: Vector3) -> String:
	var best := ""
	var best_distance := 8.0
	for cid in sim.world.creatures:
		var target: Dictionary = sim.world.creatures[cid]
		if not bool(target.get("alive", true)) or bool(target.get("tamed", false)): continue
		var def := sim.data.get_def("creatures", str(target.get("type", "")))
		if str(def.get("behavior", "")) != "hostile" and not bool(target.get("provoked", false)): continue
		var pos: Vector3 = target.get("pos", Vector3.ZERO)
		if Vector2(pos.x - owner_pos.x, pos.z - owner_pos.z).length() > 20.0: continue
		var d := Vector2(pos.x - pet_pos.x, pos.z - pet_pos.z).length()
		if d < best_distance:
			best_distance = d
			best = str(cid)
	return best

func _update_level(sim: Simulation, cid: String, pet: Dictionary, pid: String) -> void:
	var cfg := sim.data.get_def("progression", "pets")
	var per_level := maxi(1, int(cfg.get("xp_per_level", 40)))
	var max_level := maxi(1, int(cfg.get("max_level", 10)))
	var old_level := int(pet.get("pet_level", 1))
	var new_level := mini(max_level, 1 + int(pet.get("pet_xp", 0)) / per_level)
	if new_level > old_level:
		pet["pet_level"] = new_level
		_recalculate_pet_hp(sim, pet, true)
		sim.emit_event({"type": Ids.EVT_PET_LEVEL, "creature": cid, "level": new_level, "max_hp": pet["max_hp"], "owner": pid})

func _recalculate_pet_hp(sim: Simulation, pet: Dictionary, restore_full: bool) -> void:
	var cfg := sim.data.get_def("progression", "pets")
	var base_hp := float(pet.get("base_max_hp", pet.get("max_hp", 20.0)))
	pet["base_max_hp"] = base_hp
	var level := int(pet.get("pet_level", 1))
	var star := int(pet.get("pet_star", 0))
	var max_hp := base_hp * (1.0 + float(cfg.get("hp_per_level", 0.1)) * float(level - 1)) * (1.0 + 0.12 * float(star)) * PetEvolutionSystem.hp_mult(sim, pet)
	pet["max_hp"] = roundf(max_hp)
	pet["hp"] = float(pet["max_hp"]) if restore_full else minf(float(pet.get("hp", max_hp)), float(pet["max_hp"]))

func _emit_pet(sim: Simulation, pid: String, cid: String, pet: Dictionary, action: String) -> void:
	sim.emit_event({"type": Ids.EVT_CREATURE_SPAWNED, "creature": pet.duplicate(true)})
	_emit_action(sim, pid, action)

func _emit_action(sim: Simulation, pid: String, action: String) -> void:
	sim.emit_event({"type": "petui_updated", "player": pid, "player_fields": {"petui_last_action": action}, "to": pid})

func _emit_inventory(sim: Simulation, pid: String, player: Dictionary) -> void:
	sim.emit_event({"type": Ids.EVT_INVENTORY, "player": pid, "inv": player["inv"].duplicate(true), "hotbar": player.get("hotbar", []).duplicate(true), "to": pid})

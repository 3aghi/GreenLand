# STATUS: DONE
extends RefCounted
## Pet stable management: feeding, renaming, star fusion, companion skills and mount load bonus.

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "pet management data loads")
	var sim := Simulation.new(data)
	sim.add_player("pet_owner", "Pet Owner")
	var player: Dictionary = sim.world.players["pet_owner"]
	player["inv"] = {"raw_meat": 3, "coin": 20, "wheat": 1, "petui_collar": 1, "petui_snare": 1, "saddle": 1}
	player["pos"] = Vector3.ZERO
	var pet_a := _pet("pet_a", "grey_wolf", "companion", Vector3(1, 0, 0))
	var pet_b := _pet("pet_b", "grey_wolf", "companion", Vector3(1.5, 0, 0))
	sim.world.creatures["pet_a"] = pet_a
	sim.world.creatures["pet_b"] = pet_b
	# Official-style capture flow: favourite food makes a farm creature ready, then its role tool captures it.
	var chicken := {"id": "wild_chicken", "type": "chicken", "pos": Vector3(1, 0, 0), "hp": 6.0, "max_hp": 6.0, "alive": true, "tamed": false, "owner": "", "tame_progress": 0.0, "stunned": false}
	sim.world.creatures["wild_chicken"] = chicken
	var fed_wheat := sim.submit("pet_owner", {"type": Ids.CMD_TAME_FEED, "creature_id": "wild_chicken", "item_id": "wheat"})
	t.check(bool(fed_wheat.get("ok", false)), "favourite food fills tame progress")
	t.check(bool(chicken.get("tame_ready", false)) and not bool(chicken.get("tamed", false)), "food alone makes animal capture-ready but does not capture it")
	var captured_chicken := sim.submit("pet_owner", {"type": "petui_capture", "creature_id": "wild_chicken"})
	t.check(bool(captured_chicken.get("ok", false)), "farm animal is captured with a collar")
	t.eq(str(chicken.get("role", "")), "farm", "collar assigns farm role")
	# Farm-pet care decays over time and a cared-for chicken stores eggs for manual collection.
	chicken["pet_hunger"] = 100.0
	chicken["pet_happiness"] = 100.0
	chicken["pet_last_product_tick"] = 0
	chicken["pet_products"] = {}
	sim.world.tick = 5999
	sim.step()
	t.check(float(chicken.get("pet_hunger", 100.0)) < 100.0, "pet hunger decreases with simulation time")
	t.eq(int(chicken.get("pet_products", {}).get("egg", 0)), 1, "healthy farm chicken stores an egg after its production interval")
	var eggs_before := int(player["inv"].get("egg", 0))
	var collected_eggs := sim.submit("pet_owner", {"type": "petui_collect_products", "creature_id": "wild_chicken"})
	t.check(bool(collected_eggs.get("ok", false)), "owner can collect farm pet products")
	t.eq(int(player["inv"].get("egg", 0)), eggs_before + 1, "collected egg is transferred to player inventory")
	t.check((chicken.get("pet_products", {}) as Dictionary).is_empty(), "collected products are cleared from pet storage")
	# Feed and bond.
	pet_a["hp"] = 10.0
	var fed := sim.submit("pet_owner", {"type": "petui_feed", "creature_id": "pet_a", "item_id": "raw_meat"})
	t.check(bool(fed.get("ok", false)), "owned companion accepts food")
	t.check(float(pet_a["hp"]) > 10.0, "feeding restores pet health")
	t.eq(int(pet_a["pet_xp"]), 8, "feeding grants pet experience")
	t.eq(int(player["inv"].get("raw_meat", 0)), 2, "feeding consumes exactly one item")
	# Rename validation.
	var renamed := sim.submit("pet_owner", {"type": "petui_rename", "creature_id": "pet_a", "name": "Luna"})
	t.check(bool(renamed.get("ok", false)), "owner can rename pet")
	t.eq(str(pet_a["pet_name"]), "Luna", "pet name is stored")
	var bad_name := sim.submit("pet_owner", {"type": "petui_rename", "creature_id": "pet_a", "name": "x"})
	t.eq(str(bad_name.get("error", "")), "bad_pet_name", "short pet names are rejected")
	var wild_wolf := {"id": "wild_wolf", "type": "grey_wolf", "pos": Vector3(1, 0, 0), "hp": 45.0, "max_hp": 45.0, "alive": true, "tamed": false, "owner": "", "tame_progress": 1.0, "tame_ready": true, "stunned": true}
	sim.world.creatures["wild_wolf"] = wild_wolf
	InventoryOps.remove(player["inv"], "petui_snare", 1)
	var no_snare := sim.submit("pet_owner", {"type": "petui_capture", "creature_id": "wild_wolf"})
	t.eq(str(no_snare.get("error", "")), "need_capture_tool", "companion capture requires a snare")
	InventoryOps.add(player["inv"], "petui_snare", 1)
	var captured_wolf := sim.submit("pet_owner", {"type": "petui_capture", "creature_id": "wild_wolf"})
	t.check(bool(captured_wolf.get("ok", false)), "companion is captured with a snare")
	t.eq(str(wild_wolf.get("role", "")), "companion", "snare assigns companion role")
	# Fusion requires matching species, role and star rank; it consumes only the second pet.
	var merged := sim.submit("pet_owner", {"type": "petui_merge", "target_id": "pet_a", "sacrifice_id": "pet_b"})
	t.check(bool(merged.get("ok", false)), "matching pets merge")
	t.eq(int(pet_a["pet_star"]), 1, "merge adds one star")
	t.check(not sim.world.creatures.has("pet_b"), "fusion material is removed")
	t.check(float(pet_a["max_hp"]) > 45.0, "star improves pet maximum health")
	# Active companion skill: pounce damages a nearby hostile target; cooldown is enforced.
	var enemy := {"id": "enemy", "type": "night_slime", "pos": Vector3(2, 0, 0), "hp": 100.0, "max_hp": 100.0, "alive": true, "tamed": false, "provoked": false}
	sim.world.creatures["enemy"] = enemy
	var pounce := sim.submit("pet_owner", {"type": "petui_skill", "creature_id": "pet_a", "skill_id": "pounce", "target_id": "enemy"})
	t.check(bool(pounce.get("ok", false)), "one-star companion can pounce")
	t.check(float(enemy["hp"]) < 100.0, "pounce deals damage")
	var pounce_again := sim.submit("pet_owner", {"type": "petui_skill", "creature_id": "pet_a", "skill_id": "pounce", "target_id": "enemy"})
	t.eq(str(pounce_again.get("error", "")), "cooldown", "pet skill cooldown is authoritative")
	# Two-star Mend restores the owner.
	pet_a["pet_star"] = 2
	player["hp"] = 20.0
	var mend := sim.submit("pet_owner", {"type": "petui_skill", "creature_id": "pet_a", "skill_id": "mend"})
	t.check(bool(mend.get("ok", false)), "two-star companion can mend owner")
	t.check(float(player["hp"]) > 20.0, "mend heals owner")
	# Mount capture uses the existing saddle item.
	var wild_horse := {"id": "wild_horse", "type": "brown_horse", "pos": Vector3(1, 0, 0), "hp": 55.0, "max_hp": 55.0, "alive": true, "tamed": false, "owner": "", "tame_progress": 1.0, "tame_ready": true, "stunned": true}
	sim.world.creatures["wild_horse"] = wild_horse
	var captured_horse := sim.submit("pet_owner", {"type": "petui_capture", "creature_id": "wild_horse"})
	t.check(bool(captured_horse.get("ok", false)), "mount is captured with a saddle")
	t.eq(str(wild_horse.get("role", "")), "mount", "saddle assigns mount role")
	t.eq(int(player["inv"].get("saddle", 0)), 1, "saddle remains reusable for riding")
	var ride := sim.submit("pet_owner", {"type": Ids.CMD_MOUNT, "creature_id": "wild_horse"})
	t.check(bool(ride.get("ok", false)), "captured mount can be ridden with the same saddle")
	sim.submit("pet_owner", {"type": Ids.CMD_DISMOUNT})
	# Mount load bonus contributes to the real encumbrance capacity calculation.
	var horse := _pet("horse", "brown_horse", "mount", Vector3(1, 0, 0))
	horse["mounted_by"] = "pet_owner"
	sim.world.creatures["horse"] = horse
	player["mount_id"] = "horse"
	var before := Encumbrance.capacity(data, player)
	sim.step()
	var after := Encumbrance.capacity(data, player)
	t.check(after >= before + 27.0, "mounted horse adds carry capacity")
	t.check(float(player.get("petui_defense_bonus", 0.0)) >= 1.4, "nearby follow companion grants a guard bonus")
	var hp_before_guard := float(player["hp"])
	var attacker := {"next_attack_tick": 0}
	CreatureAISystem.new()._attack_player(sim, "guard_test", attacker, data.get_def("creatures", "night_slime"), "pet_owner", player)
	var guarded_damage := hp_before_guard - float(player["hp"])
	t.check(guarded_damage < 4.0 and guarded_damage >= 1.0, "companion guard reduces incoming creature damage")
	# The host enforces the same encumbrance multiplier as client prediction.
	var movement_sim := Simulation.new(data)
	movement_sim.add_player("heavy", "Heavy")
	var heavy_player: Dictionary = movement_sim.world.players["heavy"]
	heavy_player["pos"] = Vector3(0.0, TerrainSampler.height_at(movement_sim.world.world_seed, 0.0, 0.0), 0.0)
	heavy_player["inv"] = {"stone": 200}
	var target_pos := Vector3(1.75, TerrainSampler.height_at(movement_sim.world.world_seed, 1.75, 0.0), 0.0)
	var overloaded_move := movement_sim.submit("heavy", {"type": Ids.CMD_MOVE, "pos": target_pos, "yaw": 0.0})
	t.eq(str(overloaded_move.get("error", "")), "too_fast", "host slows an overloaded player")
	heavy_player["petui_mount_capacity_bonus"] = 150.0
	var mounted_capacity_move := movement_sim.submit("heavy", {"type": Ids.CMD_MOVE, "pos": target_pos, "yaw": 0.0})
	t.check(bool(mounted_capacity_move.get("ok", false)), "mount cargo bonus restores movement allowance")
	# Releasing removes the creature without awarding a kill.
	var released := sim.submit("pet_owner", {"type": "petui_release", "creature_id": "pet_a"})
	t.check(bool(released.get("ok", false)), "owner can release an unmounted pet")
	t.check(not sim.world.creatures.has("pet_a"), "released pet is removed from world state")

func _pet(id: String, type_id: String, role: String, pos: Vector3) -> Dictionary:
	return {
		"id": id,
		"type": type_id,
		"pos": pos,
		"hp": 45.0,
		"max_hp": 45.0,
		"base_max_hp": 45.0,
		"alive": true,
		"tamed": true,
		"owner": "pet_owner",
		"role": role,
		"pet_command": "follow",
		"pet_level": 1,
		"pet_xp": 0,
		"pet_star": 0,
		"pet_name": "",
		"pet_skill_cooldowns": {}
	}

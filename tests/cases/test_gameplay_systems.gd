extends RefCounted
## Farming, abilities, beacons, pvp, pets and encumbrance (handoff 008 systems).

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "systems data loads")
	var sim := Simulation.new(data)
	sim.add_player("a", "Alice")
	var p: Dictionary = sim.world.players["a"]
	p["inv"] = {"soil": 6, "plank": 2, "wheat_seed": 3, "coin": 50}
	p["level"] = 10
	# --- farming
	var place := sim.submit("a", {"type": Ids.CMD_PLACE_STRUCTURE, "building_id": "crop_field", "pos": p["pos"] + Vector3(4, 0, 0), "yaw": 0.0})
	t.check(bool(place.get("ok", false)), "crop field can be placed: %s" % str(place))
	var field_id := ""
	for sid in sim.world.structures:
		if str(sim.world.structures[sid].get("building_id", "")) == "crop_field": field_id = str(sid)
	p["pos"] = sim.world.structures[field_id]["pos"] + Vector3(1.5, 0, 0)
	var plant := sim.submit("a", {"type": Ids.CMD_INTERACT, "structure_id": field_id})
	t.check(bool(plant.get("ok", false)), "interact plants seeds")
	t.eq(int(p["inv"].get("wheat_seed", 0)), 0, "three seeds used (plots 4, seeds 3)")
	var early := sim.submit("a", {"type": Ids.CMD_INTERACT, "structure_id": field_id})
	t.eq(str(early.get("error", "")), "nothing_to_do", "nothing to harvest or plant yet")
	for i in 90 * Simulation.TICK_RATE + 40: sim.step()
	var harvest := sim.submit("a", {"type": Ids.CMD_INTERACT, "structure_id": field_id})
	t.check(bool(harvest.get("ok", false)), "ripe wheat harvests")
	t.check(int(p["inv"].get("wheat", 0)) >= 9, "three plots yield at least 9 wheat")
	t.check(int(p.get("harvested", {}).get("wheat", 0)) >= 9, "harvest counted for quests")
	# --- abilities
	p["equip"] = {"weapon": "wooden_spear"}
	var boar_id := "test_boar"
	sim.world.creatures[boar_id] = {"id": boar_id, "type": "tusk_boar", "pos": p["pos"] + Vector3(1.5, 0, 0), "hp": 500.0, "max_hp": 500.0, "alive": true, "owner": ""}
	var hit := sim.submit("a", {"type": Ids.CMD_USE_ABILITY, "ability_id": "power_strike", "target_id": boar_id})
	t.check(bool(hit.get("ok", false)), "power strike hits")
	t.check(float(sim.world.creatures[boar_id]["hp"]) < 500.0, "power strike deals damage")
	var again := sim.submit("a", {"type": Ids.CMD_USE_ABILITY, "ability_id": "power_strike", "target_id": boar_id})
	t.eq(str(again.get("error", "")), "cooldown", "ability cooldown enforced")
	p["level"] = 1
	var locked := sim.submit("a", {"type": Ids.CMD_USE_ABILITY, "ability_id": "whirlwind"})
	t.eq(str(locked.get("error", "")), "ability_locked", "level gate enforced")
	p["level"] = 25
	var cry := sim.submit("a", {"type": Ids.CMD_USE_ABILITY, "ability_id": "battle_cry"})
	t.check(bool(cry.get("ok", false)) and StatusEffectSystem.has(p, "strength"), "battle cry grants strength")
	# --- beacons
	for i in 3: sim.step()
	var beacon_count := 0
	var beacon_id := ""
	for sid in sim.world.structures:
		if str(sim.world.structures[sid].get("building_id", "")) == "beacon" and str(sim.world.structures[sid].get("landmark", "")) == "":
			beacon_count += 1
			beacon_id = str(sid)
	t.eq(beacon_count, 8, "eight world beacons are seeded")
	p["pos"] = sim.world.structures[beacon_id]["pos"] + Vector3(1, 0, 0)
	for i in Simulation.TICK_RATE + 1: sim.step()
	t.check((p.get("beacons", []) as Array).has(beacon_id), "walking near a beacon discovers it")
	var other_id := ""
	for sid in sim.world.structures:
		if str(sim.world.structures[sid].get("building_id", "")) == "beacon" and str(sim.world.structures[sid].get("landmark", "")) == "" and str(sid) != beacon_id: other_id = str(sid)
	var no_know := sim.submit("a", {"type": Ids.CMD_BEACON_TRAVEL, "structure_id": other_id})
	t.eq(str(no_know.get("error", "")), "beacon_unknown", "undiscovered beacon cannot be used")
	p["beacons"].append(other_id)
	var coins_before_travel := int(p["inv"].get("coin", 0))
	var travel := sim.submit("a", {"type": Ids.CMD_BEACON_TRAVEL, "structure_id": other_id})
	t.check(bool(travel.get("ok", false)), "travel to discovered beacon works: %s" % str(travel))
	t.check(int(p["inv"].get("coin", 0)) < coins_before_travel, "travel costs coins")
	# --- pvp
	sim.add_player("b", "Bob")
	var q: Dictionary = sim.world.players["b"]
	p["pos"] = Vector3.ZERO
	q["pos"] = Vector3(1, 0, 0)
	var peace := sim.submit("a", {"type": Ids.CMD_ATTACK_PLAYER, "target_player": "b"})
	t.eq(str(peace.get("error", "")), "peace", "peace players cannot be hit")
	var shield := sim.submit("b", {"type": Ids.CMD_SET_PVP, "enabled": true})
	t.eq(str(shield.get("error", "")), "pvp_locked", "low level players are shielded from chaos mode")
	q["level"] = 10
	sim.submit("b", {"type": Ids.CMD_SET_PVP, "enabled": true})
	t.check(not bool(q.get("pvp", false)), "war mode takes time to arm (still peace right after pressing)")
	sim.world.tick += 400
	for i in 10: sim.step()
	t.check(bool(q.get("pvp", false)), "after 15 s the player is in war mode")
	p["level"] = 10   # ProgressionSystem recomputes level from xp each tick, so set it right before use
	p["attack_next_tick"] = 0
	var pvp := sim.submit("a", {"type": Ids.CMD_ATTACK_PLAYER, "target_player": "b"})
	t.check(bool(pvp.get("ok", false)) and float(q["hp"]) < Rules.max_hp(10), "a peace player can hit a war player (self defence): %s hp=%s" % [str(pvp), str(q["hp"])])
	# --- encumbrance
	var light := Encumbrance.speed_mult(data, {"inv": {"wood": 5}, "level": 1})
	var heavy := Encumbrance.speed_mult(data, {"inv": {"stone": 400}, "level": 1})
	t.eq(light, 1.0, "light load does not slow")
	t.check(heavy < 1.0 and heavy >= 0.5, "heavy load slows but not below the minimum")

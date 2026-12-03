extends RefCounted
## Player-vs-player rules: both must be in chaos, no sniping from a sanctuary, ammo/stamina are spent, no kill farming.

func _duel() -> Simulation:
	var data := GameData.new()
	data.load_all()
	var sim := Simulation.new(data)
	sim.add_player("a", "A")
	sim.add_player("b", "B")
	sim.step()
	sim.world.flags["npcs"] = {}
	sim.world.structures.clear()
	for id in ["a", "b"]:
		var p: Dictionary = sim.world.players[id]
		p["pvp"] = true
		p["level"] = 20
		p["hp"] = 500.0
		p["max_hp"] = 500.0
		p["pos"] = Vector3(100 + (1.0 if id == "b" else 0.0), 0, 100)
	return sim

func run(t: TestCtx) -> void:
	run_war_mode(t)
	run_loot_rules(t)
	var sim := _duel()
	var a: Dictionary = sim.world.players["a"]
	var b: Dictionary = sim.world.players["b"]
	var atk := {"type": Ids.CMD_ATTACK_PLAYER, "target_player": "b"}
	t.check(bool(sim.submit("a", atk).get("ok", false)), "a chaos player can hit another chaos player")
	t.check(float(b["hp"]) < 500.0, "damage landed")
	# other map
	sim.world.tick += 1000
	b["map_id"] = 2
	t.eq(str(sim.submit("a", atk).get("error", "")), "wrong_map", "no hitting across maps")
	b["map_id"] = 1
	# sniping out of a sanctuary: put a beacon next to the attacker only
	sim.world.tick += 1000
	sim.world.structures["bk"] = {"id": "bk", "building_id": "beacon", "type": "beacon", "owner": "a", "pos": Vector3(100 - 12, 0, 100), "yaw": 0.0}
	b["pos"] = Vector3(100 + 5.0, 0, 100)           # 17 m from the beacon (inside 18)? keep b outside: move further
	b["pos"] = Vector3(100 + 8.0, 0, 100)           # 20 m from the beacon: outside the sanctuary
	a["pos"] = Vector3(100, 0, 100)                 # 12 m from the beacon: inside
	a["equip"] = {"weapon": "stone_spear"} if sim.data.has_def("items", "stone_spear") else a.get("equip", {})
	t.check(PvpSystem.is_in_safe_zone(sim, a["pos"]), "attacker stands in the sanctuary")
	t.eq(str(sim.submit("a", atk).get("error", "")), "safe_zone", "no attacking out of a sanctuary")
	sim.world.structures.clear()
	# kill farming: second kill of the same victim within the window gives no XP
	sim.world.tick += 1000
	a["pos"] = Vector3(100, 0, 100)
	b["pos"] = Vector3(101, 0, 100)
	b["hp"] = 1.0
	var xp0 := int(a.get("xp", 0))
	sim.submit("a", atk)
	var gain1 := int(a.get("xp", 0)) - xp0
	t.check(gain1 > 0, "first kill rewards xp (%d)" % gain1)
	sim.world.tick += 1000
	b["hp"] = 1.0
	b["pos"] = Vector3(101, 0, 100)
	var xp1 := int(a.get("xp", 0))
	sim.submit("a", atk)
	t.eq(int(a.get("xp", 0)), xp1, "farming the same victim again gives nothing")

func run_war_mode(t: TestCtx) -> void:
	var sim := _duel()
	var a: Dictionary = sim.world.players["a"]
	var b: Dictionary = sim.world.players["b"]
	a["pvp"] = false
	b["pvp"] = false
	var atk_a := {"type": Ids.CMD_ATTACK_PLAYER, "target_player": "b"}
	var atk_b := {"type": Ids.CMD_ATTACK_PLAYER, "target_player": "a"}
	t.eq(str(sim.submit("a", atk_a).get("error", "")), "peace", "two peace players cannot hurt each other")
	# b starts arming: a (nearby) is warned, b is still peace
	sim.drain_events()
	var r := sim.submit("b", {"type": Ids.CMD_SET_PVP, "enabled": true})
	t.check(bool(r.get("ok", false)) and not bool(b.get("pvp", false)), "arming starts, not chaos yet")
	var warned := false
	for ev in sim.drain_events():
		if str(ev.get("type", "")) == "toast" and str(ev.get("to", "")) == "a" and str(ev.get("text", "")) == "toast.pvp_arming_near": warned = true
	t.check(warned, "a nearby player is warned that someone is going to war mode")
	t.eq(str(sim.submit("a", atk_a).get("error", "")), "peace", "still peace during the countdown")
	sim.world.tick += 100
	sim.step()
	t.check(not bool(b.get("pvp", false)), "10 s later he is still arming")
	# cancel, then arm again and wait it out
	sim.submit("b", {"type": Ids.CMD_SET_PVP, "enabled": false})
	t.eq(int(b.get("pvp_arm_tick", 0)), 0, "pressing again cancels the countdown")
	sim.submit("b", {"type": Ids.CMD_SET_PVP, "enabled": true})
	sim.world.tick += 400
	for i in 10: sim.step()
	t.check(bool(b.get("pvp", false)), "after 15 s he is in war mode")
	sim.world.tick += 1000
	a["attack_next_tick"] = 0
	t.check(bool(sim.submit("a", atk_a).get("ok", false)), "a peace player may defend himself against a war player")
	# a war player can hit someone who stayed in peace
	a["pvp"] = false
	b["attack_next_tick"] = 0
	sim.world.tick += 1000
	t.check(bool(sim.submit("b", atk_b).get("ok", false)), "a war player can hit a peace player")

func run_loot_rules(t: TestCtx) -> void:
	var sim := _duel()
	var a: Dictionary = sim.world.players["a"]
	var b: Dictionary = sim.world.players["b"]
	b["inv"] = {"wood": 30, "iron_ingot": 4, "kit_airship": 1, "saddle": 1, "coin": 100}
	b["equip"] = {"chest": "iron_chestplate"} if sim.data.has_def("items", "iron_chestplate") else {}
	b["hp"] = 1.0
	b["last_attacker"] = "a"
	b["last_attacked_tick"] = sim.world.tick
	b["hp"] = 0.0
	for i in 12: sim.step()
	var bags: Dictionary = sim.world.flags.get(SurvivalSystem.DEATH_BAGS_KEY, {})
	t.check(bags.size() == 1, "a death bag exists")
	var bag: Dictionary = bags.values()[0]
	t.eq(str(bag.get("killer", "")), "a", "the killer is recorded on the bag")
	t.check(bag["inv"].has("wood") and bag["inv"].has("iron_ingot"), "the whole backpack is in the bag")
	t.check(not bag["inv"].has("kit_airship") and not bag["inv"].has("saddle"), "vehicle kits and saddles are never dropped")
	t.check(int(b["inv"].get("kit_airship", 0)) == 1 and int(b["inv"].get("saddle", 0)) == 1, "he keeps them")
	a["pos"] = bag["pos"]
	var rr := sim.submit("a", {"type": Ids.CMD_RECOVER_DEATH_BAG, "bag_id": str(bag["id"])})
	t.check(bool(rr.get("ok", false)), "the killer loots the bag immediately (%s)" % str(rr))
	t.check(int(a["inv"].get("iron_ingot", 0)) >= 4, "the loot is in the killer's backpack")

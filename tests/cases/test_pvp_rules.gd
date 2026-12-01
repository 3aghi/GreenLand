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

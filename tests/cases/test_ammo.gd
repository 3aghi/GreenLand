extends RefCounted
## Every ranged weapon fires its own ammo class; stronger weapons also fire the previous tiers; best usable ammo goes first.

func run(t: TestCtx) -> void:
	run_recovery(t)
	run_death_rules(t)
	run_ai_dry_bow(t)
	run_flight(t)
	run_reach(t)
	var data := GameData.new()
	data.load_all()
	var sim := Simulation.new(data)
	var items: Dictionary = data.table("items")
	for id in items:
		var d: Dictionary = items[id]
		if bool(d.get("ranged", false)) and str(d.get("category", "")) == "weapon":
			t.check(str(d.get("ammo_class", "")) != "" and int(d.get("ammo_tier", 0)) > 0, "%s declares ammo_class/tier" % id)
			var usable := 0
			for aid in items:
				var a: Dictionary = items[aid]
				if str(a.get("category", "")) == "ammo" and str(a.get("ammo_class", "")) == str(d.get("ammo_class", "")) and int(a.get("ammo_tier", 1)) <= int(d.get("ammo_tier", 1)): usable += 1
			t.check(usable >= 1, "%s has ammo it can fire (%d)" % [id, usable])
		if str(d.get("category", "")) == "ammo":
			t.check(str(d.get("ammo_class", "")) != "" and int(d.get("ammo_tier", 0)) > 0, "%s declares ammo_class/tier" % id)
	var short_bow: Dictionary = data.get_def("items", "short_bow")
	var legend: Dictionary = data.get_def("items", "legend_bow")
	var crossbow: Dictionary = data.get_def("items", "heavy_crossbow")
	var p := {"inv": {"arrow": 5, "iron_arrow": 5, "silver_arrow": 5, "mythril_arrow": 5, "wood_bolt": 3}}
	t.eq(CombatSystem.pick_ammo(sim, p, short_bow), "arrow", "a short bow only fires plain arrows (heavier arrows are too strong for it)")
	t.eq(CombatSystem.pick_ammo(sim, p, legend), "silver_arrow", "a tier-6 bow fires the best arrow up to tier 6, not the mythril one")
	t.eq(CombatSystem.pick_ammo(sim, {"inv": {"arrow": 2}}, legend), "arrow", "a strong bow falls back to previous-level ammo")
	t.eq(CombatSystem.pick_ammo(sim, p, crossbow), "wood_bolt", "a crossbow fires bolts, never arrows")
	t.eq(CombatSystem.pick_ammo(sim, {"inv": {"arrow": 9}}, crossbow), "", "no bolts -> nothing to fire")
	# damage ladder grows with tier inside a class
	var last := 0.0
	for id in ["arrow", "iron_arrow", "silver_arrow", "gold_arrow", "crystal_arrow", "obsidian_arrow", "mythril_arrow"]:
		var dmg := float(data.get_def("items", id).get("damage", 0.0))
		t.check(dmg > last, "%s hits harder than the previous tier (%d)" % [id, int(dmg)])
		last = dmg
	# a real shot spends the picked ammo and announces the flight
	sim.add_player("a", "A")
	sim.step()
	var a: Dictionary = sim.world.players["a"]
	a["pos"] = Vector3(300, 0, 300)
	a["equip"] = {"weapon": "legend_bow"}
	a["inv"] = {"arrow": 3, "silver_arrow": 2}
	sim.world.creatures["c"] = {"id": "c", "type": "wolf", "pos": Vector3(305, 0, 300), "hp": 500.0, "max_hp": 500.0, "alive": true, "owner": "", "tamed": false, "map_id": 1}
	sim.drain_events()
	var r := sim.submit("a", {"type": Ids.CMD_ATTACK, "target_id": "c"})
	t.check(bool(r.get("ok", false)), "the shot is accepted (%s)" % str(r))
	t.eq(int(a["inv"].get("silver_arrow", 0)), 1, "one silver arrow was spent")
	var saw := false
	for ev in sim.drain_events():
		if str(ev.get("type", "")) == Ids.EVT_SHOT and str(ev.get("ammo", "")) == "silver_arrow": saw = true
	t.check(saw, "a public shot event carries the ammo for the flight visual")

func run_reach(t: TestCtx) -> void:
	var data := GameData.new()
	data.load_all()
	var sim := Simulation.new(data)
	sim.add_player("a", "A")
	sim.step()
	for w in ["short_bow", "hunter_bow", "legend_bow", "heavy_crossbow", "storm_greatbow", "tidecaller_bow"]:
		sim.world.players["a"]["equip"] = {"weapon": w}
		t.check(float(EquipmentSystem.stats_of(sim, "a").reach) >= 14.0, "%s reaches across the field, not 2 m" % w)

func run_flight(t: TestCtx) -> void:
	for ammo in ["arrow", "iron_bolt", "sniper_arrow", "magma_arrow"]:
		var prof := ProjectileView.profile_for(ammo)
		t.check(float(prof["speed"]) > 0.0, "%s has a flight profile" % ammo)
	t.check(float(ProjectileView.profile_for("sniper_arrow")["speed"]) > float(ProjectileView.profile_for("arrow")["speed"]), "sniper arrows fly faster than arrows")
	t.check(float(ProjectileView.profile_for("magma_arrow")["arc"]) > float(ProjectileView.profile_for("arrow")["arc"]), "blasts are lobbed higher")
	var shot := ProjectileView.new()
	shot.setup("silver_arrow", Vector3(0, 1, 0), Vector3(20, 1, 0))
	t.check(shot.point_at(0.0).is_equal_approx(Vector3(0, 1, 0)), "flight starts at the bow")
	t.check(shot.point_at(1.0).is_equal_approx(Vector3(20, 1, 0)), "flight ends on the target")
	t.check(shot.point_at(0.5).y > 1.0, "the arrow arcs up in the middle")
	shot.free()

func run_ai_dry_bow(t: TestCtx) -> void:
	var data := GameData.new()
	data.load_all()
	var sim := Simulation.new(data)
	t.check(AiBrain._out_of_ammo(sim, {"inv": {}}, data.get_def("items", "short_bow")), "a bow without arrows counts as out of ammo")
	t.check(not AiBrain._out_of_ammo(sim, {"inv": {"arrow": 4}}, data.get_def("items", "short_bow")), "with arrows it is fine")
	t.check(not AiBrain._out_of_ammo(sim, {"inv": {}}, data.get_def("items", "iron_sword")), "melee weapons never need ammo")

func run_recovery(t: TestCtx) -> void:
	var data := GameData.new()
	data.load_all()
	var sim := Simulation.new(data)
	sim.add_player("a", "A")
	sim.step()
	sim.world.flags["npcs"] = {}
	sim.world.structures.clear()
	var a: Dictionary = sim.world.players["a"]
	a["pos"] = Vector3(300, 0, 300)
	a["equip"] = {"weapon": "short_bow"}
	a["inv"] = {"arrow": 40}
	sim.world.creatures["c"] = {"id": "c", "type": "wolf", "pos": Vector3(306, 0, 300), "hp": 99999.0, "max_hp": 99999.0, "alive": true, "owner": "", "tamed": false, "map_id": 1}
	for i in 30:
		sim.world.tick += 60
		sim.submit("a", {"type": Ids.CMD_ATTACK, "target_id": "c"})
	var piles: Dictionary = sim.world.flags.get(LootPileSystem.FLAG, {})
	var found := 0
	for id in piles: found += int(piles[id]["inv"].get("arrow", 0))
	t.check(found > 0 and found < 30, "a plain bow leaves some (not all) arrows on the ground (%d of 30)" % found)
	t.check(piles.size() <= 3, "recovered arrows stack into few piles (%d)" % piles.size())
	# crossbow bolts are always spent
	var before := (sim.world.flags.get(LootPileSystem.FLAG, {}) as Dictionary).size()
	a["equip"] = {"weapon": "heavy_crossbow"}
	a["inv"] = {"wood_bolt": 20}
	for i in 15:
		sim.world.tick += 60
		sim.submit("a", {"type": Ids.CMD_ATTACK, "target_id": "c"})
	var after := 0
	for id in sim.world.flags.get(LootPileSystem.FLAG, {}): after += 1
	t.eq(after, before, "crossbow bolts never drop back")

func run_death_rules(t: TestCtx) -> void:
	var data := GameData.new()
	data.load_all()
	var sim := Simulation.new(data)
	sim.add_player("a", "A")
	sim.step()
	var a: Dictionary = sim.world.players["a"]
	a["equip"] = {"weapon": "short_bow"}
	a["inv"] = {"heavy_crossbow": 1, "wood": 5, "arrow": 9}
	a["hp"] = 0.0
	for i in 12: sim.step()
	t.eq(str(a.get("equip", {}).get("weapon", "")), "", "a plain bow leaves your hands when you die")
	var bags: Dictionary = sim.world.flags.get(SurvivalSystem.DEATH_BAGS_KEY, {})
	var in_bag := {}
	for id in bags: for k in bags[id]["inv"]: in_bag[k] = true
	t.check(in_bag.has("short_bow"), "the bow is in the death bag for others to take")
	t.check(in_bag.has("wood") and in_bag.has("arrow"), "normal items still drop")
	t.check(not in_bag.has("heavy_crossbow"), "a crossbow never drops")
	t.eq(int(a["inv"].get("heavy_crossbow", 0)), 1, "the crossbow stays with its owner")

extends RefCounted
## Dead things leave loot on the ground: the killer has a head start, then anyone may take it.

func _world() -> Simulation:
	var data := GameData.new()
	data.load_all()
	var sim := Simulation.new(data)
	sim.add_player("a", "A")
	sim.add_player("b", "B")
	sim.step()
	return sim

func run(t: TestCtx) -> void:
	run_view(t)
	var sim := _world()
	sim.world.players["a"]["pos"] = Vector3(10, 0, 10)
	sim.world.players["b"]["pos"] = Vector3(10.5, 0, 10)
	var id := LootPileSystem.spawn_pile(sim, Vector3(10, 0, 11), 1, {"boar_hide": 2, "raw_meat": 1}, "a", "creature")
	t.check(id != "", "a pile is created")
	t.eq(LootPileSystem.spawn_pile(sim, Vector3.ZERO, 1, {}, "a", "creature"), "", "nothing to drop -> no pile")
	t.eq(str(sim.submit("b", {"type": Ids.CMD_TAKE_LOOT, "pile_id": id}).get("error", sim.submit("b", {"type": Ids.CMD_TAKE_LOOT, "pile_id": id}).get("reason", "?"))) != "", true, "someone else is told no during the reservation")
	var before := InventoryOps.count(sim.world.players["a"]["inv"], "boar_hide")
	var res := sim.submit("a", {"type": Ids.CMD_TAKE_LOOT, "pile_id": id})
	t.check(bool(res.get("ok", false)), "the killer takes the pile (%s)" % str(res))
	t.eq(InventoryOps.count(sim.world.players["a"]["inv"], "boar_hide"), before + 2, "items arrive in the pocket")
	t.check(not (sim.world.flags.get(LootPileSystem.FLAG, {}) as Dictionary).has(id), "the pile is gone")
	t.check(not bool(sim.submit("a", {"type": Ids.CMD_TAKE_LOOT, "pile_id": id}).get("ok", false)), "cannot take it twice")
	# after the reservation anyone can take
	var id2 := LootPileSystem.spawn_pile(sim, Vector3(10, 0, 11), 1, {"stone": 3}, "a", "creature")
	for i in int((LootPileSystem.RESERVE_S + 1.0) * Simulation.TICK_RATE): sim.step()
	t.check(bool(sim.submit("b", {"type": Ids.CMD_TAKE_LOOT, "pile_id": id2}).get("ok", false)), "another player may take it after the head start")
	# too far
	var id3 := LootPileSystem.spawn_pile(sim, Vector3(80, 0, 80), 1, {"stone": 1}, "", "creature")
	t.check(not bool(sim.submit("a", {"type": Ids.CMD_TAKE_LOOT, "pile_id": id3}).get("ok", false)), "too far to take")
	# expiry
	for i in int((LootPileSystem.LIFETIME_S + 5.0) * Simulation.TICK_RATE): sim.step()
	t.check((sim.world.flags.get(LootPileSystem.FLAG, {}) as Dictionary).is_empty(), "unclaimed piles vanish")
	# a kill leaves a pile instead of filling the pocket
	var sim2 := _world()
	sim2.world.players["a"]["pos"] = Vector3(20, 0, 20)
	var cid := "c_test"
	sim2.world.creatures[cid] = {"id": cid, "type": "tusk_boar", "pos": Vector3(21, 0, 20), "hp": 1.0, "max_hp": 10.0, "alive": true, "map_id": 1}
	var hide0 := InventoryOps.count(sim2.world.players["a"]["inv"], "raw_meat") + InventoryOps.count(sim2.world.players["a"]["inv"], "boar_hide")
	for i in 3: sim2.submit("a", {"type": Ids.CMD_ATTACK, "target_id": cid}); sim2.step()
	var piles: Dictionary = sim2.world.flags.get(LootPileSystem.FLAG, {})
	t.check(not piles.is_empty(), "killing a creature leaves a loot pile")
	t.eq(InventoryOps.count(sim2.world.players["a"]["inv"], "raw_meat") + InventoryOps.count(sim2.world.players["a"]["inv"], "boar_hide"), hide0, "nothing went straight into the pocket")
	# death bags open to everyone after a while
	sim2.world.flags["death_bags"] = {"bag_x": {"id": "bag_x", "owner": "b", "pos": Vector3(20, 0, 20), "map_id": 1, "inv": {"stone": 4}, "created_tick": sim2.world.tick}}
	t.check(not bool(sim2.submit("a", {"type": Ids.CMD_RECOVER_DEATH_BAG, "bag_id": "bag_x"}).get("ok", false)), "a fresh death bag is its owner's")
	for i in int((LootPileSystem.BAG_OPEN_S + 2.0) * Simulation.TICK_RATE): sim2.step()
	t.check(bool(sim2.submit("a", {"type": Ids.CMD_RECOVER_DEATH_BAG, "bag_id": "bag_x"}).get("ok", false)), "an old death bag is free for anyone")

func run_view(t: TestCtx) -> void:
	var v := LootPileView.new()
	var flags := {"loot_piles": {"p1": {"pos": Vector3(1, 0, 2), "map_id": 1}}, "death_bags": {"b1": {"pos": Vector3(3, 0, 4), "map_id": 1}}}
	v.sync(flags, 1)
	t.eq(v.get_child_count(), 2, "pile and bag both get a marker")
	flags["loot_piles"] = {}
	v.sync(flags, 1)
	t.check(v._views.size() == 1, "taken piles lose their marker")
	v.sync(flags, 2)
	t.eq(v._views.size(), 0, "other map -> no markers")
	v.free()
	var pick := InteractionFinder.pick(_mirror_with_pile(), "a", null)
	t.eq(str(pick.get("action", "")), "loot", "the interaction finder offers 'loot' next to a pile")

func _mirror_with_pile() -> WorldState:
	var w := WorldState.new()
	w.players["a"] = {"pos": Vector3(0, 0, 0), "yaw": 0.0, "map_id": 1}
	w.flags["loot_piles"] = {"p1": {"pos": Vector3(0, 0, -1.5), "map_id": 1}}
	return w

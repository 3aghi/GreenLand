extends RefCounted
## Storage chest opens for its owner and round-trips items; worn gear can be repaired with a kit.

func run(t: TestCtx) -> void:
	run_demolish(t)
	var data := GameData.new()
	data.load_all()
	var sim := Simulation.new(data)
	sim.add_player("a", "A")
	sim.add_player("b", "B")
	sim.step()
	var pa: Dictionary = sim.world.players["a"]
	pa["pos"] = Vector3(10, 0, 10)
	sim.world.players["b"]["pos"] = Vector3(10, 0, 11)
	sim.world.structures["c1"] = {"id": "c1", "building_id": "storage_chest", "owner": "a", "pos": Vector3(10, 0, 12), "yaw": 0.0, "inv": {}}
	var res := sim.submit("a", {"type": Ids.CMD_INTERACT, "structure_id": "c1"})
	t.check(bool(res.get("ok", false)), "owner opens own chest (%s)" % str(res))
	t.check(not bool(sim.submit("b", {"type": Ids.CMD_INTERACT, "structure_id": "c1"}).get("ok", false)), "stranger cannot open it")
	InventoryOps.add(pa["inv"], "stone", 5)
	t.check(bool(sim.submit("a", {"type": Ids.CMD_STORAGE_PUT, "structure_id": "c1", "item": "stone", "count": 5}).get("ok", false)), "put")
	t.eq(int(sim.world.structures["c1"]["inv"].get("stone", 0)), 5, "chest holds stone")
	t.check(bool(sim.submit("a", {"type": Ids.CMD_STORAGE_TAKE, "structure_id": "c1", "item": "stone", "count": 5}).get("ok", false)), "take")
	# repair
	var tool_id := "stone_pickaxe"
	t.check(data.has_def("items", tool_id), "tool item exists")
	pa["equip"] = {"tool": tool_id}
	var maximum := ProgressionSystem.max_durability(sim, tool_id)
	pa["dur"] = {tool_id: maximum * 0.2}
	t.check(not bool(sim.submit("a", {"type": Ids.CMD_REPAIR, "slot": "tool"}).get("ok", false)), "no kit -> no repair")
	InventoryOps.add(pa["inv"], "repair_kit", 1)
	t.check(bool(sim.submit("a", {"type": Ids.CMD_REPAIR, "slot": "tool"}).get("ok", false)), "repair with kit")
	t.check(float(pa["dur"][tool_id]) > maximum * 0.7, "durability restored")

func run_demolish(t: TestCtx) -> void:
	var data := GameData.new()
	data.load_all()
	var sim := Simulation.new(data)
	sim.add_player("a", "A")
	sim.step()
	sim.world.players["a"]["pos"] = Vector3(10, 0, 10)
	sim.world.structures["w1"] = {"id": "w1", "building_id": "campfire", "type": "campfire", "owner": "a", "pos": Vector3(10, 0, 11), "yaw": 0.0}
	var res := sim.submit("a", {"type": Ids.CMD_INTERACT, "structure_id": "w1"})
	t.check(bool(res.get("ok", false)) and res.has("menu"), "own structure with nothing to collect opens the menu (%s)" % str(res))
	var before := InventoryOps.count(sim.world.players["a"]["inv"], "wood")
	t.check(bool(sim.submit("a", {"type": Ids.CMD_REMOVE_STRUCTURE, "structure_id": "w1"}).get("ok", false)), "demolish")
	t.check(not sim.world.structures.has("w1"), "structure is gone")
	t.check(InventoryOps.count(sim.world.players["a"]["inv"], "wood") >= before, "refund never takes items")
	t.check(StructureMenuUI.refund_of(data, "campfire").size() >= 0, "refund table builds")

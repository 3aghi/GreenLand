extends RefCounted
## Instruments buff nearby allies with a cooldown; the spyglass names the nearest landmark.

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "content loads")
	for id in ["wooden_flute", "war_drum", "travelers_lute", "spyglass"]:
		t.check(data.has_def("items", id) and data.has_def("recipes", id), "%s item + recipe exist" % id)
	var sim := Simulation.new(data)
	sim.add_player("a", "Bard")
	sim.add_player("b", "Near")
	sim.add_player("c", "Far")
	var a: Dictionary = sim.world.players["a"]
	a["pos"] = Vector3(100, 0, 100)
	sim.world.players["b"]["pos"] = Vector3(110, 0, 100)
	sim.world.players["c"]["pos"] = Vector3(300, 0, 100)
	a["inv"] = {"wooden_flute": 1, "war_drum": 1, "spyglass": 1}
	var r := sim.submit("a", {"type": Ids.CMD_USE_ITEM, "item_id": "wooden_flute"})
	t.check(bool(r.get("ok", false)) and int(r.get("heard", 0)) == 2, "flute reaches the bard and the near ally")
	t.check(StatusEffectSystem.has(sim.world.players["b"], "regen"), "near ally regenerates")
	t.check(not StatusEffectSystem.has(sim.world.players["c"], "regen"), "far player is not affected")
	t.eq(int(a["inv"].get("wooden_flute", 0)), 1, "instrument is not consumed")
	t.eq(str(sim.submit("a", {"type": Ids.CMD_USE_ITEM, "item_id": "wooden_flute"}).get("error", "")), "cooling_down", "cooldown applies")
	t.check(bool(sim.submit("a", {"type": Ids.CMD_USE_ITEM, "item_id": "war_drum"}).get("ok", false)), "the cooldown is per player, drum still plays")
	t.eq(InventorySystem.compass_dir(0, -10), "n", "north is -z")
	t.eq(InventorySystem.compass_dir(10, 0), "e", "east is +x")
	t.eq(InventorySystem.compass_dir(-10, 10), "sw", "south-west")
	a["pos"] = Vector3(-40, 0, -8)
	var g := sim.submit("a", {"type": Ids.CMD_USE_ITEM, "item_id": "spyglass"})
	t.check(bool(g.get("ok", false)) and str(g.get("landmark", "")) != "" and int(g.get("dist", 0)) > 0, "spyglass reports a landmark")

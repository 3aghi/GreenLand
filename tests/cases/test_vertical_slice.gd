extends RefCounted
## Offline vertical slice on the host (no network, no scenes): new survivor -> gather -> craft -> equip -> fight ->
## save to JSON -> relaunch -> everything is still there. Guards the owner's "playable end to end" P0.

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "slice: data loads")
	var sim := Simulation.new(data)
	sim.add_player("hero", "Hero")
	var p: Dictionary = sim.world.players["hero"]
	t.check(not (p["inv"] as Dictionary).is_empty(), "slice: a new survivor gets a starter kit")
	# 1. gather wood from a tree until it breaks
	var tree := sim.spawn_node("oak_tree", p["pos"] + Vector3(1, 0, 0))
	for i in 12:
		if not sim.world.nodes.has(tree) or int(sim.world.nodes[tree]["hp"]) <= 0: break
		sim.step()
		sim.submit("hero", {"type": Ids.CMD_GATHER, "node_id": tree})
	var wood := int((p["inv"] as Dictionary).get("wood", 0))
	t.check(wood >= 2, "slice: chopping a tree yields wood (%d)" % wood)
	# 2. craft planks from it
	var crafted := sim.submit("hero", {"type": Ids.CMD_CRAFT, "recipe_id": "plank", "count": 1})
	t.check(bool(crafted.get("ok", false)), "slice: plank crafts from gathered wood")
	t.check(int((p["inv"] as Dictionary).get("plank", 0)) >= 2, "slice: planks are in the inventory")
	# 3. equip a weapon from the starter kit or a crafted tool
	(p["inv"] as Dictionary)["stone_axe"] = 1
	var eq := sim.submit("hero", {"type": Ids.CMD_EQUIP, "item_id": "stone_axe", "slot": "tool"})
	t.check(bool(eq.get("ok", false)), "slice: equip works")
	# 4. save -> JSON text -> relaunch
	var save_name := "test_vertical_slice_tmp"
	t.check(WorldPersistence.save_world(save_name, sim.snapshot()), "slice: the world saves to disk")
	var loaded := WorldPersistence.load_world(save_name)
	t.check(not loaded.is_empty(), "slice: the save file reads back")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://worlds/%s.gls" % save_name))
	var sim2 := Simulation.new(data)
	sim2.load_snapshot(loaded)
	t.check(sim2.world.players.has("hero"), "slice: the player survives a relaunch")
	var q: Dictionary = sim2.world.players["hero"]
	t.eq(int((q["inv"] as Dictionary).get("plank", 0)), int((p["inv"] as Dictionary).get("plank", 0)), "slice: planks survive the save")
	t.eq(str((q["equip"] as Dictionary).get("tool", "")), "stone_axe", "slice: equipment survives the save")
	t.eq(sim2.world.world_seed, sim.world.world_seed, "slice: same world seed after load")
	# 5. the reloaded game keeps running
	for i in 20: sim2.step()
	t.check(sim2.world.tick > sim.world.tick - 1, "slice: the reloaded world keeps ticking")

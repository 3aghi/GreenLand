extends RefCounted
## Required tool, tier and tool-power gathering rules.

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "gather data loads")
	var sim := Simulation.new(data)
	sim.add_player("gatherer", "Gatherer")
	var player: Dictionary = sim.world.players["gatherer"]
	player["inv"] = {}      # new players now get a starter kit (ProgressionSystem); this test starts bare-handed
	player["equip"] = {}
	var tree := sim.spawn_node("oak_tree", player["pos"] + Vector3(1, 0, 0))
	var barehand := sim.submit("gatherer", {"type": Ids.CMD_GATHER, "node_id": tree})
	t.check(bool(barehand.get("ok", false)), "new survivors can slowly hit a tree by hand")
	t.eq(int(sim.world.nodes[tree]["hp"]), 3, "bare hands do one damage")
	player["inv"]["stone_axe"] = 1
	var equip := sim.submit("gatherer", {"type": Ids.CMD_EQUIP, "item_id": "stone_axe", "slot": "tool"})
	t.check(bool(equip.get("ok", false)), "stone axe equips in tool slot")
	var first := sim.submit("gatherer", {"type": Ids.CMD_GATHER, "node_id": tree})
	t.check(bool(first.get("ok", false)), "equipped axe gathers tree")
	t.eq(int(sim.world.nodes[tree]["hp"]), 1, "axe tool power removes two more health")
	var vein := sim.spawn_node("iron_vein", player["pos"] + Vector3(1, 0, 0))
	var low_tier := sim.submit("gatherer", {"type": Ids.CMD_GATHER, "node_id": vein})
	t.eq(str(low_tier.get("error", "")), "need_tool", "axe cannot mine iron")
	player["inv"]["stone_pickaxe"] = 1
	sim.submit("gatherer", {"type": Ids.CMD_EQUIP, "item_id": "stone_pickaxe", "slot": "tool"})
	var tier_reject := sim.submit("gatherer", {"type": Ids.CMD_GATHER, "node_id": vein})
	t.eq(str(tier_reject.get("error", "")), "tool_tier_too_low", "iron vein requires tier two pickaxe")

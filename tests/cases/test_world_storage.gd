extends RefCounted
## Deterministic resource generation and owner-only storage transfers.

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "game data loads for world/storage tests")
	var first := Simulation.new(data)
	first.world.world_seed = 4242
	WorldGenerator.generate_initial(first)
	var first_count := first.world.nodes.size()
	t.check(first_count > 0, "initial island generates resource nodes")
	var second := Simulation.new(data)
	second.world.world_seed = 4242
	WorldGenerator.generate_initial(second)
	t.eq(second.world.nodes.size(), first_count, "resource count is deterministic for seed")
	var sim := Simulation.new(data)
	sim.add_player("owner", "Owner")
	var player: Dictionary = sim.world.players["owner"]
	player["inv"] = {"plank": 5, "berry": 4}
	var placed := sim.submit("owner", {"type": Ids.CMD_PLACE_STRUCTURE, "building_id": "storage_chest", "pos": Vector3(0, 3.9, 0), "yaw": 0.0})
	t.check(bool(placed.get("ok", false)), "storage chest placement succeeds")
	var sid := ""
	for found in sim.world.structures:
		if str(sim.world.structures[found].get("building_id", "")) == "storage_chest": sid = str(found)
	var put := sim.submit("owner", {"type": Ids.CMD_STORAGE_PUT, "structure_id": sid, "item": "berry", "count": 2})
	t.check(bool(put.get("ok", false)), "owner can deposit items")
	t.eq(int(sim.world.structures[sid]["inv"]["berry"]), 2, "deposit updates chest inventory")
	var take := sim.submit("owner", {"type": Ids.CMD_STORAGE_TAKE, "structure_id": sid, "item": "berry", "count": 1})
	t.check(bool(take.get("ok", false)), "owner can withdraw items")
	t.eq(int(player["inv"]["berry"]), 3, "withdraw returns item to player")

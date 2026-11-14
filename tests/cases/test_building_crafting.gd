extends RefCounted
## Host-side placement and crafting command validation.

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "content tables load")
	var sim := Simulation.new(data)
	sim.add_player("builder", "Builder")
	var player: Dictionary = sim.world.players["builder"]
	player["inv"] = {"wood": 3, "stone": 2, "plank": 4}
	var snapped := BuildingRules.snap(sim.world, data, "campfire", Vector3(1.2, 0.0, 1.2), 0.0)
	t.eq(snapped.pos.x, 2.0, "building position snaps to two metre grid")
	var structures_before := sim.world.structures.size()
	var placed := sim.submit("builder", {"type": Ids.CMD_PLACE_STRUCTURE, "building_id": "campfire", "pos": Vector3(0, 3.9, 0), "yaw": 0.0})
	t.check(bool(placed.get("ok", false)), "valid structure placement succeeds")
	t.eq(sim.world.structures.size(), structures_before + 1, "placed structure enters authoritative world")
	t.eq(int(player["inv"].get("wood", 0)), 0, "placement consumes building materials")
	var sid := _find_structure(sim, "campfire")
	var removed := sim.submit("builder", {"type": Ids.CMD_REMOVE_STRUCTURE, "structure_id": sid})
	t.check(bool(removed.get("ok", false)), "owner can remove own structure")
	t.eq(sim.world.structures.size(), structures_before, "removed structure leaves world")
	player["inv"] = {"wood": 2}
	var crafted := sim.submit("builder", {"type": Ids.CMD_CRAFT, "recipe_id": "plank", "count": 1})
	t.check(bool(crafted.get("ok", false)), "valid hand recipe crafts")
	t.eq(int(player["inv"].get("plank", 0)), 2, "crafting grants recipe output")
	var garden_sim := Simulation.new(data)
	garden_sim.add_player("gardener", "Gardener")
	var gardener: Dictionary = garden_sim.world.players["gardener"]
	gardener["inv"] = {"soil": 4, "sunpetal": 3}
	var garden_place := garden_sim.submit("gardener", {"type": Ids.CMD_PLACE_STRUCTURE, "building_id": "garden", "pos": Vector3.ZERO, "yaw": 0.0})
	t.check(bool(garden_place.get("ok", false)), "garden plot can be placed")
	for i in 500: garden_sim.step()
	var garden_id := _find_structure(garden_sim, "garden")
	var harvested := garden_sim.submit("gardener", {"type": Ids.CMD_INTERACT, "structure_id": garden_id})
	t.check(bool(harvested.get("ok", false)), "garden harvest interaction succeeds")
	t.check(int(gardener["inv"].get("sunpetal", 0)) >= 1, "garden production enters inventory")

## The world pre-seeds dungeon entrances/altars, so tests look their structure up by building id.
func _find_structure(sim: Simulation, building_id: String) -> String:
	for sid in sim.world.structures:
		if str(sim.world.structures[sid].get("building_id", "")) == building_id: return str(sid)
	return ""

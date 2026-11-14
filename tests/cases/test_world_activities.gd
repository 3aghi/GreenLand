extends RefCounted
## Treasure decoding, aquarium stocking and companion expedition state are host-authoritative.

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "world activities data loads")
	t.check(data.has_def("items", "glassfin"), "ornamental fish item exists")
	t.check(data.has_def("items", "weathered_map"), "treasure map item exists")
	t.check(data.has_def("buildings", "aquarium"), "aquarium building exists")
	t.eq(UiIcons.item_icon("glassfin", "food"), "fish", "ornamental fish has a fish pictogram")
	t.eq(UiIcons.item_icon("weathered_map", "material"), "map", "treasure map has a map pictogram")
	var sim := Simulation.new(data)
	sim.add_player("explorer", "Explorer")
	var player: Dictionary = sim.world.players["explorer"]
	player["inv"] = {"weathered_map": 1, "treasure_compass": 1, "glassfin": 1}
	var decoded := sim.submit("explorer", {"type": "gl_treasure_decode"})
	t.check(bool(decoded.get("ok", false)), "weathered map decodes with compass")
	var marker: Vector3 = player.get("treasure_marker", Vector3.ZERO)
	t.check(marker != Vector3.ZERO, "decoding creates a treasure marker")
	player["pos"] = marker
	var dug := sim.submit("explorer", {"type": "gl_treasure_search"})
	t.check(bool(dug.get("ok", false)), "treasure can be dug at marker")
	t.eq(player.get("treasure_marker", Vector3.ZERO), Vector3.ZERO, "treasure marker clears after digging")
	player["pos"] = Vector3.ZERO
	var structure := {"id": "aquarium_test", "building_id": "aquarium", "owner": "explorer", "pos": Vector3.ZERO, "aquarium_fish": {}}
	sim.world.structures["aquarium_test"] = structure
	var stocked := sim.submit("explorer", {"type": "gl_aquarium_stock", "structure_id": "aquarium_test", "item_id": "glassfin"})
	t.check(bool(stocked.get("ok", false)), "ornamental fish can be stocked")
	t.eq(int(structure["aquarium_fish"].get("glassfin", 0)), 1, "aquarium stores fish count")
	var collected := sim.submit("explorer", {"type": "gl_aquarium_collect", "structure_id": "aquarium_test", "item_id": "glassfin"})
	t.check(bool(collected.get("ok", false)), "ornamental fish can be collected")
	t.eq(int(player["inv"].get("glassfin", 0)), 1, "collected fish returns to inventory")
	var pet_id := "expedition_pet"
	sim.world.creatures[pet_id] = {"id": pet_id, "type": "gl_frost_lynx", "alive": true, "tamed": true, "owner": "explorer", "role": "companion", "pos": player["pos"], "pet_command": "follow", "pet_level": 2, "combat_power": 12.0}
	var sent := sim.submit("explorer", {"type": "gl_expedition_start", "creature_id": pet_id})
	t.check(bool(sent.get("ok", false)), "owned companion can start an expedition")
	t.check(not (sim.world.creatures[pet_id].get("expedition", {}) as Dictionary).is_empty(), "expedition state persists on companion")
	sim.world.tick = int(player["gl_expedition"]["finish_tick"]) - 1
	sim.advance(Simulation.TICK_DT)
	t.check(bool(player["gl_expedition"].get("ready", false)), "expedition becomes ready after three minutes")
	var claimed := sim.submit("explorer", {"type": "gl_expedition_claim"})
	t.check(bool(claimed.get("ok", false)), "ready expedition can be claimed")
	t.check((sim.world.creatures[pet_id].get("expedition", {}) as Dictionary).is_empty(), "companion returns after claim")

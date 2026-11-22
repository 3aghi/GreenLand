extends RefCounted
## Rotating regional contracts use the existing world-activities module and player snapshot.

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "all game tables including world contracts load")
	var root: Dictionary = data.table("world_contracts")
	var contracts: Dictionary = root.get("contracts", {})
	t.check(contracts.size() >= 300, "regional catalogue contains broad map coverage")
	t.check(data.has_def("biomes", "floating_isles"), "sky-isle ecology is registered")
	t.check(data.has_def("biomes", "ember_depths"), "ember-depth ecology is registered")
	t.check(data.has_def("biomes", "sunken_reach"), "sunken-reach ecology is registered")
	for map_id in range(1, 14):
		var count := 0
		for contract_id in contracts:
			if int(contracts[contract_id].get("map_id", 0)) == map_id:
				count += 1
		t.check(count >= 20, "map %d has at least twenty contracts" % map_id)
	var sim := Simulation.new(data)
	sim.add_player("contractor", "Contractor")
	var player: Dictionary = sim.world.players["contractor"]
	var portal_count := 0
	for structure_id in sim.world.structures:
		if str(sim.world.structures[structure_id].get("building_id", "")) == "map_portal": portal_count += 1
	t.eq(portal_count, 13, "all thirteen map portals are seeded")
	player["xp"] = 1000000
	player["level"] = 60
	var board_position := Vector3.ZERO
	for sid in sim.world.structures:
		var structure: Dictionary = sim.world.structures[sid]
		if str(structure.get("building_id", "")) == "map_portal":
			board_position = structure.get("pos", Vector3.ZERO)
			break
	player["pos"] = board_position
	var board_result := sim.submit("contractor", {"type": "gl_contract_board"})
	t.check(bool(board_result.get("ok", false)), "regional board is readable beside a map portal")
	var board_events := sim.drain_events()
	var board: Dictionary = {}
	for event in board_events:
		if str(event.get("type", "")) == "gl_contract_board":
			board = event
	t.check(board.has("offers"), "board event contains current offers")
	t.eq((board.get("offers", []) as Array).size(), 5, "board exposes four rotating offers plus the standing Wanted bounty")
	if (board.get("offers", []) as Array).is_empty():
		return
	var offer: Dictionary = board["offers"][0]
	var contract_id := str(offer.get("id", ""))
	var definition: Dictionary = contracts.get(contract_id, {})
	var accepted := sim.submit("contractor", {"type": "gl_contract_accept", "contract_id": contract_id})
	t.check(bool(accepted.get("ok", false)), "offered regional contract can be accepted")
	t.check((player.get("gl_contracts_active", {}) as Dictionary).has(contract_id), "accepted contract is saved on the player")
	var active: Dictionary = player["gl_contracts_active"]
	var state: Dictionary = active[contract_id]
	var progress: Array = state.get("progress", [])
	var objectives: Array = definition.get("objectives", [])
	for index in mini(progress.size(), objectives.size()):
		var objective: Dictionary = objectives[index]
		var objective_state: Dictionary = progress[index]
		var amount := int(objective_state.get("baseline", 0)) + int(objective_state.get("required", 1))
		var kind := str(objective.get("type", ""))
		match kind:
			"gather":
				var gathered: Dictionary = player.get("gathered", {})
				gathered[str(objective.get("item", ""))] = amount
				player["gathered"] = gathered
			"harvest":
				var harvested: Dictionary = player.get("harvested", {})
				harvested[str(objective.get("item", ""))] = amount
				player["harvested"] = harvested
			"craft":
				var crafted: Dictionary = player.get("crafted", {})
				crafted[str(objective.get("recipe", ""))] = amount
				player["crafted"] = crafted
			"kill":
				var kills: Dictionary = player.get("kills", {})
				kills[str(objective.get("creature", ""))] = amount
				player["kills"] = kills
			"tame":
				var tamed: Dictionary = player.get("tamed", {})
				tamed[str(objective.get("creature", ""))] = amount
				player["tamed"] = tamed
			"build":
				var built: Dictionary = player.get("built", {})
				built[str(objective.get("building", ""))] = amount
				player["built"] = built
			"map":
				var visited: Dictionary = player.get("visited_maps", {})
				visited[str(int(objective.get("map_id", 1)))] = true
				player["visited_maps"] = visited
			"dungeon_clear":
				var cleared: Dictionary = player.get("dungeons_cleared", {})
				for n in range(amount):
					cleared["test_dungeon_%d" % n] = true
				player["dungeons_cleared"] = cleared
	var site: Dictionary = definition.get("site", {})
	player["pos"] = Vector3(float(site.get("x", 0.0)), 0.0, float(site.get("z", 0.0)))
	for step in 4:
		sim.advance(0.25)
	active = player.get("gl_contracts_active", {})
	state = active.get(contract_id, {})
	t.check(bool(state.get("complete", false)), "contract progress updates from authoritative player counters")
	var xp_before := int(player.get("xp", 0))
	var claimed := sim.submit("contractor", {"type": "gl_contract_claim", "contract_id": contract_id})
	t.check(bool(claimed.get("ok", false)), "completed contract can be claimed at its board")
	t.check(not (player.get("gl_contracts_active", {}) as Dictionary).has(contract_id), "claimed contract leaves active slots")
	t.check(int(player.get("xp", 0)) > xp_before, "claim grants its configured experience")
	var history: Dictionary = player.get("gl_contract_history", {})
	t.check(history.has(contract_id), "claim cycle is recorded to prevent duplicate rewards")
	var first_offer_ids: Array[String] = []
	for listed_offer in board.get("offers", []): first_offer_ids.append(str(listed_offer.get("id", "")))
	player["pos"] = board_position
	sim.world.tick = 4000
	var refreshed := sim.submit("contractor", {"type": "gl_contract_board"})
	t.check(bool(refreshed.get("ok", false)), "regional board can be queried after a rotation")
	var refreshed_events := sim.drain_events()
	var rotated_ids: Array[String] = []
	for event in refreshed_events:
		if str(event.get("type", "")) == "gl_contract_board":
			for listed_offer in event.get("offers", []): rotated_ids.append(str(listed_offer.get("id", "")))
	t.check(rotated_ids != first_offer_ids, "regional offers rotate after four in-game hours")
	player["pos"] = board_position
	player["inv"]["coin"] = 100
	sim.add_player("novice", "Novice")
	var novice: Dictionary = sim.world.players["novice"]
	novice["pos"] = board_position
	novice["inv"]["coin"] = 100
	var locked_travel := sim.submit("novice", {"type": Ids.CMD_MAP_TRAVEL, "map_id": 13})
	t.check(not bool(locked_travel.get("ok", false)), "recommended level blocks premature access to the advanced land")
	var travelled := sim.submit("contractor", {"type": Ids.CMD_MAP_TRAVEL, "map_id": 13})
	t.check(bool(travelled.get("ok", false)), "player can travel to the new sunken-reach map")
	t.eq(int(player.get("map_id", 0)), 13, "new map id is stored on the player")
	var first_map_visit := int(player.get("map_visits", {}).get("13", 0))
	t.check(first_map_visit >= 1, "map travel records a repeatable visit counter")
	var return_to_first := sim.submit("contractor", {"type": Ids.CMD_MAP_TRAVEL, "map_id": 1})
	t.check(bool(return_to_first.get("ok", false)), "player can return through the portal")
	var revisit_thirteen := sim.submit("contractor", {"type": Ids.CMD_MAP_TRAVEL, "map_id": 13})
	t.check(bool(revisit_thirteen.get("ok", false)), "player can revisit a regional map")
	t.check(int(player.get("map_visits", {}).get("13", 0)) > first_map_visit, "repeat visits increment instead of remaining a one-time boolean")
	var map_thirteen_nodes := 0
	for node_id in sim.world.nodes:
		if int(sim.world.nodes[node_id].get("map_id", 0)) == 13: map_thirteen_nodes += 1
	t.check(map_thirteen_nodes > 0, "map thirteen generates its own regional resource nodes")
	var snapshot := sim.snapshot()
	var restored := WorldState.from_dict(snapshot)
	t.check((restored.players["contractor"].get("gl_contract_history", {}) as Dictionary).has(contract_id), "contract claim history survives world save/load")

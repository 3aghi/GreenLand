# STATUS: PARTIAL
# PHASE: 7
# GREENLAND WORLD ACTIVITIES
# Lightweight, host-authoritative treasure hunts, aquarium stocking and pet expeditions.
class_name GreenlandWorldActivities
extends SimSystem

const EXPEDITION_TICKS := 3600 # 3 real-time minutes at 20 Hz
const TREASURE_REACH := 4.5
const AQUARIUM_LIMIT := 6

func setup(sim: Simulation) -> void:
	sim.register_command("gl_treasure_decode", _treasure_decode)
	sim.register_command("gl_treasure_search", _treasure_search)
	sim.register_command("gl_expedition_start", _expedition_start)
	sim.register_command("gl_expedition_claim", _expedition_claim)
	sim.register_command("gl_aquarium_stock", _aquarium_stock)
	sim.register_command("gl_aquarium_collect", _aquarium_collect)
	sim.register_command("gl_contract_board", _contract_board)
	sim.register_command("gl_contract_accept", _contract_accept)
	sim.register_command("gl_contract_claim", _contract_claim)
	sim.register_command("gl_contract_abandon", _contract_abandon)

func tick(sim: Simulation, _dt: float) -> void:
	if sim.world.tick % 20 != 0: return
	_tick_contracts(sim)
	for pid in sim.world.players:
		var p: Dictionary = sim.world.players[pid]
		var exp: Dictionary = p.get("gl_expedition", {})
		if not exp.is_empty() and not bool(exp.get("ready", false)) and sim.world.tick >= int(exp.get("finish_tick", 0)):
			exp["ready"] = true
			p["gl_expedition"] = exp
			sim.emit_event({"type": Ids.EVT_PLAYER_STATE, "player": str(pid), "fields": {"gl_expedition": exp.duplicate(true)}, "to": str(pid)})
	for sid in sim.world.structures:
		var st: Dictionary = sim.world.structures[sid]
		if str(st.get("building_id", "")) != "aquarium": continue
		var fish: Dictionary = st.get("aquarium_fish", {})
		if fish.is_empty(): continue
		var last := int(st.get("aquarium_last_tick", sim.world.tick))
		if sim.world.tick - last >= 1200:
			st["aquarium_last_tick"] = sim.world.tick
			var owner := str(st.get("owner", ""))
			if sim.world.players.has(owner):
				var p: Dictionary = sim.world.players[owner]
				p["aquarium_happiness"] = mini(100, int(p.get("aquarium_happiness", 0)) + 1)

func _emit_inv(sim: Simulation, pid: String, p: Dictionary, gained: Dictionary = {}) -> void:
	sim.emit_event({"type": Ids.EVT_INVENTORY, "player": pid, "inv": p["inv"].duplicate(true), "hotbar": p.get("hotbar", []).duplicate(true), "gained": gained, "to": pid})

func _treasure_decode(sim: Simulation, pid: String, _cmd: Dictionary) -> Dictionary:
	var p: Dictionary = sim.world.players[pid]
	if InventoryOps.count(p["inv"], "weathered_map") < 1: return Simulation.fail("need_treasure_map")
	if InventoryOps.count(p["inv"], "treasure_compass") < 1: return Simulation.fail("need_treasure_compass")
	if p.get("treasure_marker", Vector3.ZERO) != Vector3.ZERO: return Simulation.fail("treasure_already_marked")
	if not InventoryOps.remove(p["inv"], "weathered_map", 1): return Simulation.fail("need_treasure_map")
	var origin: Vector3 = p.get("pos", Vector3.ZERO)
	var marker := Vector3.ZERO
	for attempt in 24:
		var angle := sim.rng.randf_range(0.0, TAU)
		var distance := sim.rng.randf_range(24.0, 52.0)
		var x := origin.x + cos(angle) * distance
		var z := origin.z + sin(angle) * distance
		if Vector2(x, z).length() > TerrainSampler.ISLAND_RADIUS - 22.0: continue
		if TerrainSampler.is_water(sim.world.world_seed, x, z): continue
		if TerrainSampler.slope_at(sim.world.world_seed, x, z) > 1.2: continue
		marker = Vector3(x, TerrainSampler.height_at(sim.world.world_seed, x, z), z)
		break
	if marker == Vector3.ZERO:
		var fallback := Vector3(0.0, TerrainSampler.height_at(sim.world.world_seed, 0.0, 0.0), 0.0)
		marker = fallback
	p["treasure_marker"] = marker
	_emit_inv(sim, pid, p)
	sim.emit_event({"type": Ids.EVT_PLAYER_STATE, "player": pid, "fields": {"treasure_marker": marker}, "to": pid})
	return Simulation.ok()

func _treasure_search(sim: Simulation, pid: String, _cmd: Dictionary) -> Dictionary:
	var p: Dictionary = sim.world.players[pid]
	if InventoryOps.count(p["inv"], "treasure_compass") < 1: return Simulation.fail("need_treasure_compass")
	var pos: Vector3 = p.get("pos", Vector3.ZERO)
	var marker: Vector3 = p.get("treasure_marker", Vector3.ZERO)
	if marker == Vector3.ZERO: return Simulation.fail("decode_treasure_map_first")
	if Vector2(pos.x - marker.x, pos.z - marker.z).length() > TREASURE_REACH:
		return Simulation.fail("treasure_not_here")
	var loot := {"silver_coin": sim.rng.randi_range(8, 18), "iron_ore": sim.rng.randi_range(2, 5)}
	if sim.rng.randf() < 0.25: loot["moonbloom"] = 1
	if sim.rng.randf() < 0.12: loot["treasure_scroll"] = 1
	for item in loot: InventoryOps.add(p["inv"], str(item), int(loot[item]))
	p["treasure_marker"] = Vector3(0, 0, 0)
	sim.emit_event({"type": Ids.EVT_PLAYER_STATE, "player": pid, "fields": {"treasure_marker": Vector3.ZERO}, "to": pid})
	_emit_inv(sim, pid, p, loot)
	sim.emit_event({"type": "gl_treasure_found", "player": pid, "loot": loot, "to": pid})
	return Simulation.ok()

func _owned_companions(sim: Simulation, pid: String) -> Array:
	var out: Array = []
	for cid in sim.world.creatures:
		var pet: Dictionary = sim.world.creatures[cid]
		if bool(pet.get("alive", true)) and bool(pet.get("tamed", false)) and str(pet.get("owner", "")) == pid and str(pet.get("role", "companion")) in ["companion", "farm"]:
			out.append(str(cid))
	return out

func _expedition_start(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var p: Dictionary = sim.world.players[pid]
	var cid := str(cmd.get("creature_id", ""))
	if not sim.world.creatures.has(cid): return Simulation.fail("no_such_creature")
	var pet: Dictionary = sim.world.creatures[cid]
	if not bool(pet.get("tamed", false)) or str(pet.get("owner", "")) != pid: return Simulation.fail("not_your_pet")
	if not str(pet.get("expedition", {}).get("creature_id", "")).is_empty(): return Simulation.fail("pet_already_on_expedition")
	var owner_pos: Vector3 = p.get("pos", Vector3.ZERO)
	var companion_pos: Vector3 = pet.get("pos", Vector3.ZERO)
	if Vector2(owner_pos.x - companion_pos.x, owner_pos.z - companion_pos.z).length() > Rules.INTERACT_REACH + 2.0: return Simulation.fail("pet_too_far")
	if not str(p.get("gl_expedition", {}).get("creature_id", "")).is_empty(): return Simulation.fail("expedition_busy")
	if str(p.get("mount_id", "")) == cid: return Simulation.fail("dismount_first")
	p["gl_expedition"] = {"creature_id": cid, "start_tick": sim.world.tick, "finish_tick": sim.world.tick + EXPEDITION_TICKS, "ready": false}
	pet["pet_command"] = "stay"
	pet["expedition"] = p["gl_expedition"].duplicate(true)
	sim.emit_event({"type": Ids.EVT_CREATURE_SPAWNED, "creature": pet.duplicate(true)})
	sim.emit_event({"type": Ids.EVT_PLAYER_STATE, "player": pid, "fields": {"gl_expedition": p["gl_expedition"].duplicate(true)}, "to": pid})
	sim.emit_event({"type": "gl_expedition_started", "player": pid, "creature": cid, "to": pid})
	return Simulation.ok()

func _expedition_claim(sim: Simulation, pid: String, _cmd: Dictionary) -> Dictionary:
	var p: Dictionary = sim.world.players[pid]
	var exp: Dictionary = p.get("gl_expedition", {})
	if exp.is_empty() or not bool(exp.get("ready", false)): return Simulation.fail("expedition_not_ready")
	var cid := str(exp.get("creature_id", ""))
	var pet: Dictionary = sim.world.creatures.get(cid, {})
	var rarity := str(sim.data.get_def("creatures", str(pet.get("type", ""))).get("rarity", "common"))
	var rewards := {"wood": sim.rng.randi_range(2, 5), "berry": sim.rng.randi_range(2, 4), "expedition_token": 1}
	if rarity in ["rare", "epic", "legendary"]: rewards["weathered_map"] = 1 if sim.rng.randf() < 0.28 else 0
	if rewards.has("weathered_map") and int(rewards["weathered_map"]) == 0: rewards.erase("weathered_map")
	for item in rewards: InventoryOps.add(p["inv"], str(item), int(rewards[item]))
	p["gl_expedition"] = {}
	if not pet.is_empty():
		pet["pet_command"] = "follow"
		pet["expedition"] = {}
		sim.emit_event({"type": Ids.EVT_CREATURE_SPAWNED, "creature": pet.duplicate(true)})
	sim.emit_event({"type": Ids.EVT_PLAYER_STATE, "player": pid, "fields": {"gl_expedition": {}}, "to": pid})
	_emit_inv(sim, pid, p, rewards)
	sim.emit_event({"type": "gl_expedition_claimed", "player": pid, "creature": cid, "rewards": rewards, "to": pid})
	return Simulation.ok()

func _aquarium_stock(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var sid := str(cmd.get("structure_id", "")); var item := str(cmd.get("item_id", ""))
	if not sim.world.structures.has(sid): return Simulation.fail("no_such_structure")
	var st: Dictionary = sim.world.structures[sid]
	if str(st.get("building_id", "")) != "aquarium" or str(st.get("owner", "")) != pid: return Simulation.fail("not_your_aquarium")
	var owner_pos: Vector3 = sim.world.players[pid].get("pos", Vector3.ZERO)
	var tank_pos: Vector3 = st.get("pos", Vector3.ZERO)
	if Vector2(owner_pos.x - tank_pos.x, owner_pos.z - tank_pos.z).length() > Rules.INTERACT_REACH + 2.0: return Simulation.fail("too_far")
	if not bool(sim.data.get_def("items", item).get("ornamental_fish", false)): return Simulation.fail("not_ornamental_fish")
	var fish: Dictionary = st.get("aquarium_fish", {})
	var total := 0
	for value in fish.values(): total += int(value)
	if total >= AQUARIUM_LIMIT: return Simulation.fail("aquarium_full")
	var player: Dictionary = sim.world.players[pid]
	if not InventoryOps.remove(player["inv"], item, 1): return Simulation.fail("missing_item")
	fish[item] = int(fish.get(item, 0)) + 1
	st["aquarium_fish"] = fish
	_emit_inv(sim, pid, player)
	sim.emit_event({"type": Ids.EVT_STRUCTURE_UPDATED, "structure": st.duplicate(true)})
	sim.emit_event({"type": "gl_aquarium_updated", "player": pid, "structure": sid, "fish": fish.duplicate(true), "to": pid})
	return Simulation.ok()

func _aquarium_collect(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var sid := str(cmd.get("structure_id", "")); var item := str(cmd.get("item_id", ""))
	if not sim.world.structures.has(sid): return Simulation.fail("no_such_structure")
	var st: Dictionary = sim.world.structures[sid]
	if str(st.get("building_id", "")) != "aquarium" or str(st.get("owner", "")) != pid: return Simulation.fail("not_your_aquarium")
	var owner_pos: Vector3 = sim.world.players[pid].get("pos", Vector3.ZERO)
	var tank_pos: Vector3 = st.get("pos", Vector3.ZERO)
	if Vector2(owner_pos.x - tank_pos.x, owner_pos.z - tank_pos.z).length() > Rules.INTERACT_REACH + 2.0: return Simulation.fail("too_far")
	var fish: Dictionary = st.get("aquarium_fish", {})
	if int(fish.get(item, 0)) < 1: return Simulation.fail("fish_not_in_aquarium")
	fish[item] = int(fish[item]) - 1
	if int(fish[item]) <= 0: fish.erase(item)
	st["aquarium_fish"] = fish
	InventoryOps.add(sim.world.players[pid]["inv"], item, 1)
	sim.emit_event({"type": Ids.EVT_STRUCTURE_UPDATED, "structure": st.duplicate(true)})
	_emit_inv(sim, pid, sim.world.players[pid], {item: 1})
	return Simulation.ok()


# ---------------------------------------------------------------------------
# Regional contract board — extends this existing world-activities system.
# Contracts are host-authoritative, stored in the player's world snapshot and
# rotated on the existing accelerated world clock. No second quest manager.
# ---------------------------------------------------------------------------
const CONTRACT_DEFAULT_GAME_HOURS := 4
const CONTRACT_DEFAULT_ACTIVE_LIMIT := 3
const CONTRACT_DEFAULT_OFFERS := 4
const CONTRACT_BOARD_REACH := Rules.INTERACT_REACH + 4.0

func _contract_catalog(sim: Simulation) -> Dictionary:
	var root: Dictionary = sim.data.table("world_contracts")
	return root.get("contracts", {}) as Dictionary

func _contract_cycle_ticks(sim: Simulation) -> int:
	var rotation: Dictionary = sim.data.table("world_contracts").get("rotation", {})
	var game_hours := maxf(1.0, float(rotation.get("game_hours", CONTRACT_DEFAULT_GAME_HOURS)))
	return maxi(1, roundi(game_hours * float(Simulation.TICK_RATE) * TimeSystem.DAY_LENGTH_SECONDS / 24.0))

func _contract_active_limit(sim: Simulation) -> int:
	var rotation: Dictionary = sim.data.table("world_contracts").get("rotation", {})
	return maxi(1, int(rotation.get("active_limit", CONTRACT_DEFAULT_ACTIVE_LIMIT)))

func _contract_offers_per_map(sim: Simulation) -> int:
	var rotation: Dictionary = sim.data.table("world_contracts").get("rotation", {})
	return maxi(1, int(rotation.get("offers_per_map", CONTRACT_DEFAULT_OFFERS)))

func _contract_cycle(sim: Simulation) -> int:
	return int(floor(float(sim.world.tick) / float(_contract_cycle_ticks(sim))))

func _near_contract_board(sim: Simulation, pid: String) -> bool:
	var player: Dictionary = sim.world.players.get(pid, {})
	if player.is_empty(): return false
	var pos: Vector3 = player.get("pos", Vector3.ZERO)
	var map_id := int(player.get("map_id", 1))
	for sid in sim.world.structures:
		var structure: Dictionary = sim.world.structures[sid]
		if str(structure.get("building_id", "")) not in ["map_portal", "beacon", "contract_board"]:
			continue
		var board_map := int(structure.get("map_id", 1))
		if board_map != 0 and board_map != map_id: continue
		var board_pos: Vector3 = structure.get("pos", Vector3.ZERO)
		if Vector2(pos.x - board_pos.x, pos.z - board_pos.z).length() <= CONTRACT_BOARD_REACH:
			return true
	return false

func _contract_offer_ids(sim: Simulation, map_id: int) -> Array[String]:
	var catalog := _contract_catalog(sim)
	var ids: Array[String] = []
	var bounties: Array[String] = []   # "Wanted" bounties are always posted in addition to the rotating offers
	for raw_id in catalog:
		var definition: Dictionary = catalog[raw_id]
		if int(definition.get("map_id", -1)) == map_id:
			if (definition.get("tags", []) as Array).has("bounty"): bounties.append(str(raw_id))
			else: ids.append(str(raw_id))
	ids.sort()
	bounties.sort()
	var offers: Array[String] = []
	if ids.is_empty(): return bounties
	var cycle := _contract_cycle(sim)
	var start := posmod(map_id * 17 + cycle * 7, ids.size())
	var count := mini(_contract_offers_per_map(sim), ids.size())
	for offset in count:
		offers.append(ids[(start + offset) % ids.size()])
	offers.append_array(bounties)
	return offers

func _contract_board(sim: Simulation, pid: String, _cmd: Dictionary) -> Dictionary:
	if not _near_contract_board(sim, pid):
		return Simulation.fail("contract_board_too_far")
	var player: Dictionary = sim.world.players[pid]
	var map_id := int(player.get("map_id", 1))
	var cycle := _contract_cycle(sim)
	var offers := _contract_offer_ids(sim, map_id)
	var active: Dictionary = player.get("gl_contracts_active", {})
	var payload: Array = []
	var catalog := _contract_catalog(sim)
	for contract_id in offers:
		var definition: Dictionary = catalog.get(contract_id, {})
		payload.append({
			"id": contract_id,
			"name_key": str(definition.get("name_key", "")),
			"desc_key": str(definition.get("desc_key", "")),
			"tier": int(definition.get("tier", 1)),
			"min_level": int(definition.get("min_level", 1)),
			"objectives": definition.get("objectives", []).duplicate(true),
			"site": definition.get("site", {}).duplicate(true),
			"rewards": definition.get("rewards", {}).duplicate(true),
			"active": active.has(contract_id),
			"claimed_this_cycle": (player.get("gl_contract_history", {}) as Dictionary).has(contract_id) and (not bool(definition.get("repeatable", true)) or int(player.get("gl_contract_history", {}).get(contract_id, -1)) == cycle)
		})
	sim.emit_event({
		"type": "gl_contract_board",
		"player": pid,
		"map_id": map_id,
		"cycle": cycle,
		"refresh_ticks": (cycle + 1) * _contract_cycle_ticks(sim) - sim.world.tick,
		"active": active.duplicate(true),
		"offers": payload,
		"to": pid
	})
	return Simulation.ok()

func _contract_metric(player: Dictionary, objective: Dictionary) -> int:
	var kind := str(objective.get("type", ""))
	var key := str(objective.get("item", objective.get("recipe", objective.get("creature", objective.get("building", "")))))
	match kind:
		"gather": return int(player.get("gathered", {}).get(key, 0))
		"harvest": return int(player.get("harvested", {}).get(key, 0))
		"craft": return int(player.get("crafted", {}).get(key, 0))
		"kill": return int(player.get("kills", {}).get(key, 0))
		"tame": return int(player.get("tamed", {}).get(key, 0))
		"build": return int(player.get("built", {}).get(key, 0))
		"map":
			var map_key := str(int(objective.get("map_id", 1)))
			var visits: Dictionary = player.get("map_visits", {})
			if visits.has(map_key): return int(visits.get(map_key, 0))
			return 1 if bool(player.get("visited_maps", {}).get(map_key, false)) else 0
		"dungeon_clear":
			var cleared: Dictionary = player.get("dungeons_cleared", {})
			var total := 0
			for dungeon_id in cleared:
				if bool(cleared[dungeon_id]): total += 1
			return total
	return 0

func _contract_progress(player: Dictionary, objective: Dictionary, baseline: int) -> int:
	var current := _contract_metric(player, objective)
	return maxi(0, current - baseline)

func _contract_snapshot(player: Dictionary, definition: Dictionary) -> Array:
	var snapshot: Array = []
	for objective in definition.get("objectives", []):
		snapshot.append({
			"baseline": _contract_metric(player, objective),
			"progress": 0,
			"required": int(objective.get("count", 1))
		})
	return snapshot

func _contract_is_complete(state: Dictionary) -> bool:
	var progress: Array = state.get("progress", [])
	if progress.is_empty(): return false
	for objective_state in progress:
		if int(objective_state.get("progress", 0)) < int(objective_state.get("required", 1)):
			return false
	return true

func _near_contract_site(sim: Simulation, pid: String, state: Dictionary) -> bool:
	var site: Dictionary = state.get("site", {})
	if site.is_empty(): return false
	var player: Dictionary = sim.world.players.get(pid, {})
	if int(player.get("map_id", 1)) != int(state.get("map_id", player.get("map_id", 1))): return false
	var pos: Vector3 = player.get("pos", Vector3.ZERO)
	var target := Vector2(float(site.get("x", 0.0)), float(site.get("z", 0.0)))
	return Vector2(pos.x, pos.z).distance_to(target) <= float(site.get("radius", 10.0))

func _contract_accept(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	if not _near_contract_board(sim, pid):
		return Simulation.fail("contract_board_too_far")
	var player: Dictionary = sim.world.players[pid]
	var contract_id := str(cmd.get("contract_id", ""))
	var map_id := int(player.get("map_id", 1))
	if not _contract_offer_ids(sim, map_id).has(contract_id):
		return Simulation.fail("contract_not_offered")
	var catalog := _contract_catalog(sim)
	if not catalog.has(contract_id): return Simulation.fail("contract_missing")
	var active: Dictionary = player.get("gl_contracts_active", {})
	if active.has(contract_id): return Simulation.fail("contract_already_active")
	if active.size() >= _contract_active_limit(sim): return Simulation.fail("contract_slots_full")
	var cycle := _contract_cycle(sim)
	var history: Dictionary = player.get("gl_contract_history", {})
	if history.has(contract_id) and (not bool(catalog[contract_id].get("repeatable", true)) or int(history.get(contract_id, -1)) == cycle):
		return Simulation.fail("contract_already_claimed")
	var definition: Dictionary = catalog[contract_id]
	if int(player.get("level", 1)) < int(definition.get("min_level", 1)):
		return Simulation.fail("contract_level_too_low")
	var state := {
		"contract_id": contract_id,
		"map_id": map_id,
		"accepted_tick": sim.world.tick,
		"accepted_cycle": cycle,
		"progress": _contract_snapshot(player, definition),
		"site": definition.get("site", {}).duplicate(true),
		"at_site": false,
		"complete": false
	}
	active[contract_id] = state
	player["gl_contracts_active"] = active
	sim.emit_event({"type": Ids.EVT_PLAYER_STATE, "player": pid, "fields": {"gl_contracts_active": active.duplicate(true)}, "to": pid})
	sim.emit_event({"type": "gl_contract_accepted", "player": pid, "contract_id": contract_id, "state": state.duplicate(true), "to": pid})
	return Simulation.ok()

func _contract_claim(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var player: Dictionary = sim.world.players[pid]
	var contract_id := str(cmd.get("contract_id", ""))
	var active: Dictionary = player.get("gl_contracts_active", {})
	if not active.has(contract_id): return Simulation.fail("contract_not_active")
	var state: Dictionary = active[contract_id]
	if not _near_contract_site(sim, pid, state): return Simulation.fail("contract_not_at_site")
	if not bool(state.get("complete", false)): return Simulation.fail("contract_not_complete")
	var definition: Dictionary = _contract_catalog(sim).get(contract_id, {})
	if definition.is_empty(): return Simulation.fail("contract_missing")
	var rewards: Dictionary = definition.get("rewards", {})
	var items: Dictionary = rewards.get("items", {})
	var gained: Dictionary = {}
	for item_id in items:
		var amount := maxi(0, int(items[item_id]))
		if amount <= 0: continue
		InventoryOps.add(player["inv"], str(item_id), amount)
		gained[str(item_id)] = amount
	var xp := maxi(0, int(rewards.get("xp", 0)))
	player["xp"] = int(player.get("xp", 0)) + xp
	SkillSystem.add_xp(player, "survival", xp)
	var history: Dictionary = player.get("gl_contract_history", {})
	history[contract_id] = _contract_cycle(sim) if bool(definition.get("repeatable", true)) else -1
	player["gl_contract_history"] = history
	active.erase(contract_id)
	player["gl_contracts_active"] = active
	if not gained.is_empty(): _emit_inv(sim, pid, player, gained)
	sim.emit_event({"type": Ids.EVT_PLAYER_STATE, "player": pid, "fields": {"gl_contracts_active": active.duplicate(true), "gl_contract_history": history.duplicate(true)}, "to": pid})
	sim.emit_event({"type": "gl_contract_claimed", "player": pid, "contract_id": contract_id, "rewards": rewards.duplicate(true), "to": pid})
	return Simulation.ok()

func _contract_abandon(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var player: Dictionary = sim.world.players[pid]
	var contract_id := str(cmd.get("contract_id", ""))
	var active: Dictionary = player.get("gl_contracts_active", {})
	if not active.has(contract_id): return Simulation.fail("contract_not_active")
	active.erase(contract_id)
	player["gl_contracts_active"] = active
	sim.emit_event({"type": Ids.EVT_PLAYER_STATE, "player": pid, "fields": {"gl_contracts_active": active.duplicate(true)}, "to": pid})
	sim.emit_event({"type": "gl_contract_abandoned", "player": pid, "contract_id": contract_id, "to": pid})
	return Simulation.ok()

func _tick_contracts(sim: Simulation) -> void:
	var catalog := _contract_catalog(sim)
	if catalog.is_empty(): return
	for pid in sim.world.players:
		var player: Dictionary = sim.world.players[pid]
		var active: Dictionary = player.get("gl_contracts_active", {})
		if active.is_empty(): continue
		var changed := false
		for contract_id in active.keys():
			var state: Dictionary = active[contract_id]
			var definition: Dictionary = catalog.get(str(contract_id), {})
			var objectives: Array = definition.get("objectives", [])
			var progress: Array = state.get("progress", [])
			var objectives_complete := not objectives.is_empty() and objectives.size() == progress.size()
			for index in mini(objectives.size(), progress.size()):
				var objective: Dictionary = objectives[index]
				var objective_state: Dictionary = progress[index]
				var value := _contract_progress(player, objective, int(objective_state.get("baseline", 0)))
				var required := int(objective_state.get("required", objective.get("count", 1)))
				var next_progress := mini(required, value)
				if next_progress != int(objective_state.get("progress", 0)):
					objective_state["progress"] = next_progress
					progress[index] = objective_state
					changed = true
				if next_progress < required:
					objectives_complete = false
			var at_site := _near_contract_site(sim, str(pid), state)
			if bool(state.get("at_site", false)) != at_site:
				state["at_site"] = at_site
				changed = true
			var complete := objectives_complete and at_site
			if bool(state.get("complete", false)) != complete:
				state["complete"] = complete
				changed = true
			state["progress"] = progress
			active[contract_id] = state
		if changed:
			player["gl_contracts_active"] = active
			sim.emit_event({"type": Ids.EVT_PLAYER_STATE, "player": str(pid), "fields": {"gl_contracts_active": active.duplicate(true)}, "to": str(pid)})
			sim.emit_event({"type": "gl_contract_progress", "player": str(pid), "active": active.duplicate(true), "to": str(pid)})

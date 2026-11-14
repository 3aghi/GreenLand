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

func tick(sim: Simulation, _dt: float) -> void:
	if sim.world.tick % 20 != 0: return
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
	var loot := {"gold_coin": sim.rng.randi_range(8, 18), "iron_ore": sim.rng.randi_range(2, 5)}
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

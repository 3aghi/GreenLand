# STATUS: DONE
# PHASE: 1
# DEPENDS: sim/building_rules.gd, sim/inventory_ops.gd
# SPEC: Server-authoritative placement/removal, ownership, costs and garden production.
# API: func setup(sim: Simulation) -> void
class_name BuildingSystem
extends SimSystem

func setup(sim: Simulation) -> void:
	sim.register_command(Ids.CMD_PLACE_STRUCTURE, _cmd_place)
	sim.register_command(Ids.CMD_REMOVE_STRUCTURE, _cmd_remove)
	sim.register_command(Ids.CMD_INTERACT, _cmd_interact)

func tick(sim: Simulation, _dt: float) -> void:
	if sim.world.tick % Simulation.TICK_RATE != 0: return
	for sid in sim.world.structures:
		var structure: Dictionary = sim.world.structures[sid]
		var def := sim.data.get_def("buildings", str(structure.get("building_id", "")))
		var produced := str(def.get("produces", ""))
		if produced.is_empty(): continue
		var interval := maxi(1, int(float(def.get("interval_s", 25.0)) * Simulation.TICK_RATE))
		if sim.world.tick - int(structure.get("last_produce_tick", structure.get("born_tick", 0))) >= interval:
			structure["harvest"] = int(structure.get("harvest", 0)) + 1
			structure["last_produce_tick"] = sim.world.tick

func _cmd_place(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var building_id := str(cmd.get("building_id", ""))
	var def := sim.data.get_def("buildings", building_id)
	if def.is_empty(): return Simulation.fail("unknown_building")
	if def.has("vessel"): return Simulation.fail("use_kit")      # vessels are deployed from kits (VesselSystem)
	var pos: Vector3 = cmd.get("pos", Vector3.ZERO)
	var yaw := float(cmd.get("yaw", 0.0))
	var player: Dictionary = sim.world.players[pid]
	if bool(def.get("blueprint", false)) and not (player.get("blueprints", []) as Array).has(building_id): return Simulation.fail("blueprint_required")
	if _flat_distance(player.get("pos", Vector3.ZERO), pos) > Rules.BUILD_REACH: return Simulation.fail("too_far")
	var snapped := BuildingRules.snap(sim.world, sim.data, building_id, pos, yaw)
	pos = snapped.pos
	yaw = float(snapped.yaw)
	# Building on a vessel's deck: house pieces, beds and chests ride along with the ship.
	var deck := VesselDeck.vessel_at(sim.world.structures, sim.data, cmd.get("pos", Vector3.ZERO).x, cmd.get("pos", Vector3.ZERO).z, float(player.get("pos", Vector3.ZERO).y))
	if not deck.is_empty():
		if str(deck.get("owner", "")) != pid: return Simulation.fail("not_owner")
		if VesselSystem.attached(sim, str(deck["id"])).size() >= VesselSystem.deck_capacity(sim, deck): return Simulation.fail("deck_full")
		pos = Vector3(pos.x, VesselDeck.deck_y(deck), pos.z)
		var on_deck := BuildingRules.can_place_on_deck(sim.world, sim.data, building_id, pos)
		if not bool(on_deck.ok): return Simulation.fail(str(on_deck.error))
	else:
		var placement := BuildingRules.can_place(sim.world, sim.data, building_id, pos, yaw)
		if not bool(placement.ok): return Simulation.fail(str(placement.error))
	var cost: Dictionary = def.get("cost", {})
	if not InventoryOps.has_all(player["inv"], cost): return Simulation.fail("missing_materials")
	InventoryOps.take_all(player["inv"], cost)
	var id := sim.world.new_id("s")
	var structure := {"id": id, "building_id": building_id, "type": building_id, "owner": pid, "pos": pos, "yaw": yaw, "hp": 100, "born_tick": sim.world.tick, "last_produce_tick": sim.world.tick, "harvest": 0, "map_id": int(player.get("map_id", 1))}
	if not deck.is_empty():
		structure["vessel"] = str(deck["id"])
		structure["vessel_local"] = VesselDeck.to_local(deck, pos)
		structure["vessel_yaw"] = yaw - float(deck.get("yaw", 0.0))
	sim.world.structures[id] = structure
	var built: Dictionary = player.get("built", {})
	built[building_id] = int(built.get(building_id, 0)) + 1
	player["built"] = built
	sim.emit_event({"type": Ids.EVT_STRUCTURE_PLACED, "structure": structure.duplicate(true)})
	_emit_inventory(sim, pid, player)
	return Simulation.ok()

func _cmd_remove(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var sid := str(cmd.get("structure_id", ""))
	if not sim.world.structures.has(sid): return Simulation.fail("no_such_structure")
	var structure: Dictionary = sim.world.structures[sid]
	if str(structure.get("owner", "")) != pid: return Simulation.fail("not_owner")
	var def := sim.data.get_def("buildings", str(structure.get("building_id", "")))
	if def.has("vessel"): return Simulation.fail("use_pickup")
	var refund: Dictionary = {}
	for item_id in def.get("cost", {}):
		var amount := int(floor(float(def["cost"][item_id]) * 0.5))
		if amount > 0:
			InventoryOps.add(sim.world.players[pid]["inv"], str(item_id), amount)
			refund[item_id] = amount
	sim.world.structures.erase(sid)
	sim.emit_event({"type": Ids.EVT_STRUCTURE_REMOVED, "structure": sid, "pos": structure.get("pos", Vector3.ZERO)})
	_emit_inventory(sim, pid, sim.world.players[pid])
	return Simulation.ok()

func _emit_inventory(sim: Simulation, pid: String, player: Dictionary) -> void:
	sim.emit_event({"type": Ids.EVT_INVENTORY, "player": pid, "inv": player["inv"].duplicate(true), "hotbar": player.get("hotbar", []).duplicate(true), "to": pid})

func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func _cmd_interact(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var sid := str(cmd.get("structure_id", ""))
	if not sim.world.structures.has(sid): return Simulation.fail("no_such_structure")
	var structure: Dictionary = sim.world.structures[sid]
	var player: Dictionary = sim.world.players[pid]
	var def := sim.data.get_def("buildings", str(structure.get("building_id", "")))
	if _flat_distance(player.get("pos", Vector3.ZERO), structure.get("pos", Vector3.ZERO)) > Rules.INTERACT_REACH + (float(def.get("vessel", {}).get("radius", 0.0)) if def.has("vessel") else 0.0):
		return Simulation.fail("too_far")
	if def.has("vessel"): return VesselSystem.interact(sim, pid, structure)
	if int(def.get("crop_plots", 0)) > 0: return FarmingSystem.interact(sim, pid, structure)
	if bool(def.get("rune_table", false)):
		sim.emit_event({"type": "EVT_RUNE_TABLE", "player": pid, "to": pid})
		return Simulation.ok()
	if str(structure.get("building_id", "")) == "anvil":
		sim.emit_event({"type": "EVT_ANVIL", "player": pid, "to": pid})
		return Simulation.ok()
	if bool(def.get("beacon", false)): return BeaconSystem.open_menu(sim, pid, structure)
	if str(structure.get("building_id", "")) == "boat_dock": return SeaTravelSystem.interact_dock(sim, pid, structure)
	if str(structure.get("building_id", "")) == "dungeon_door": return DungeonSystem.advance(sim, pid)
	if str(structure.get("building_id", "")) == "dungeon_exit": return DungeonSystem.leave(sim, pid)
	if str(structure.get("building_id", "")) == "dungeon_entrance":
		sim.emit_event({"type": "toast", "player": pid, "text": "toast.ruins_enter", "args": [], "to": pid})
		# Direct enter via dungeon system command path
		var ds := DungeonSystem.new()
		return ds._cmd_enter(sim, pid, {})
	if str(structure.get("building_id", "")) == "map_portal" or str(def.get("map_portal", "")) != "":
		sim.emit_event({"type": "EVT_MAP_MENU", "player": pid, "from_map": int(player.get("map_id", 1)), "target_map": int(structure.get("target_map", 0)), "to": pid})
		return Simulation.ok()
	if bool(def.get("shop", false)) or str(structure.get("shop_id", "")) != "":
		var shop_id := str(structure.get("shop_id", def.get("shop_id", "portal_vendor")))
		sim.emit_event({"type": "EVT_SHOP_OPEN", "player": pid, "shop_id": shop_id, "to": pid})
		return Simulation.ok()
	# Utopia-style sleeping bag / bed: bind respawn point
	if bool(def.get("respawn", false)) and bool(def.get("bind_on_interact", false)):
		if str(structure.get("owner", "")) != pid and not str(structure.get("owner", "")).is_empty():
			return Simulation.fail("not_owner")
		player["respawn_id"] = sid
		sim.emit_event({"type": Ids.EVT_PLAYER_STATE, "player": pid, "fields": {"respawn_id": sid}, "to": pid})
		sim.emit_event({"type": "toast", "player": pid, "text": "toast.respawn_set", "args": [], "to": pid})
		return Simulation.ok({"bound": sid})
	if str(structure.get("building_id", "")) == "storage_chest":
		if str(structure.get("owner", "")) != pid: return Simulation.fail("not_owner")
		sim.emit_event({"type": Ids.EVT_STORAGE_OPEN, "player": pid, "structure": sid, "inv": (structure.get("inv", {}) as Dictionary).duplicate(true), "to": pid})
		return Simulation.ok({"storage": sid})
	var produced := str(def.get("produces", ""))
	var amount := int(structure.get("harvest", 0))
	if produced.is_empty() or amount <= 0:
		# Nothing to collect: the owner gets the structure menu (demolish for a 50% refund) instead of a dead end.
		if str(structure.get("owner", "")) == pid:
			sim.emit_event({"type": Ids.EVT_STRUCTURE_MENU, "player": pid, "structure": sid, "to": pid})
			return Simulation.ok({"menu": sid})
		return Simulation.fail("nothing_to_collect")
	InventoryOps.add(player["inv"], produced, amount)
	structure["harvest"] = 0
	_emit_inventory(sim, pid, player)
	return Simulation.ok()

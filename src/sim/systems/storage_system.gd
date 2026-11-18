# STATUS: DONE
# PHASE: 1
# DEPENDS: sim/systems/building_system.gd
# SPEC: Owner-only chest transfers with reach and slot capacity validation.
# API: func setup(sim: Simulation) -> void
class_name StorageSystem
extends SimSystem

func setup(sim: Simulation) -> void:
	sim.register_command(Ids.CMD_STORAGE_PUT, _cmd_put)
	sim.register_command(Ids.CMD_STORAGE_TAKE, _cmd_take)

func _cmd_put(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var chest := _get_chest(sim, pid, cmd)
	if not bool(chest.get("ok", false)): return Simulation.fail(str(chest.get("error", "bad_chest")))
	var structure: Dictionary = chest.structure
	var item_id := str(cmd.get("item", ""))
	var count := int(cmd.get("count", 1))
	if not sim.data.has_def("items", item_id): return Simulation.fail("unknown_item")
	if count < 1 or count > 99: return Simulation.fail("bad_amount")
	var player: Dictionary = sim.world.players[pid]
	if not InventoryOps.remove(player["inv"], item_id, count): return Simulation.fail("missing_item")
	var inv: Dictionary = structure.get("inv", {})
	if not inv.has(item_id) and inv.size() >= int(sim.data.get_def("buildings", str(structure.get("building_id", "storage_chest"))).get("slots", 24)):
		InventoryOps.add(player["inv"], item_id, count)
		return Simulation.fail("storage_full")
	InventoryOps.add(inv, item_id, count)
	structure["inv"] = inv
	_emit(sim, pid, player, str(structure.id), inv)
	return Simulation.ok()

func _cmd_take(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var chest := _get_chest(sim, pid, cmd)
	if not bool(chest.get("ok", false)): return Simulation.fail(str(chest.get("error", "bad_chest")))
	var structure: Dictionary = chest.structure
	var item_id := str(cmd.get("item", ""))
	var count := int(cmd.get("count", 1))
	if count < 1 or count > 99: return Simulation.fail("bad_amount")
	var inv: Dictionary = structure.get("inv", {})
	if not InventoryOps.remove(inv, item_id, count): return Simulation.fail("missing_item")
	var player: Dictionary = sim.world.players[pid]
	InventoryOps.add(player["inv"], item_id, count)
	structure["inv"] = inv
	_emit(sim, pid, player, str(structure.id), inv)
	return Simulation.ok()

func _get_chest(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var sid := str(cmd.get("structure_id", ""))
	if not sim.world.structures.has(sid): return {"ok": false, "error": "no_such_structure"}
	var structure: Dictionary = sim.world.structures[sid]
	var sdef := sim.data.get_def("buildings", str(structure.get("building_id", "")))
	if str(structure.get("building_id", "")) != "storage_chest" and not (sdef.has("vessel") and int(sdef.get("slots", 0)) > 0): return {"ok": false, "error": "not_storage"}
	if str(structure.get("owner", "")) != pid: return {"ok": false, "error": "not_owner"}
	var player: Dictionary = sim.world.players[pid]
	var a: Vector3 = player.get("pos", Vector3.ZERO)
	var b: Vector3 = structure.get("pos", Vector3.ZERO)
	if Vector2(a.x - b.x, a.z - b.z).length() > Rules.INTERACT_REACH + float(sdef.get("vessel", {}).get("radius", 0.0)): return {"ok": false, "error": "too_far"}
	return {"ok": true, "structure": structure}

func _emit(sim: Simulation, pid: String, player: Dictionary, sid: String, inv: Dictionary) -> void:
	sim.emit_event({"type": Ids.EVT_STORAGE, "structure": sid, "inv": inv.duplicate(true), "to": pid})
	sim.emit_event({"type": Ids.EVT_INVENTORY, "player": pid, "inv": player["inv"].duplicate(true), "hotbar": player.get("hotbar", []).duplicate(true), "to": pid})

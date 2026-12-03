# STATUS: DONE
# PHASE: 9
# DEPENDS: combat_system.gd, survival_system.gd (death bags), inventory_ops.gd
# SPEC: Things that die leave their loot on the ground instead of teleporting it into a pocket.
#   A creature killed by a player drops a loot pile at its body. The killer has RESERVE_S seconds to take it;
#   after that any player (or AI) standing next to it can. Unclaimed piles vanish after LIFETIME_S.
#   CMD_TAKE_LOOT {pile_id}: reach + map + reservation checks, atomic transfer, pile removed, mirrored to clients
#   through flags.loot_piles (world_state_changed / mirror_flags, like death bags).
class_name LootPileSystem
extends SimSystem

const FLAG := "loot_piles"
const RESERVE_S := 15.0
const LIFETIME_S := 600.0
const BAG_OPEN_S := 600.0                    # a death bag becomes free for anyone after this long

func setup(sim: Simulation) -> void:
	sim.register_command(Ids.CMD_TAKE_LOOT, _cmd_take)

## Creates a pile; returns its id ("" when there is nothing to drop).
static func spawn_pile(sim: Simulation, pos: Vector3, map_id: int, inv: Dictionary, owner: String, source: String) -> String:
	var contents := {}
	for item_id in inv:
		if int(inv[item_id]) > 0: contents[str(item_id)] = int(inv[item_id])
	if contents.is_empty(): return ""
	var id := sim.world.new_id("pile")
	var piles: Dictionary = sim.world.flags.get(FLAG, {})
	piles[id] = {"id": id, "pos": pos, "map_id": map_id, "inv": contents, "owner": owner, "source": source,
		"created_tick": sim.world.tick, "reserved_until": sim.world.tick + int(RESERVE_S * Simulation.TICK_RATE),
		"expires_tick": sim.world.tick + int(LIFETIME_S * Simulation.TICK_RATE)}
	sim.world.flags[FLAG] = piles
	_publish(sim, piles)
	return id

## Recovered arrows pile up: one stack per shooter within 2.5 m instead of a pile per arrow.
static func add_to_nearby(sim: Simulation, pos: Vector3, map_id: int, item_id: String, count: int, owner: String, source: String) -> void:
	var piles: Dictionary = sim.world.flags.get(FLAG, {})
	for id in piles:
		var pile: Dictionary = piles[id]
		if str(pile.get("source", "")) != source or str(pile.get("owner", "")) != owner or int(pile.get("map_id", 1)) != map_id: continue
		var pp: Vector3 = pile.get("pos", Vector3.ZERO)
		if Vector2(pp.x - pos.x, pp.z - pos.z).length() > 2.5: continue
		var inv: Dictionary = pile["inv"]
		inv[item_id] = int(inv.get(item_id, 0)) + count
		pile["expires_tick"] = sim.world.tick + int(LIFETIME_S * Simulation.TICK_RATE)
		_publish(sim, piles)
		return
	spawn_pile(sim, pos, map_id, {item_id: count}, owner, source)

static func _publish(sim: Simulation, piles: Dictionary) -> void:
	sim.emit_event({"type": "world_state_changed", "mirror_flags": {FLAG: piles.duplicate(true)}})

## Pure rule: may this player take the pile right now? Returns "" when yes, else a fail code.
static func can_take(pile: Dictionary, pid: String, tick: int) -> String:
	var owner := str(pile.get("owner", ""))
	if owner != "" and owner != pid and tick < int(pile.get("reserved_until", 0)): return "reserved"
	return ""

func _cmd_take(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var piles: Dictionary = sim.world.flags.get(FLAG, {})
	var pile_id := str(cmd.get("pile_id", ""))
	if not piles.has(pile_id): return Simulation.fail("already_taken")
	var pile: Dictionary = piles[pile_id]
	var player: Dictionary = sim.world.players[pid]
	if int(pile.get("map_id", 1)) != int(player.get("map_id", 1)): return Simulation.fail("wrong_map")
	var pp: Vector3 = player.get("pos", Vector3.ZERO)
	var lp: Vector3 = pile.get("pos", Vector3.ZERO)
	if Vector2(pp.x - lp.x, pp.z - lp.z).length() > Rules.INTERACT_REACH + 1.0: return Simulation.fail("too_far")
	var why := can_take(pile, pid, sim.world.tick)
	if why != "": return Simulation.fail(why)
	var contents: Dictionary = (pile["inv"] as Dictionary).duplicate(true)
	for item_id in contents: InventoryOps.add(player["inv"], str(item_id), int(contents[item_id]))
	piles.erase(pile_id)
	sim.world.flags[FLAG] = piles
	_publish(sim, piles)
	sim.emit_event({"type": Ids.EVT_INVENTORY, "player": pid, "inv": player["inv"].duplicate(true), "hotbar": player.get("hotbar", []).duplicate(true), "to": pid})
	sim.emit_event({"type": "loot_taken", "player": pid, "pile": pile_id, "items": contents, "to": pid})
	return Simulation.ok({"taken": contents, "pile_id": pile_id})

func tick(sim: Simulation, _dt: float) -> void:
	if sim.world.tick % 40 != 0: return
	var piles: Dictionary = sim.world.flags.get(FLAG, {})
	if piles.is_empty(): return
	var gone: Array = []
	for id in piles:
		if sim.world.tick >= int((piles[id] as Dictionary).get("expires_tick", 0)): gone.append(id)
	if gone.is_empty(): return
	for id in gone: piles.erase(id)
	sim.world.flags[FLAG] = piles
	_publish(sim, piles)

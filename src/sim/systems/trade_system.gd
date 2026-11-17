# STATUS: DONE
# PHASE: 2
# DEPENDS: sim/simulation.gd, sim/inventory_ops.gd
# SPEC: Host-authoritative shop buying/selling using coin items and proximity to NPC vendors.
class_name TradeSystem
extends SimSystem

const TRADE_REACH := 5.0

func setup(sim: Simulation) -> void:
	sim.register_command(Ids.CMD_SHOP_BUY, _cmd_buy)
	sim.register_command(Ids.CMD_SHOP_SELL, _cmd_sell)

func _cmd_buy(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var shop_id := str(cmd.get("shop_id", ""))
	var item_id := str(cmd.get("item_id", ""))
	var count := clampi(int(cmd.get("count", 1)), 1, 99)
	var shop := sim.data.get_def("shops", shop_id)
	if shop.is_empty() or not shop.get("sells", {}).has(item_id): return Simulation.fail("not_for_sale")
	if not _near_shop(sim, pid, shop_id): return Simulation.fail("too_far")
	var price := int(shop["sells"][item_id]) * count
	var player: Dictionary = sim.world.players[pid]
	if InventoryOps.count(player["inv"], "coin") < price: return Simulation.fail("not_enough_coins")
	InventoryOps.remove(player["inv"], "coin", price)
	InventoryOps.add(player["inv"], item_id, count)
	_emit_inventory(sim, pid, player)
	return Simulation.ok()

func _cmd_sell(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var shop_id := str(cmd.get("shop_id", ""))
	var item_id := str(cmd.get("item_id", ""))
	var count := clampi(int(cmd.get("count", 1)), 1, 99)
	var shop := sim.data.get_def("shops", shop_id)
	if shop.is_empty() or not shop.get("buys", {}).has(item_id): return Simulation.fail("not_wanted")
	if not _near_shop(sim, pid, shop_id): return Simulation.fail("too_far")
	var player: Dictionary = sim.world.players[pid]
	if not InventoryOps.remove(player["inv"], item_id, count): return Simulation.fail("missing_item")
	InventoryOps.add(player["inv"], "coin", int(shop["buys"][item_id]) * count)
	_emit_inventory(sim, pid, player)
	return Simulation.ok()

func _near_shop(sim: Simulation, pid: String, shop_id: String) -> bool:
	var npcs: Dictionary = sim.world.flags.get("npcs", {})
	for npc_id in npcs:
		var npc: Dictionary = npcs[npc_id]
		if str(npc.get("shop_id", "")) != shop_id: continue
		var player: Dictionary = sim.world.players[pid]
		var a: Vector3 = player.get("pos", Vector3.ZERO)
		var b: Vector3 = npc.get("pos", Vector3.ZERO)
		if Vector2(a.x - b.x, a.z - b.z).length() <= TRADE_REACH: return true   # several stalls can share a shop
	return false

func _emit_inventory(sim: Simulation, pid: String, player: Dictionary) -> void:
	sim.emit_event({"type": Ids.EVT_INVENTORY, "player": pid, "inv": player["inv"].duplicate(true), "hotbar": player.get("hotbar", []).duplicate(true), "to": pid})

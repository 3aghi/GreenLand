# STATUS: DONE
# SPEC: The online player market ("بازار آنلاین"). Anyone (human or AI) lists items from their bag at a price of their own choosing
#   (unit price in bronze; the wallet shows gold/silver/bronze), and anyone can buy from anywhere - no shop stall needed.
#   Items are held in escrow while listed; a sale pays the seller at once (seller may be offline or an AI). Server-authoritative.
#   State: world.flags["market"] = {"next_id": n, "listings": {id: {id, seller, seller_name, item, count, price, tick}}}, mirrored to clients.
class_name MarketSystem
extends SimSystem

const FEE_PERCENT := 5          # of each sale, taken from the seller (0 below 20 bronze)
const MAX_LISTINGS_PER_PLAYER := 12
const MAX_PRICE := 100000000          # 10,000 gold in bronze: a sanity cap, not a game rule
const KEY := "market"

func setup(sim: Simulation) -> void:
	sim.register_command(Ids.CMD_MARKET_LIST, _cmd_list)
	sim.register_command(Ids.CMD_MARKET_BUY, _cmd_buy)
	sim.register_command(Ids.CMD_MARKET_CANCEL, _cmd_cancel)

func tick(sim: Simulation, _dt: float) -> void:
	if sim.world.tick % 100 != 0: return
	var owed: Dictionary = state(sim).get("owed", {})
	for who in owed.keys():
		if sim.world.players.has(who):
			Currency.give(sim.world.players[who]["inv"], int(owed[who]))
			owed.erase(who)

static func last_price(sim: Simulation, item: String) -> int:
	return int(state(sim).get("last", {}).get(item, 0))

static func state(sim: Simulation) -> Dictionary:
	if not sim.world.flags.has(KEY):
		sim.world.flags[KEY] = {"next_id": 1, "listings": {}}
	return sim.world.flags[KEY]

static func listings(sim: Simulation) -> Dictionary:
	return state(sim)["listings"]

## Typical value of an item in bronze: the cheapest NPC sell price, else twice the best NPC buy price, else by rarity.
static func base_value(sim: Simulation, item: String) -> int:
	return AiTrade.base_price(sim, item)

func _cmd_list(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var item := str(cmd.get("item_id", ""))
	var count := clampi(int(cmd.get("count", 1)), 1, 9999)
	var price := int(cmd.get("price", 0))
	if sim.data.get_def("items", item).is_empty() or Currency.is_currency(item): return Simulation.fail("bad_item")
	if price < 1 or price > MAX_PRICE: return Simulation.fail("bad_price")
	var player: Dictionary = sim.world.players[pid]
	var mine := 0
	for id in listings(sim):
		if str(listings(sim)[id]["seller"]) == pid: mine += 1
	if mine >= MAX_LISTINGS_PER_PLAYER: return Simulation.fail("too_many_listings")
	if not InventoryOps.remove(player["inv"], item, count): return Simulation.fail("missing_item")
	var st := state(sim)
	var id := str(int(st["next_id"]))
	st["next_id"] = int(st["next_id"]) + 1
	st["listings"][id] = {"id": id, "seller": pid, "seller_name": str(player.get("name", pid)), "item": item, "count": count, "price": price, "tick": sim.world.tick}
	_sync(sim, [pid])
	return Simulation.ok({"listing": id})

func _cmd_buy(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var id := str(cmd.get("listing_id", ""))
	var all := listings(sim)
	if not all.has(id): return Simulation.fail("no_such_listing")
	var l: Dictionary = all[id]
	var seller := str(l["seller"])
	if seller == pid: return Simulation.fail("own_listing")
	var n := clampi(int(cmd.get("count", l["count"])), 1, int(l["count"]))
	var cost := n * int(l["price"])
	var buyer: Dictionary = sim.world.players[pid]
	if not Currency.pay(buyer["inv"], cost): return Simulation.fail("not_enough_coins")
	InventoryOps.add(buyer["inv"], str(l["item"]), n)
	var fee := cost * FEE_PERCENT / 100          # market fee: a coin sink so 100-gold AI wallets do not inflate forever
	var payout := cost - fee
	if sim.world.players.has(seller):
		Currency.give(sim.world.players[seller]["inv"], payout)
	else:
		var owed: Dictionary = state(sim).get("owed", {})
		owed[seller] = int(owed.get(seller, 0)) + payout          # seller left the world: the money waits for them
		state(sim)["owed"] = owed
	l["count"] = int(l["count"]) - n
	if int(l["count"]) <= 0: all.erase(id)
	var sales := int(state(sim).get("sales", 0)) + 1
	state(sim)["sales"] = sales
	var last: Dictionary = state(sim).get("last", {})          # most recent unit price per item (bronze), shown in the market UI
	last[str(l["item"])] = int(l["price"])
	state(sim)["last"] = last
	sim.emit_event({"type": "market_sale", "player": pid, "seller": seller, "item": str(l["item"]), "count": n, "cost": cost, "fee": fee, "to": pid})
	_sync(sim, [pid, seller])
	return Simulation.ok({"cost": cost, "fee": fee})

func _cmd_cancel(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var id := str(cmd.get("listing_id", ""))
	var all := listings(sim)
	if not all.has(id): return Simulation.fail("no_such_listing")
	var l: Dictionary = all[id]
	if str(l["seller"]) != pid: return Simulation.fail("not_owner")
	InventoryOps.add(sim.world.players[pid]["inv"], str(l["item"]), int(l["count"]))
	all.erase(id)
	_sync(sim, [pid])
	return Simulation.ok()

## Humans get fresh bags and the market snapshot (small: bounded by 12 listings per player).
func _sync(sim: Simulation, who: Array) -> void:
	for w in who:
		var pid := str(w)
		if sim.world.players.has(pid) and not bool(sim.world.players[pid].get("is_ai", false)):
			var p: Dictionary = sim.world.players[pid]
			sim.emit_event({"type": Ids.EVT_INVENTORY, "player": pid, "inv": p["inv"].duplicate(true), "hotbar": p.get("hotbar", []).duplicate(true), "to": pid})
	sim.emit_event({"type": "world_state_changed", "mirror_flags": {KEY: (state(sim)["listings"] as Dictionary).duplicate(true)}})

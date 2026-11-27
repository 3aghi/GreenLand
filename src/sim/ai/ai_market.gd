# STATUS: DONE
# SPEC: How an AI player uses the online market like a person would: it starts rich (100 gold), lists what it does not need at a
#   price it chose (greedy ones ask more), buys useful or cheap items from anyone (human listings included), flips bargains and
#   lowers the price of things that do not sell. Acts only through market commands; one action per call.
class_name AiMarket
extends RefCounted

const START_GOLD := 100
const EVERY_TICKS := 20 * 40               # about one market action per 40 s per AI
const STALE_TICKS := 20 * 60 * 8           # an unsold listing is repriced after 8 minutes
const MATERIAL_KEEP := {"wood": 12, "stone": 8, "fiber": 6, "plank": 6, "stick": 4, "iron_ingot": 2, "copper_ingot": 2}

## Every AI player begins with 100 gold coins (a person-sized fortune: 1,000,000 bronze). Done once per player.
static func endow(player: Dictionary) -> void:
	if bool(player.get("market_endowed", false)): return
	player["market_endowed"] = true
	Currency.give(player["inv"], START_GOLD * Currency.PER_GOLD)
	# Starter tamer's kit: the snare/collar recipes need rope+planks+workbench+skill, too deep a chain for a newcomer.
	for kit in ["petui_snare", "petui_collar"]:
		InventoryOps.add(player["inv"], kit, 2)

static func _greed(a: Dictionary) -> float:
	return float(a.get("traits", {}).get("greed", 50)) / 100.0

static func _keep(sim: Simulation, a: Dictionary, item: String) -> int:
	var d := sim.data.get_def("items", item)
	if Currency.is_currency(item) or str(d.get("slot", "")) != "": return 9999        # gear is worn or kept, never dumped
	if item in AiTrade.KEEP: return 9999
	if MATERIAL_KEEP.has(item): return int(MATERIAL_KEEP[item])
	if str(d.get("category", "")) in ["food", "consumable", "potion", "tool"]: return 3
	if item in (a.get("profile", {}).get("desired_items", []) as Array): return 2
	return 0

static func _wants(sim: Simulation, p: Dictionary, a: Dictionary, item: String) -> bool:
	var d := sim.data.get_def("items", item)
	var slot := str(d.get("slot", ""))
	if slot != "" and slot in AiBrain.GEAR_SLOTS:
		var equip: Dictionary = p.get("equip", {})
		var cur := AiBrain._score(sim.data.get_def("items", str(equip[slot])), slot) if equip.has(slot) else -1.0
		return AiBrain._score(d, slot) > cur
	var prof: Dictionary = a.get("profile", {})
	return item in (prof.get("desired_items", []) as Array) or item in (prof.get("focus_items", []) as Array)

static func step(sim: Simulation, pid: String, a: Dictionary) -> bool:
	if sim.world.tick < int(a.get("next_market", 0)): return false
	a["next_market"] = sim.world.tick + EVERY_TICKS + sim.rng.randi_range(0, 200)
	var p: Dictionary = sim.world.players[pid]
	if float(p.get("hp", 0.0)) <= 0.0: return false
	var all := MarketSystem.listings(sim)
	var disc: Dictionary = a.get("market_disc", {})
	a["market_disc"] = disc
	# 1. reprice stale listings of mine (pull them back; they are relisted cheaper below)
	for id in all.keys():
		var l: Dictionary = all[id]
		if str(l["seller"]) == pid and sim.world.tick - int(l["tick"]) > STALE_TICKS:
			disc[str(l["item"])] = maxf(0.55, float(disc.get(str(l["item"]), 1.0)) - 0.12)
			if bool(sim.submit(pid, {"type": Ids.CMD_MARKET_CANCEL, "listing_id": str(id)}).get("ok", false)): return true
	# 2. buy: the listing with the best deal that I want (or a clear bargain)
	var best_id := ""
	var best_gain := 0.0
	for id in all:
		var l: Dictionary = all[id]
		if str(l["seller"]) == pid: continue
		var item := str(l["item"])
		var fair := float(MarketSystem.base_value(sim, item))
		var price := float(l["price"])
		var limit := fair * (1.3 + (0.4 if _wants(sim, p, a, item) else 0.0))
		if not _wants(sim, p, a, item): limit = fair * (1.05 - _greed(a) * 0.1)               # unwanted: only if not above market, so I can flip it at my own ask
		if price > limit: continue
		if not Currency.can_afford(p["inv"], int(price)): continue
		var gain := (fair - price) / maxf(1.0, fair) + (0.5 if _wants(sim, p, a, item) else 0.0)
		if str(l["seller"]) != "" and not bool(sim.world.players.get(str(l["seller"]), {}).get("is_ai", false)): gain += 0.4   # people's goods are the interesting ones
		if gain > best_gain: best_gain = gain; best_id = str(id)
	if best_id != "":
		var l2: Dictionary = all[best_id]
		var afford := int(Currency.total(p["inv"]) / maxi(1, int(l2["price"])))
		var n := mini(int(l2["count"]), maxi(1, mini(afford, 20)))
		var r := sim.submit(pid, {"type": Ids.CMD_MARKET_BUY, "listing_id": best_id, "count": n})
		if bool(r.get("ok", false)):
			a["stats"]["market_buys"] = int(a["stats"].get("market_buys", 0)) + 1
			AiBrain._gear_up(sim, pid, a)
			return true
	# 3. sell: spare goods at my own price
	var mine := {}
	for id in all:
		if str(all[id]["seller"]) == pid: mine[str(all[id]["item"])] = true
	for item in p["inv"].keys():
		var it := str(item)
		var spare := InventoryOps.count(p["inv"], it) - _keep(sim, a, it)
		if spare <= 0 or mine.has(it): continue
		var fair2 := float(MarketSystem.base_value(sim, it))
		if fair2 * float(spare) < 3.0: continue
		var ask := roundi(fair2 * (1.0 + 0.1 + _greed(a) * 0.5) * float(disc.get(it, 1.0)))     # greedier AI asks more
		var r2 := sim.submit(pid, {"type": Ids.CMD_MARKET_LIST, "item_id": it, "count": spare, "price": maxi(1, ask)})
		if bool(r2.get("ok", false)):
			a["stats"]["market_lists"] = int(a["stats"].get("market_lists", 0)) + 1
			return true
	return false

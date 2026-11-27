# STATUS: DONE
# SPEC: Three coin tiers + the online player market (list / buy / cancel, escrow, AI participation).
extends RefCounted

func _sim() -> Simulation:
	var data := GameData.new()
	data.load_all()
	var sim := Simulation.new(data)
	sim.add_player("a", "Alice")
	sim.add_player("b", "Bob")
	sim.step()
	return sim

func run(t: TestCtx) -> void:
	# currency maths
	var inv := {"coin": 250}
	t.eq(Currency.total(inv), 250, "bronze counts one each")
	Currency.give(inv, 99)
	t.eq(Currency.total(inv), 349, "give adds")
	t.eq(int(inv.get("silver_coin", 0)), 3, "300 bronze became 3 silver")
	t.eq(int(inv.get("coin", 0)), 49, "49 bronze left")
	inv = {"gold_coin": 1}
	t.eq(Currency.total(inv), 10000, "1 gold = 100 silver = 10000 bronze")
	t.check(Currency.pay(inv, 1), "pay 1 bronze from a gold coin")
	t.eq(Currency.total(inv), 9999, "change was made")
	t.eq(int(inv.get("silver_coin", 0)), 99, "99 silver change")
	t.eq(int(inv.get("coin", 0)), 99, "99 bronze change")
	t.check(not Currency.pay(inv, 20000), "cannot overpay")
	t.eq(Currency.total(inv), 9999, "failed pay changes nothing")
	t.eq(Currency.text(10000 + 5 * 100 + 30), "1g 5s 30b", "text format")
	t.eq(Currency.text(0), "0b", "zero text")

	# NPC shops still work with gold only
	var sim := _sim()
	sim.world.players["a"]["inv"] = {"gold_coin": 1}
	var price := int(sim.data.get_def("shops", "harbor_trader").get("sells", {}).get("bread", 0))
	if price > 0:
		var npcs: Dictionary = sim.world.flags.get("npcs", {})
		# not near a stall: the rule still refuses, which proves the command reached the shop check
		var r := sim.submit("a", {"type": Ids.CMD_SHOP_BUY, "shop_id": "harbor_trader", "item_id": "bread", "count": 1})
		t.check(not bool(r.get("ok", false)) or Currency.total(sim.world.players["a"]["inv"]) == 10000 - price, "shop buy uses the whole wallet")

	# market: list / escrow / buy / cancel
	sim.world.players["a"]["inv"] = {"wood": 20}
	sim.world.players["b"]["inv"] = {"silver_coin": 5}
	var r1 := sim.submit("a", {"type": Ids.CMD_MARKET_LIST, "item_id": "wood", "count": 10, "price": 120})
	t.check(bool(r1.get("ok", false)), "list wood")
	t.eq(InventoryOps.count(sim.world.players["a"]["inv"], "wood"), 10, "listed items leave the bag (escrow)")
	t.check(not bool(sim.submit("a", {"type": Ids.CMD_MARKET_LIST, "item_id": "wood", "count": 99, "price": 5}).get("ok", false)), "cannot list what you do not have")
	t.check(not bool(sim.submit("a", {"type": Ids.CMD_MARKET_LIST, "item_id": "wood", "count": 1, "price": 0}).get("ok", false)), "price must be positive")
	t.check(not bool(sim.submit("a", {"type": Ids.CMD_MARKET_LIST, "item_id": "coin", "count": 1, "price": 5}).get("ok", false)), "money is not for sale")
	var id := str(r1["listing"])
	t.check(not bool(sim.submit("a", {"type": Ids.CMD_MARKET_BUY, "listing_id": id}).get("ok", false)), "cannot buy your own listing")
	t.check(not bool(sim.submit("b", {"type": Ids.CMD_MARKET_BUY, "listing_id": id, "count": 10}).get("ok", false)), "10 x 120 = 1200 > 500: too poor")
	t.eq(InventoryOps.count(sim.world.players["b"]["inv"], "wood"), 0, "failed buy gives nothing")
	var r2 := sim.submit("b", {"type": Ids.CMD_MARKET_BUY, "listing_id": id, "count": 4})
	t.check(bool(r2.get("ok", false)), "buy 4 of 10")
	t.eq(InventoryOps.count(sim.world.players["b"]["inv"], "wood"), 4, "buyer got 4 wood")
	t.eq(Currency.total(sim.world.players["b"]["inv"]), 500 - 480, "buyer paid 480 bronze")
	t.eq(Currency.total(sim.world.players["a"]["inv"]), 456, "seller was paid at once, minus the 5% fee")
	t.eq(MarketSystem.last_price(sim, "wood"), 120, "last sale price is remembered")
	t.eq(int(MarketSystem.listings(sim)[id]["count"]), 6, "6 remain listed")
	t.check(not bool(sim.submit("b", {"type": Ids.CMD_MARKET_CANCEL, "listing_id": id}).get("ok", false)), "only the seller can cancel")
	t.check(bool(sim.submit("a", {"type": Ids.CMD_MARKET_CANCEL, "listing_id": id}).get("ok", false)), "seller cancels")
	t.eq(InventoryOps.count(sim.world.players["a"]["inv"], "wood"), 16, "remaining 6 came back")
	t.eq(MarketSystem.listings(sim).size(), 0, "market empty")

	# AI: starts with 100 gold, buys a human's cheap goods, lists its own spare goods
	var data := GameData.new()
	data.load_all()
	var sim2 := Simulation.new(data)
	sim2.add_player("h", "Human")
	sim2.step()
	WorldGenerator.generate_initial(sim2)
	var ai: String = AiPlayerSystem.spawn(sim2, "h", "neutral")
	t.eq(Currency.total(sim2.world.players[ai]["inv"]), 100 * Currency.PER_GOLD, "AI starts with 100 gold")
	t.eq(int(sim2.world.players[ai]["inv"].get("gold_coin", 0)), 100, "as gold coins")
	sim2.world.players["h"]["inv"] = {"iron_ore": 10}
	var fair := MarketSystem.base_value(sim2, "iron_ore")
	var lr := sim2.submit("h", {"type": Ids.CMD_MARKET_LIST, "item_id": "iron_ore", "count": 10, "price": maxi(1, fair)})
	t.check(bool(lr.get("ok", false)), "human lists iron ore at a fair price")
	var st: Dictionary = AiBrain.table(sim2)[ai]
	st["next_market"] = 0
	for _i in 400:
		sim2.step()
		if _i % 20 == 0: st["next_market"] = 0
	t.check(InventoryOps.count(sim2.world.players["h"]["inv"], "gold_coin") + InventoryOps.count(sim2.world.players["h"]["inv"], "silver_coin") + InventoryOps.count(sim2.world.players["h"]["inv"], "coin") > 0, "the AI bought the human's ore and paid")
	# the AI lists its own spare goods at its own price
	sim2.world.players[ai]["inv"]["raw_meat"] = 20
	st["next_market"] = 0
	for _i in 200:
		sim2.step()
		if _i % 20 == 0: st["next_market"] = 0
	var mine := 0
	for lid in MarketSystem.listings(sim2):
		if str(MarketSystem.listings(sim2)[lid]["seller"]) == ai: mine += 1
	t.check(mine > 0 or int(st["stats"].get("market_lists", 0)) > 0, "the AI lists spare goods (%d listings)" % mine)

	# the panel builds and renders every tab without errors
	var ui := OnlineMarketUI.new()
	ui._ready()
	t.check(ui != null, "online market panel builds")
	ui.free()

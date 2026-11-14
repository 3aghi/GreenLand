extends RefCounted
## NPC shop proximity and coin-based buying/selling.

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "shop data loads")
	var sim := Simulation.new(data)
	sim.add_player("trader", "Trader")
	var player: Dictionary = sim.world.players["trader"]
	player["inv"]["wood"] = 3
	var too_far := sim.submit("trader", {"type": Ids.CMD_SHOP_SELL, "shop_id": "harbor_trader", "item_id": "wood", "count": 1})
	t.eq(str(too_far.get("error", "")), "too_far", "shop transactions require vendor proximity")
	var npc: Dictionary = sim.world.flags["npcs"]["harbor_trader"]
	player["pos"] = npc["pos"]
	var sold := sim.submit("trader", {"type": Ids.CMD_SHOP_SELL, "shop_id": "harbor_trader", "item_id": "wood", "count": 3})
	t.check(bool(sold.get("ok", false)), "accepted items can be sold")
	t.eq(int(player["inv"].get("coin", 0)), 6, "selling grants configured coin value")
	var bought := sim.submit("trader", {"type": Ids.CMD_SHOP_BUY, "shop_id": "harbor_trader", "item_id": "rope", "count": 1})
	t.check(bool(bought.get("ok", false)), "listed items can be bought")
	t.eq(int(player["inv"].get("rope", 0)), 1, "buying adds item to inventory")
	t.eq(int(player["inv"].get("coin", 0)), 0, "buying deducts currency")

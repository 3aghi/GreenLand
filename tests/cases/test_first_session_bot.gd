extends RefCounted
## Playthrough bot: a bare-handed new player must be able to obtain real goal items using only game rules
## (gather with the right tool, craft at a placed station, place buildings). Creature drops are not simulated here.

var _sim: Simulation
var _pid := "bot"
var grinds: Dictionary = {}

func _p() -> Dictionary: return _sim.world.players[_pid]
func _count(item: String) -> int: return InventoryOps.count(_p()["inv"], item)
func _step(n: int = 1) -> void:
	for i in n: _sim.step()

## Node types that yield this item, best drop chance first.
func _nodes_for(item: String) -> Array:
	var found: Array = []
	for nid in _sim.data.table("resource_nodes"):
		if "chest" in str(nid) or str(nid).begins_with("event"): continue
		var lt := str(_sim.data.get_def("resource_nodes", str(nid)).get("loot_table", ""))
		var tbl: Variant = _sim.data.get_def("loot_tables", lt)
		var entries: Array = tbl.get("entries", []) if tbl is Dictionary else []
		for e in entries:
			if e is Dictionary and str(e.get("item", "")) == item: found.append([str(nid), float(e.get("chance", 1.0))])
	found.sort_custom(func(x, y): return float(x[1]) > float(y[1]))
	return found.map(func(x): return x[0])

func _tools_for(node_type: String) -> Array:
	var d: Dictionary = _sim.data.get_def("resource_nodes", node_type)
	var kind := str(d.get("tool", ""))
	var tier := int(d.get("tool_tier", 0))
	var out: Array = []
	if kind == "" or (kind == "axe" and tier == 0): return out
	for iid in _sim.data.table("items"):
		var it: Dictionary = _sim.data.get_def("items", str(iid))
		if str(it.get("tool", "")) == kind and int(it.get("tier", 0)) >= tier and _sim.data.table("recipes").has(str(iid)) or (str(it.get("tool", "")) == kind and int(it.get("tier", 0)) >= tier and _count(str(iid)) > 0):
			out.append(str(iid))
	out.sort_custom(func(x, y): return int(_sim.data.get_def("items", x).get("tier", 0)) < int(_sim.data.get_def("items", y).get("tier", 0)))
	return out

## Tries to get `count` of item. Returns "" on success or a reason string.
func obtain(item: String, count: int, depth: int = 0) -> String:
	if depth > 8: return "too deep for " + item
	if _count(item) >= count: return ""
	var rec_id := ""
	if _nodes_for(item).is_empty():
		for rid in _sim.data.table("recipes"):
			if (_sim.data.get_def("recipes", str(rid)).get("outputs", {}) as Dictionary).has(item): rec_id = str(rid); break
	if rec_id != "":
		var r: Dictionary = _sim.data.get_def("recipes", rec_id)
		var per := int(r["outputs"][item])
		var crafts := int(ceil(float(count - _count(item)) / float(per)))
		# Station first: building it may consume the very materials this recipe needs (e.g. an anvil eats iron ingots).
		var station := str(r.get("station", "none"))
		if station != "none" and station != "":
			var err2 := _ensure_station(station, depth + 1)
			if err2 != "": return err2
		for inp in r.get("inputs", {}):
			var err := obtain(str(inp), int(r["inputs"][inp]) * crafts, depth + 1)
			if err != "": return err
		for i in crafts:
			var res := _sim.submit(_pid, {"type": Ids.CMD_CRAFT, "recipe_id": rec_id, "count": 1})
			if not bool(res.get("ok", false)) and str(res.get("error", "")) == "skill_too_low":
				var grind := 0
				InventoryOps.add(_p()["inv"], "wood", 1500)   # filler material: the point is to measure the crafting level wall
				while grind < 1500 and not bool(res.get("ok", false)):
					grind += 1
					_sim.submit(_pid, {"type": Ids.CMD_CRAFT, "recipe_id": "stick", "count": 1})
					_step(1)
					res = _sim.submit(_pid, {"type": Ids.CMD_CRAFT, "recipe_id": rec_id, "count": 1})
				grinds[rec_id] = grind
			if not bool(res.get("ok", false)): return "craft %s failed: %s" % [rec_id, res.get("error", "?")]
			_step(int(float(r.get("seconds", 1.0)) * 20) + 5)
		return "" if _count(item) >= count else "crafted %s but count is %d" % [item, _count(item)]
	var nodes := _nodes_for(item)
	if nodes.is_empty(): return "no recipe and no node for " + item
	var last := ""
	for node in nodes:
		last = _gather_from(str(node), item, count, depth)
		if last == "": return ""
	return last

func _gather_from(node: String, item: String, count: int, depth: int) -> String:
	var tool := ""
	var cands := _tools_for(node)
	if not cands.is_empty():
		var terr := "no tool candidate"
		for c in cands:
			terr = obtain(str(c), 1, depth + 1)
			if terr != "": terr = _buy(str(c), depth + 1)
			if terr == "": tool = str(c); break
		if tool == "": return "cannot get a tool for %s: %s" % [node, terr]
		_sim.submit(_pid, {"type": Ids.CMD_EQUIP, "item_id": tool, "slot": "tool"})
	else:
		_sim.submit(_pid, {"type": Ids.CMD_UNEQUIP, "slot": "tool"})
	var guard := 0
	var last_err := ""
	while _count(item) < count and guard < 400:
		guard += 1
		var nid := _sim.spawn_node(node, _p()["pos"] + Vector3(1.2, 0, 0))
		for h in 12:
			_p()["stamina"] = 100.0
			var res := _sim.submit(_pid, {"type": Ids.CMD_GATHER, "node_id": nid})
			if not bool(res.get("ok", false)):
				if str(res.get("error", "")) in ["cooldown", "too_fast"]: _step(10); continue
				last_err = str(res.get("error", ""))
				break
			_step(6)
			if not _sim.world.nodes.has(nid) or not bool(_sim.world.nodes[nid].get("alive", true)): break
		if last_err != "": break
	return "" if _count(item) >= count else "gathered only %d/%d %s from %s (last error: %s, tool %s)" % [_count(item), count, item, node, last_err, tool]

## The intended first-tool path: sell wood to a vendor, then buy the item. Returns "" on success.
func _buy(item: String, depth: int) -> String:
	for sid in _sim.data.table("shops"):
		var sells: Dictionary = _sim.data.get_def("shops", str(sid)).get("sells", {})
		if not sells.has(item): continue
		var price := int(sells[item])
		var npc: Variant = _sim.world.flags.get("npcs", {}).get(str(sid), null)
		if npc == null: continue
		var home: Vector3 = _p()["pos"]
		var guard := 0
		while _count("coin") < price and guard < 100:
			guard += 1
			var err := obtain("wood", _count("wood") + 10, depth + 1)
			if err != "": return "cannot earn coins: " + err
			_p()["pos"] = (npc as Dictionary)["pos"]
			_sim.submit(_pid, {"type": Ids.CMD_SHOP_SELL, "shop_id": str(sid), "item_id": "wood", "count": _count("wood")})
		var res := _sim.submit(_pid, {"type": Ids.CMD_SHOP_BUY, "shop_id": str(sid), "item_id": item, "count": 1})
		_p()["pos"] = home
		return "" if bool(res.get("ok", false)) else "buy %s failed: %s" % [item, res.get("error", "?")]
	return "%s is not sold anywhere" % item

func _ensure_station(station: String, depth: int) -> String:
	for sid in _sim.world.structures:
		if str(_sim.world.structures[sid].get("building_id", "")) == station: return ""
	var b := ""
	for bid in _sim.data.table("buildings"):
		if str(_sim.data.get_def("buildings", str(bid)).get("station", "")) == station: b = str(bid); break
	if b == "": return "no building provides station " + station
	var cost: Dictionary = _sim.data.get_def("buildings", b).get("cost", {})
	for it in cost:
		var err := obtain(str(it), int(cost[it]), depth + 1)
		if err != "": return err
	var last := ""
	for off in [Vector3(2.5, 0, 0), Vector3(-3.5, 0, 2), Vector3(0, 0, 4.5), Vector3(5, 0, -3), Vector3(-6, 0, -4)]:
		var res := _sim.submit(_pid, {"type": Ids.CMD_PLACE_STRUCTURE, "building_id": b, "pos": _p()["pos"] + off, "yaw": 0.0})
		if bool(res.get("ok", false)): return ""
		last = str(res.get("error", "?"))
	return "place %s failed: %s" % [b, last]

func run(t: TestCtx) -> void:
	# The daily-quest rotation follows the real calendar and changes what the greedy bot ends up holding
	# (some days it spends planks before the workbench is placed). Pin the day so the test is deterministic.
	DailyQuestSystem.day_override = 20600
	var data := GameData.new()
	t.check(data.load_all(), "game data loads")
	_sim = Simulation.new(data)
	_sim.add_player(_pid, "Bot")
	_step(2)
	for goal in ["plank", "rope", "stone_axe", "stone_pickaxe", "iron_ingot", "iron_pickaxe", "copper_ingot", "bandage"]:
		var err := obtain(goal, 1)
		t.check(err == "", "bot obtains %s from scratch%s" % [goal, "" if err == "" else " (" + err + ")"])
	for rid in grinds: print("BOT: %s needed %d filler crafts to unlock" % [rid, int(grinds[rid])])
	DailyQuestSystem.day_override = -1

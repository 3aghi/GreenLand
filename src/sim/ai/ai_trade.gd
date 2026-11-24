# STATUS: DONE
# PHASE: 9
# DEPENDS: sim/inventory_ops.gd, sim/ai/ai_resident.gd
# SPEC: Player <-> AI resident trading, typed in chat next to the AI (within 12 m): "/trade" lists what it offers, "/buy <item> [n]" and
#   "/sell <item> [n]" settle atomically in coins. The AI haggles with its opinion of you (friends get up to 25 % off), refuses people it
#   is fighting, never sells what it needs for its own gear, and answers in the language you write in.
class_name AiTrade
extends RefCounted

const RARITY_BASE := {"common": 3, "uncommon": 10, "rare": 30, "epic": 90, "legendary": 300}
const KEEP := ["coin", "silver_coin", "gold_coin", "waterskin", "large_waterskin", "bandage", "health_potion", "fishing_rod"]
const REACH := 12.0

static func base_price(sim: Simulation, item: String) -> int:
	return base_price_data(sim.data, item)

static func base_price_data(data: GameData, item: String) -> int:
	var best := 0
	for sid in data.table("shops"):
		var def := data.get_def("shops", str(sid))
		var sells: Dictionary = def.get("sells", {})
		if sells.has(item): best = int(sells[item]) if best == 0 else mini(best, int(sells[item]))
	if best > 0: return best
	for sid in data.table("shops"):
		var buys: Dictionary = data.get_def("shops", str(sid)).get("buys", {})
		if buys.has(item): return maxi(1, int(buys[item]) * 2)
	return int(RARITY_BASE.get(str(data.get_def("items", item).get("rarity", "common")), 3))

static func ai_near(sim: Simulation, pid: String) -> String:
	var table := AiBrain.table(sim)
	var best := ""
	var bd := REACH
	for ai_id in table:
		if str(table[ai_id].get("stance", "")) != "resident" or not sim.world.players.has(ai_id): continue
		var d := AiBrain._flat(sim.world.players[ai_id]["pos"], sim.world.players[pid]["pos"])
		if d < bd: bd = d; best = str(ai_id)
	return best

static func _discount(a: Dictionary, pid: String) -> float:
	return clampf(float(a.get("rel", {}).get(pid, 0.0)) / 400.0, -0.2, 0.25)

static func chat_command(sim: Simulation, pid: String, parts: PackedStringArray) -> String:
	var ai_id := ai_near(sim, pid)
	if ai_id == "": return "No AI trader within %d m." % int(REACH)
	var a: Dictionary = AiBrain.table(sim)[ai_id]
	for k in AiResident.new_state_extras():
		if not a.has(k): a[k] = AiResident.new_state_extras()[k]
	var persian: bool = str(a.get("lang", "fa")) == "fa"
	var ai: Dictionary = sim.world.players[ai_id]
	var me: Dictionary = sim.world.players[pid]
	if bool(ai.get("pvp", false)) and bool(me.get("pvp", false)):
		AiResident.say(sim, ai_id, a, "الان وقت معامله نیست!", "Not the time to trade!", 0.5)
		return ""
	if float(a["rel"].get(pid, 0.0)) <= -30.0:
		AiResident.say(sim, ai_id, a, "با تو معامله نمی‌کنم.", "I'm not trading with you.", 0.5)
		return ""
	var disc := _discount(a, pid)
	match parts[0]:
		"/trade":
			var lines: Array = []
			for it in ai["inv"]:
				if str(it) in KEEP or int(ai["inv"][it]) < 3: continue
				var d := sim.data.get_def("items", str(it))
				if str(d.get("slot", "")) != "": continue
				lines.append("%s x%d = %d" % [Localization.tr_key(str(d.get("name_key", it))) if false else str(it), int(ai["inv"][it]) - 2, maxi(1, roundi(float(base_price(sim, str(it))) * (1.3 - disc)))])
				if lines.size() >= 8: break
			if lines.is_empty():
				AiResident.say(sim, ai_id, a, "فعلاً چیزی برای فروش ندارم.", "Nothing to sell right now.", 0.8)
				return ""
			AiResident.say(sim, ai_id, a, "دارم: " + "، ".join(lines) + " (سکه). /buy نام تعداد", "I have: " + ", ".join(lines) + " (coins). /buy name count", 1.0)
		"/buy":
			if parts.size() < 2: return "/buy <item> [count]"
			var item := parts[1]
			var n := clampi(int(parts[2]) if parts.size() > 2 else 1, 1, 99)
			var have := InventoryOps.count(ai["inv"], item) - 2
			if item in KEEP or have < n or str(sim.data.get_def("items", item).get("slot", "")) != "":
				AiResident.say(sim, ai_id, a, "این رو نمی‌تونم بفروشم.", "I can't sell that.", 0.6)
				return ""
			var cost := maxi(1, roundi(float(base_price(sim, item) * n) * (1.3 - disc)))
			if not Currency.can_afford(me["inv"], cost):
				AiResident.say(sim, ai_id, a, "سکهٔ کافی نداری (%d لازمه)." % cost, "You need %d coins." % cost, 0.6)
				return ""
			Currency.pay(me["inv"], cost)
			Currency.give(ai["inv"], cost)
			InventoryOps.remove(ai["inv"], item, n)
			InventoryOps.add(me["inv"], item, n)
			a["rel"][pid] = float(a["rel"].get(pid, 0.0)) + 3.0
			_refresh(sim, pid)
			AiResident.say(sim, ai_id, a, "معامله شد! 🤝", "Deal! 🤝", 0.6)
		"/sell":
			if parts.size() < 2: return "/sell <item> [count]"
			var item2 := parts[1]
			var n2 := clampi(int(parts[2]) if parts.size() > 2 else 1, 1, 99)
			if InventoryOps.count(me["inv"], item2) < n2 or Currency.is_currency(item2) or sim.data.get_def("items", item2).is_empty():
				return "You do not have that."
			var pay := maxi(1, roundi(float(base_price(sim, item2) * n2) * (0.5 + disc)))
			if not Currency.can_afford(ai["inv"], pay):
				AiResident.say(sim, ai_id, a, "الان پول کافی ندارم.", "I can't afford that right now.", 0.6)
				return ""
			Currency.pay(ai["inv"], pay)
			Currency.give(me["inv"], pay)
			InventoryOps.remove(me["inv"], item2, n2)
			InventoryOps.add(ai["inv"], item2, n2)
			a["rel"][pid] = float(a["rel"].get(pid, 0.0)) + 2.0
			_refresh(sim, pid)
			AiResident.say(sim, ai_id, a, "مرسی! %d سکه دادم." % pay, "Thanks! Paid %d coins." % pay, 0.6)
	return ""

static func _refresh(sim: Simulation, pid: String) -> void:
	var me: Dictionary = sim.world.players[pid]
	sim.emit_event({"type": Ids.EVT_INVENTORY, "player": pid, "inv": me["inv"].duplicate(true), "hotbar": me.get("hotbar", []).duplicate(true), "to": pid})

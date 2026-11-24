# STATUS: DONE
# PHASE: 9
# DEPENDS: sim/ai/ai_brain.gd, sim/systems/pvp_system.gd, sim/systems/ability_system.gd
# SPEC: "AI 3AGHI" - an AI player meant to be indistinguishable from a real online player.
#   Identity:  picks one of the four main heroes (kuro / yuna / mika / rin) when it is created (AiPlayerSystem).
#   Rules:     lives by the same rules as a human. It NEVER switches its own PvP (red/chaos) flag on to start a fight. It raises the flag
#              only in answer to a human who has PvP on and is close, and lowers it again when that fight is over. A human with PvP off
#              is never attacked: with them it cooperates (hunting, farming, mining, fishing, trading).
#   Priorities (the player asked for exactly this order):
#              1. be as strong as possible for PvP: best weapon/armour that can be made or bought, potions, buffs, retreat-and-heal tactics
#              2. survive (food, water, healing, death-bag recovery) 3. a home (campfire, hut, bed, crop field)  4. daily life: gather, hunt,
#              fish, farm, mine, trade, chat.
#   Defeat:    after being killed by a player it re-arms immediately ("revenge" mode: gear first, no wandering) and fights that player
#              again as soon as THEY have PvP on - it still never starts a fight itself.
#   Human feel: pauses, looks around, replies to chat (Persian or English), has opinions about players (relationship score), takes
#              breaks, offers trades; never walks in perfectly straight lines or repeats the same sentence.
class_name AiResident
extends RefCounted

const ENGAGE_RANGE := 45.0               # a human with PvP on within this distance is fought
const DISENGAGE_RANGE := 70.0
const POWER_SLOTS := ["weapon", "chest", "legs", "head", "feet"]
const HOME_PLAN := ["campfire", "hut", "bed", "crop_field"]
const ACTIVITIES := ["gather", "hunt", "fish", "farm", "mine", "explore", "tame"]
const HEROES := {"kuro": "male", "yuna": "female", "mika": "female", "rin": "female"}
const NAME := "AI 3AGHI"

static func new_state_extras() -> Dictionary:
	return {"mode": "auto", "mode_until": 0, "act": "gather", "act_until": 0, "rel": {}, "outbox": [], "home": [], "revenge": {}, "pvp_until": 0,
		"pause_until": 0, "next_idle": 0, "power_goal": "", "power_check": 0, "fish": {}, "lang": "fa", "last_flee": 0, "next_buff": 0, "next_heal": 0,
		"human_seen": 0}

static func humans(sim: Simulation) -> Array:
	var out: Array = []
	for pid in sim.world.players:
		var q: Dictionary = sim.world.players[pid]
		if not bool(q.get("is_ai", false)) and bool(q.get("online", true)) and float(q.get("hp", 0.0)) > 0.0: out.append(str(pid))
	return out

static func _dist(sim: Simulation, a_id: String, b_id: String) -> float:
	return AiBrain._flat(sim.world.players[a_id]["pos"], sim.world.players[b_id]["pos"])

static func _same_map(sim: Simulation, a_id: String, b_id: String) -> bool:
	return int(sim.world.players[a_id].get("map_id", 1)) == int(sim.world.players[b_id].get("map_id", 1))

# ============================================================================================================================ main loop
static func think(sim: Simulation, pid: String, a: Dictionary) -> void:
	for k in new_state_extras():
		if not a.has(k): a[k] = new_state_extras()[k]
	var p: Dictionary = sim.world.players[pid]
	_flush_outbox(sim, pid, a)
	if a["home"].is_empty():
		a["home"] = [p["pos"].x, p["pos"].z]
	# 1. combat with a human who switched PvP on
	var foe := _pvp_foe(sim, pid, a)
	if foe != "":
		a["pvp_until"] = sim.world.tick + 20 * 25
		_duel(sim, pid, a, foe)
		return
	if bool(p.get("pvp", false)) and sim.world.tick >= int(a["pvp_until"]): p["pvp"] = false      # fight over -> back to peace
	# 2. hostile creatures near me
	if AiBrain._fight_creatures(sim, pid, a, p["pos"], 10.0): return
	# 3. a pause (reading the map, "typing", looking around)
	if sim.world.tick < int(a["pause_until"]):
		AiBrain.clear_dest(a)
		return
	if sim.world.tick >= int(a["next_idle"]):
		a["next_idle"] = sim.world.tick + 20 * sim.rng.randi_range(25, 90)
		if sim.rng.randf() < 0.45:
			a["pause_until"] = sim.world.tick + 20 * sim.rng.randi_range(2, 6)
			p["yaw"] = float(p.get("yaw", 0.0)) + sim.rng.randf_range(-1.6, 1.6)       # looks around
			return
	# 3b. the online market: sell spare goods, buy what I can use (people's listings too)
	if AiMarket.step(sim, pid, a): return
	# 4. people: orders and company
	var friend_id := _company(sim, pid, a)
	if _follow_orders(sim, pid, a, friend_id): return
	# 5. power program (PvP strength first), including the post-death re-arm
	if _power_program(sim, pid, a): return
	# 6. home
	if _home_program(sim, pid, a): return
	# 7. daily life
	_daily_life(sim, pid, a, friend_id)

# ============================================================================================================================ social
## Nearest human that is not hostile (relationship > -20) and within 60 m, or "".
static func _company(sim: Simulation, pid: String, a: Dictionary) -> String:
	var best := ""
	var bd := 60.0
	for h in humans(sim):
		if not _same_map(sim, pid, h) or float(a["rel"].get(h, 0.0)) <= -20.0: continue
		var d := _dist(sim, pid, h)
		if d < bd: bd = d; best = h
	if best != "":
		a["human_seen"] = sim.world.tick
		if not a["rel"].has(best): a["rel"][best] = 5.0
		if sim.world.tick % 200 == 0: a["rel"][best] = minf(100.0, float(a["rel"][best]) + 0.5)     # time together builds trust
	return best

static func say(sim: Simulation, pid: String, a: Dictionary, fa: String, en: String, delay_s: float = 1.5) -> void:
	var text := fa if str(a.get("lang", "fa")) == "fa" else en
	var box: Array = a["outbox"]
	if box.size() >= 4: return
	box.append({"at": sim.world.tick + int(delay_s * 20.0 + float(text.length()) * 0.25 * 20.0 * 0.12), "text": text})   # "typing" time

static func _flush_outbox(sim: Simulation, pid: String, a: Dictionary) -> void:
	var box: Array = a["outbox"]
	if box.is_empty() or sim.world.tick < int(box[0]["at"]): return
	var m: Dictionary = box.pop_front()
	sim.world.players[pid]["chat_next_tick"] = 0
	sim.submit(pid, {"type": Ids.CMD_CHAT, "text": str(m["text"])})

## A human spoke in chat (called from ChatSystem). Understands greetings and a few orders in Persian and English.
static func on_chat(sim: Simulation, from: String, text: String) -> void:
	var table := AiBrain.table(sim)
	var low := text.to_lower()
	for ai_id in table:
		var a: Dictionary = table[ai_id]
		if str(a.get("stance", "")) != "resident" or not sim.world.players.has(ai_id) or ai_id == from: continue
		if not sim.world.players.has(from) or not _same_map(sim, ai_id, from) or _dist(sim, ai_id, from) > 60.0: continue
		for k in new_state_extras():
			if not a.has(k): a[k] = new_state_extras()[k]
		var persian := false
		for ch in text: if ch.unicode_at(0) >= 0x600 and ch.unicode_at(0) <= 0x6FF: persian = true
		a["lang"] = "fa" if persian else "en"
		var rel: float = float(a["rel"].get(from, 0.0))
		if _has_any(low, ["سلام", "hello", "hi ", "hey", "درود"]) or low == "hi":
			a["rel"][from] = rel + 2.0
			say(sim, ai_id, a, ["سلام! خوبی؟", "درود، چه خبر؟", "سلام رفیق 👋"][sim.rng.randi_range(0, 2)], ["Hey! How's it going?", "Hi there 👋", "Hello, friend."][sim.rng.randi_range(0, 2)])
		elif _has_any(low, ["بیا", "دنبال", "follow", "come"]):
			a["mode"] = "follow"; a["mode_until"] = sim.world.tick + 20 * 240; a["mode_target"] = from
			say(sim, ai_id, a, "باشه، همراهتم.", "Sure, I'm with you.")
		elif _has_any(low, ["بمون", "stay", "wait", "صبر"]):
			a["mode"] = "stay"; a["mode_until"] = sim.world.tick + 20 * 120
			say(sim, ai_id, a, "اوکی، همین‌جا هستم.", "Okay, I'll wait here.")
		elif _has_any(low, ["رام", "tame", "pet"]):
			a["mode"] = "tame"; a["mode_until"] = sim.world.tick + 20 * 400; a["mode_target"] = from
			say(sim, ai_id, a, "باشه، یه حیوون رام کنیم!", "Sure, let's tame an animal!")
		elif _has_any(low, ["شکار", "hunt"]):
			a["mode"] = "hunt"; a["mode_until"] = sim.world.tick + 20 * 300; a["mode_target"] = from
			say(sim, ai_id, a, "بریم شکار!", "Let's go hunting!")
		elif _has_any(low, ["مزرعه", "farm", "کشاورزی"]):
			a["mode"] = "farm"; a["mode_until"] = sim.world.tick + 20 * 300; a["mode_target"] = from
			say(sim, ai_id, a, "باشه، می‌ریم سراغ مزرعه.", "Alright, let's tend the farm.")
		elif _has_any(low, ["سنگ", "معدن", "mine", "stone", "ore"]):
			a["mode"] = "mine"; a["mode_until"] = sim.world.tick + 20 * 300; a["mode_target"] = from
			say(sim, ai_id, a, "بریم معدن.", "Let's go mining.")
		elif _has_any(low, ["ماهی", "fish"]):
			a["mode"] = "fish"; a["mode_until"] = sim.world.tick + 20 * 300; a["mode_target"] = from
			say(sim, ai_id, a, "ماهیگیری؟ عالیه!", "Fishing? Nice!")
		elif _has_any(low, ["معامله", "trade", "خرید", "فروش", "buy", "sell"]):
			say(sim, ai_id, a, "معامله؟ بنویس /trade تا ببینی چی دارم.", "Trade? Type /trade to see what I have.")
		elif _has_any(low, ["دشمن", "enemy", "جنگ", "fight", "pvp"]):
			say(sim, ai_id, a, "من هیچ‌وقت شروع‌کننده نیستم؛ ولی اگه حالت جنگ رو روشن کنی، جدی می‌جنگم 😏", "I never start fights. But turn PvP on and I'll fight for real 😏")
		elif _has_any(low, ["ممنون", "thanks", "thx", "مرسی"]):
			a["rel"][from] = rel + 1.0
			say(sim, ai_id, a, "قابلی نداشت!", "No problem!")
		elif sim.rng.randf() < 0.35:
			say(sim, ai_id, a, ["آره، درسته.", "جالبه!", "هوم...", "😄"][sim.rng.randi_range(0, 3)], ["Yeah.", "Interesting!", "Hmm...", "😄"][sim.rng.randi_range(0, 3)], 2.5)

static func _has_any(text: String, keys: Array) -> bool:
	for k in keys: if text.contains(str(k)): return true
	return false

## Executes the current order (follow / stay / joint activity) when there is one. Returns true when it used the think.
static func _follow_orders(sim: Simulation, pid: String, a: Dictionary, friend_id: String) -> bool:
	if str(a["mode"]) == "auto": return false
	if sim.world.tick >= int(a["mode_until"]):
		a["mode"] = "auto"
		return false
	var who := str(a.get("mode_target", friend_id))
	match str(a["mode"]):
		"stay":
			AiBrain.clear_dest(a)
			return true
		"follow":
			if sim.world.players.has(who) and _dist(sim, pid, who) > 7.0: AiBrain.set_dest(a, sim.world.players[who]["pos"], 3.5)
			elif sim.world.players.has(who): _lookalong(sim, pid, who)
			return true
		_:
			if sim.world.players.has(who) and _dist(sim, pid, who) > 30.0:
				AiBrain.set_dest(a, sim.world.players[who]["pos"], 8.0)
				return true
			a["act"] = str(a["mode"]); a["act_until"] = sim.world.tick + 40
			return false

static func _lookalong(sim: Simulation, pid: String, who: String) -> void:
	var d: Vector3 = sim.world.players[who]["pos"] - sim.world.players[pid]["pos"]
	sim.world.players[pid]["yaw"] = atan2(-d.x, -d.z)

# ============================================================================================================================ PvP
## The nearest human who has PvP ON and is close (and not hiding in a sanctuary). Never returns a Peace player.
static func _pvp_foe(sim: Simulation, pid: String, a: Dictionary) -> String:
	var best := ""
	var bd := ENGAGE_RANGE if not bool(sim.world.players[pid].get("pvp", false)) else DISENGAGE_RANGE
	for h in humans(sim):
		var q: Dictionary = sim.world.players[h]
		if not bool(q.get("pvp", false)) or not _same_map(sim, pid, h): continue
		var d := _dist(sim, pid, h)
		if d < bd: bd = d; best = h
	return best

static func _use_best_heal(sim: Simulation, pid: String, a: Dictionary) -> bool:
	if sim.world.tick < int(a["next_heal"]): return false
	var p: Dictionary = sim.world.players[pid]
	var best := ""
	var bh := 0.0
	for it in p["inv"]:
		var d := sim.data.get_def("items", str(it))
		if float(d.get("heal", 0.0)) > bh and int(p["inv"][it]) > 0 and float(d.get("food", 0.0)) <= 0.0 and str(d.get("use", "")) != "canteen": best = str(it); bh = float(d.get("heal", 0.0))
	a["next_heal"] = sim.world.tick + 14        # a potion takes about a second to drink, like a person
	if int(p.get("level", 1)) >= 10 and sim.world.tick >= int(p.get("cooldowns", {}).get("heal_pulse", 0)) and sim.rng.randf() < 0.5:
		if bool(AiBrain._cmd(sim, pid, a, {"type": Ids.CMD_USE_ABILITY, "ability_id": "heal_pulse"}).get("ok", false)): return true
	if best != "": return bool(AiBrain._cmd(sim, pid, a, {"type": Ids.CMD_USE_ITEM, "item_id": best}).get("ok", false))
	return false

static func _buff_up(sim: Simulation, pid: String, a: Dictionary) -> void:
	if sim.world.tick < int(a["next_buff"]): return
	a["next_buff"] = sim.world.tick + 20 * 6
	var p: Dictionary = sim.world.players[pid]
	for ab in ["battle_cry", "iron_skin", "berserk"]:
		if int(p.get("level", 1)) >= int(sim.data.get_def("abilities", ab).get("unlock_level", 99)) and sim.world.tick >= int(p.get("cooldowns", {}).get(ab, 0)):
			if bool(AiBrain._cmd(sim, pid, a, {"type": Ids.CMD_USE_ABILITY, "ability_id": ab}).get("ok", false)): return
	for pot in ["strength_potion", "elixir_might", "swift_potion"]:
		if InventoryOps.count(p["inv"], pot) > 0 and not StatusEffectSystem.has(p, "strength" if pot != "swift_potion" else "swift"):
			if bool(AiBrain._cmd(sim, pid, a, {"type": Ids.CMD_USE_ITEM, "item_id": pot}).get("ok", false)): return

static func _nearest_sanctuary(sim: Simulation, pos: Vector3) -> Vector3:
	var best := Vector3.INF
	var bd := 1e9
	var npcs: Dictionary = sim.world.flags.get("npcs", {})
	for nid in npcs:
		var np: Vector3 = npcs[nid].get("pos", Vector3.ZERO)
		var d := AiBrain._flat(np, pos)
		if d < bd: bd = d; best = np
	for sid in sim.world.structures:
		var st: Dictionary = sim.world.structures[sid]
		var def := sim.data.get_def("buildings", str(st.get("building_id", "")))
		if bool(def.get("beacon", false)) or bool(def.get("safe_zone", false)) or str(st.get("building_id", "")) == "hearth_cornerstone":
			var d2 := AiBrain._flat(st["pos"], pos)
			if d2 < bd: bd = d2; best = st["pos"]
	return best

## A real fight: arm, buff, trade blows at reach, strafe, heal when hurt, fall back into a sanctuary when losing, never fight to a pointless death.
static func _duel(sim: Simulation, pid: String, a: Dictionary, foe: String) -> void:
	var p: Dictionary = sim.world.players[pid]
	var t: Dictionary = sim.world.players[foe]
	p["pvp"] = true                                                # answering the human's red flag - never our own initiative
	var my := float(p.get("hp", 1.0)) / maxf(1.0, float(p.get("max_hp", Rules.PLAYER_MAX_HP)))
	var their := float(t.get("hp", 1.0)) / maxf(1.0, float(t.get("max_hp", Rules.PLAYER_MAX_HP)))
	var pos: Vector3 = p["pos"]
	var tpos: Vector3 = t["pos"]
	var d := AiBrain._flat(pos, tpos)
	if sim.world.tick >= int(a["next_gear"]) - 560:                # re-check gear shortly before and during the fight
		a["next_gear"] = sim.world.tick + 400
		AiBrain._gear_up(sim, pid, a)
	if d < 18.0: _buff_up(sim, pid, a)
	var revenge: bool = str(a["revenge"].get("who", "")) == foe and sim.world.tick < int(a["revenge"].get("until", 0))
	var retreat_at := 0.22 if revenge else 0.32
	# hurt: drink, then fall back into a sanctuary (a chaos player cannot be hit there, and from there we may still strike out)
	if my < 0.55 and _use_best_heal(sim, pid, a): return
	if my < retreat_at and their > my + 0.1:
		var safe := _nearest_sanctuary(sim, pos)
		if safe != Vector3.INF and AiBrain._flat(safe, pos) < 140.0:
			AiBrain.set_dest(a, safe, 3.0)
			a["last_flee"] = sim.world.tick
			return
		AiBrain.set_dest(a, pos + (pos - tpos).normalized() * 14.0, 2.0)
		return
	# in a sanctuary while healing: wait for health instead of running back out
	if PvpSystem.is_in_safe_zone(sim, pos) and my < 0.7 and sim.world.tick - int(a["last_flee"]) < 20 * 40:
		AiBrain.clear_dest(a)
		return
	if PvpSystem.is_in_safe_zone(sim, tpos):                       # they hide in a sanctuary: cannot be hit; do not stand in front of them like a target
		AiBrain.set_dest(a, tpos + (pos - tpos).normalized() * 22.0, 2.0)
		return
	var stats := EquipmentSystem.stats_of(sim, pid)
	var reach := float(stats.reach)
	if d > reach + 0.2:
		AiBrain.set_dest(a, tpos, maxf(0.8, reach - 0.7))
		# step faster than a walker when closing in is not possible by rule (speed is validated); instead take the straight line
		return
	AiBrain.clear_dest(a)
	var r := AiBrain._cmd(sim, pid, a, {"type": Ids.CMD_ATTACK_PLAYER, "target_player": foe})
	if bool(r.get("ok", false)): a["stats"]["hits_on_players"] += 1
	# strafe around the opponent between swings
	if str(r.get("error", "")) == "cooldown" or bool(r.get("ok", false)):
		var side := (tpos - pos).cross(Vector3.UP).normalized() * (0.5 if sim.world.tick % 40 < 20 else -0.5)
		sim.submit(pid, {"type": Ids.CMD_MOVE, "pos": pos + side, "yaw": atan2(-(tpos.x - pos.x), -(tpos.z - pos.z))})

# ============================================================================================================================ power & home
static func _item_score(sim: Simulation, item: String, slot: String) -> float:
	return AiBrain._score(sim.data.get_def("items", item), slot)

static var _gear_cache: Dictionary = {}

static func _gear_candidates(sim: Simulation) -> Dictionary:
	var key := sim.data.get_instance_id()
	if _gear_cache.has(key): return _gear_cache[key]
	var out := {}
	for slot in POWER_SLOTS: out[slot] = []
	for iid in sim.data.table("items"):
		var d := sim.data.get_def("items", str(iid))
		var slot := str(d.get("slot", ""))
		if not out.has(slot) or AiBrain._recipe_for(sim, str(iid)) == "" or bool(d.get("ranged", false)): continue
		out[slot].append([AiBrain._score(d, slot), str(iid)])
	for slot in out: out[slot].sort_custom(func(x, y): return float(x[0]) > float(y[0]))
	_gear_cache[key] = out
	return out

## Best piece it does not own yet that it could realistically make. Ranked by strength, not by price.
static func _power_goal(sim: Simulation, pid: String, a: Dictionary) -> Dictionary:
	var p: Dictionary = sim.world.players[pid]
	var cands := _gear_candidates(sim)
	for slot in POWER_SLOTS:
		var cur := 0.0
		var eq: String = str(p.get("equip", {}).get(slot, ""))
		if eq != "": cur = _item_score(sim, eq, slot)
		for it in p["inv"]:
			if str(sim.data.get_def("items", str(it)).get("slot", "")) == slot: cur = maxf(cur, _item_score(sim, str(it), slot))
		var tries := 0
		for c in cands[slot]:
			if float(c[0]) <= cur: break
			if tries >= 6: break
			var step := AiBrain.plan(sim, p, a, str(c[1]))
			if str(step["do"]) == "done" or str(step["do"]) == "blocked":
				tries += 1
				continue
			return step
	return {"do": "done"}

static func _power_program(sim: Simulation, pid: String, a: Dictionary) -> bool:
	var rush := sim.world.tick < int(a["revenge"].get("until", 0))
	a["_memo"] = {}
	var p: Dictionary = sim.world.players[pid]
	# basic tools first: nothing works without an axe
	for g in ["stone_axe", "stone_pickaxe"]:
		var s0 := AiBrain.plan(sim, p, a, g)
		if str(s0["do"]) != "done" and str(s0["do"]) != "blocked":
			return AiBrain._do_step(sim, pid, a, s0, p["pos"], 80.0)
	var step := _power_goal(sim, pid, a)
	a["power_goal"] = str(step.get("item", step.get("recipe", "")))
	# outside a revenge rush, spend only part of the time on gearing so the world still gets lived in
	if not rush and sim.world.tick % 3 == 0 and str(step["do"]) != "done": return false
	if str(step["do"]) == "done": return false
	return AiBrain._do_step(sim, pid, a, step, p["pos"], 90.0)

static func _home_pos(a: Dictionary) -> Vector3:
	return Vector3(float(a["home"][0]), 0.0, float(a["home"][1]))

static func _has_home_piece(sim: Simulation, bid: String, home: Vector3) -> bool:
	for sid in sim.world.structures:
		var st: Dictionary = sim.world.structures[sid]
		if str(st.get("building_id", "")) == bid and AiBrain._flat(st["pos"], home) < 45.0: return true
	return false

static func _home_program(sim: Simulation, pid: String, a: Dictionary) -> bool:
	var p: Dictionary = sim.world.players[pid]
	var home := _home_pos(a)
	a["_memo"] = {}
	for bid in HOME_PLAN:
		if _has_home_piece(sim, bid, home): continue
		if int(a.get("home_fail_" + bid, 0)) > 6: continue
		var cost: Dictionary = sim.data.get_def("buildings", bid).get("cost", {})
		for it in cost:
			var step := AiBrain.plan(sim, p, a, str(it), int(cost[it]))
			if str(step["do"]) == "done": continue
			if str(step["do"]) == "blocked": return false         # cannot afford yet; live on
			if sim.world.tick % 2 == 0: return false             # share the time with other pursuits
			return AiBrain._do_step(sim, pid, a, step, home, 60.0)
		if AiBrain._flat(p["pos"], home) > 14.0:
			AiBrain.set_dest(a, home, 6.0)
			return true
		var ang := sim.rng.randf() * TAU
		for k in 10:
			var at := home + Vector3(cos(ang + k * 0.63), 0.0, sin(ang + k * 0.63)) * (4.0 + float(k) * 0.7)
			at.y = TerrainSampler.height_at(sim.world.world_seed, at.x, at.z)
			if bool(AiBrain._cmd(sim, pid, a, {"type": Ids.CMD_PLACE_STRUCTURE, "building_id": bid, "pos": at, "yaw": sim.rng.randf() * TAU}).get("ok", false)):
				a["stats"]["builds"] += 1
				if bid == "bed": AiBrain._cmd(sim, pid, a, {"type": Ids.CMD_INTERACT, "structure_id": _last_structure(sim)})
				return true
		a["home_fail_" + bid] = int(a.get("home_fail_" + bid, 0)) + 1
		return true
	return false

static func _last_structure(sim: Simulation) -> String:
	var ids: Array = sim.world.structures.keys()
	return str(ids[ids.size() - 1]) if not ids.is_empty() else ""

# ============================================================================================================================ daily life
static func _daily_life(sim: Simulation, pid: String, a: Dictionary, friend_id: String) -> void:
	var p: Dictionary = sim.world.players[pid]
	if sim.world.tick >= int(a["act_until"]):
		a["act"] = ACTIVITIES[sim.rng.randi_range(0, ACTIVITIES.size() - 1)]
		a["act_until"] = sim.world.tick + 20 * sim.rng.randi_range(60, 180)
		a["fish"] = {}
		if friend_id != "" and sim.rng.randf() < 0.25:
			say(sim, pid, a, ["بریم %s؟" % _fa_act(str(a["act"])), "من دارم می‌رم %s." % _fa_act(str(a["act"]))][sim.rng.randi_range(0, 1)], "I'm going to %s." % str(a["act"]), 3.0)
	# with company: stay in the same area; alone: roam widely
	var centre := Vector3.INF
	var radius := 70.0
	if friend_id != "":
		centre = sim.world.players[friend_id]["pos"]
		radius = 22.0
		if AiBrain._flat(p["pos"], centre) > 35.0:
			AiBrain.set_dest(a, centre, 8.0)
			return
	match str(a["act"]):
		"hunt": if _hunt(sim, pid, a, centre, radius): return
		"fish": if _fish(sim, pid, a): return
		"farm": if _farm(sim, pid, a): return
		"mine": if _mine(sim, pid, a, centre, radius): return
		"tame": if AiTamer.step(sim, pid, a): return
		"explore":
			AiBrain._wander(sim, a, p["pos"], 60.0)
			return
	AiBrain._lifestyle(sim, pid, a, centre, radius)

static func _fa_act(act: String) -> String:
	return {"hunt": "شکار", "fish": "ماهیگیری", "farm": "مزرعه", "mine": "معدن", "gather": "جمع‌آوری", "explore": "گشت", "tame": "رام کردن حیوان"}.get(act, act)

static func _hunt(sim: Simulation, pid: String, a: Dictionary, centre: Vector3, radius: float) -> bool:
	var p: Dictionary = sim.world.players[pid]
	if float(p.get("hp", 100.0)) < 50.0: return false
	var origin: Vector3 = p["pos"] if centre == Vector3.INF else centre
	var map_id := int(p.get("map_id", 1))
	var cid := AiBrain._nearest(sim, sim.world.creatures, origin, radius + 25.0, func(c): return bool(c.get("alive", true)) and not bool(c.get("tamed", false)) and int(c.get("map_id", 1)) == map_id and str(sim.data.get_def("creatures", str(c.get("type", ""))).get("behavior", "")) != "boss")
	if cid == "": return false
	var cp: Vector3 = sim.world.creatures[cid]["pos"]
	if AiBrain._flat(cp, p["pos"]) > 2.3:
		AiBrain.set_dest(a, cp, 1.6)
		return true
	var r := AiBrain._cmd(sim, pid, a, {"type": Ids.CMD_ATTACK, "target_id": cid})
	if bool(r.get("ok", false)) and not bool(sim.world.creatures.get(cid, {}).get("alive", true)): a["stats"]["kills"] += 1
	return true

static func _mine(sim: Simulation, pid: String, a: Dictionary, centre: Vector3, radius: float) -> bool:
	var p: Dictionary = sim.world.players[pid]
	var origin: Vector3 = p["pos"] if centre == Vector3.INF else centre
	var map_id := int(p.get("map_id", 1))
	var nid := AiBrain._nearest(sim, sim.world.nodes, origin, radius + 40.0, func(n): return bool(n.get("alive", true)) and int(n.get("map_id", 1)) == map_id and str(sim.data.get_def("resource_nodes", str(n.get("type", ""))).get("tool", "")) == "pickaxe" and not a["bad_nodes"].has(str(n.get("id", ""))))
	if nid == "": return false
	return AiBrain._gather_step(sim, pid, a, {"node": str(sim.world.nodes[nid]["type"]), "tool": ""}, origin, radius + 40.0)

static func _farm(sim: Simulation, pid: String, a: Dictionary) -> bool:
	var p: Dictionary = sim.world.players[pid]
	var field := ""
	var bd := 120.0
	for sid in sim.world.structures:
		var st: Dictionary = sim.world.structures[sid]
		if int(sim.data.get_def("buildings", str(st.get("building_id", ""))).get("crop_plots", 0)) <= 0: continue
		var d := AiBrain._flat(st["pos"], p["pos"])
		if d < bd: bd = d; field = str(sid)
	if field == "": return false
	var fpos: Vector3 = sim.world.structures[field]["pos"]
	if AiBrain._flat(fpos, p["pos"]) > Rules.INTERACT_REACH:
		AiBrain.set_dest(a, fpos, Rules.INTERACT_REACH - 1.0)
		return true
	var seed := ""
	for it in p["inv"]:
		if str(it).ends_with("_seed") and int(p["inv"][it]) > 0: seed = str(it); break
	if sim.world.tick >= int(a.get("next_farm", 0)):
		a["next_farm"] = sim.world.tick + 20 * 20
		var r := AiBrain._cmd(sim, pid, a, {"type": Ids.CMD_PLANT, "structure_id": field, "seed_id": seed})
		return bool(r.get("ok", false)) or true
	return true

static func _fish(sim: Simulation, pid: String, a: Dictionary) -> bool:
	var p: Dictionary = sim.world.players[pid]
	if InventoryOps.count(p["inv"], "fishing_rod") < 1 and str(p.get("equip", {}).get("tool", "")) != "fishing_rod":
		a["act_until"] = 0
		a["_memo"] = {}
		var step := AiBrain.plan(sim, p, a, "fishing_rod")
		if str(step["do"]) != "done" and str(step["do"]) != "blocked": return AiBrain._do_step(sim, pid, a, step, p["pos"], 80.0)
		return false
	var f: Dictionary = a["fish"]
	var pos: Vector3 = p["pos"]
	if f.is_empty():
		var w := AiBrain._find_water(sim, pos)
		if w == Vector3.INF: return false
		f = {"spot": [w.x, w.z], "stage": "go", "t": sim.world.tick}
		a["fish"] = f
	var spot := Vector3(float(f["spot"][0]), 0.0, float(f["spot"][1]))
	match str(f["stage"]):
		"go":
			if AiBrain._flat(spot, pos) > 1.5:
				AiBrain.set_dest(a, spot, 1.0)
				if sim.world.tick - int(f["t"]) > 20 * 90: a["fish"] = {}
				return true
			f["stage"] = "cast"
			f["tries"] = 0
		"cast":
			# face the nearest water in 8 directions and cast; shuffle a step towards it if the line falls on land
			var best_yaw := 0.0
			for k in 16:
				var an := TAU * k / 16.0
				var probe := pos + Vector3(-sin(an), 0.0, -cos(an)) * 2.0
				if TerrainSampler.is_water(sim.world.world_seed, probe.x, probe.z): best_yaw = an; break
				best_yaw = an
			p["yaw"] = best_yaw
			if InventoryOps.count(p["inv"], "fishing_rod") > 0 and str(p.get("equip", {}).get("tool", "")) != "fishing_rod": AiBrain._cmd(sim, pid, a, {"type": Ids.CMD_EQUIP, "item_id": "fishing_rod", "slot": "tool"})
			var r := AiBrain._cmd(sim, pid, a, {"type": Ids.CMD_FISH_CAST})
			if bool(r.get("ok", false)):
				f["stage"] = "reel"
				f["cast"] = sim.world.tick
			else:
				f["tries"] = int(f["tries"]) + 1
				var fwd := Vector3(-sin(best_yaw), 0.0, -cos(best_yaw))
				sim.submit(pid, {"type": Ids.CMD_MOVE, "pos": pos + fwd * 0.8, "yaw": best_yaw})
				if int(f["tries"]) > 10: a["fish"] = {}
		"reel":
			var el := sim.world.tick - int(f["cast"])
			if el >= FishingSystem.BITE_DELAY_TICKS + sim.rng.randi_range(0, 30):       # a human reacts a little late sometimes
				var r2 := AiBrain._cmd(sim, pid, a, {"type": Ids.CMD_FISH_REEL})
				if bool(r2.get("ok", false)): a["stats"]["fish"] = int(a["stats"].get("fish", 0)) + 1
				f["stage"] = "cast"
	return true

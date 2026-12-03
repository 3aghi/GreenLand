# STATUS: DONE
# PHASE: 9
# DEPENDS: sim/simulation.gd, core/ids.gd, sim/inventory_ops.gd
# SPEC: The thinking part of an AI player. An AI player is an ordinary player entity (so every other player sees it, can fight it, trade
#   with it) whose commands come from this brain instead of a phone. All state lives in sim.world.flags["ai_players"][pid] (JSON-safe:
#   positions are [x, z] arrays) so it is saved with the world. It only ever acts through sim.submit(), i.e. it obeys the same rules as
#   a human, with two documented exceptions: the PvP level lock is skipped for it, and "companion catch-up" teleports a friend next to its
#   owner when they are very far apart / on another map.
#   Stances:  "neutral"  lives its own life (gather, craft toward a goal ladder, fight creatures, eat/drink, wander)
#             "friend"   follows its owner, helps in fights, gathers near the owner, chats
#             "enemy"    hunts the nearest other player; fights only players with PvP on (the Peace/Chaos rule is never bypassed), otherwise stalks and taunts
#   The same brain drives the soak-test bot (tools/soak/year_soak.gd), so playing-as-a-tester and playing-as-an-NPC are one code path.
class_name AiBrain
extends RefCounted

const MOVE_EVERY := 5                 # ticks between steps (4 Hz -> smooth remote movement)
const THINK_EVERY := 20               # ticks between decisions (1 Hz)
const STEP := 0.6                     # metres per step (2.4 m/s, well under every speed limit)
const STANCES := ["neutral", "friend", "enemy", "resident"]
const GOALS := ["stone_axe", "stone_pickaxe", "bandage", "iron_pickaxe", "iron_axe", "iron_sword", "copper_ingot", "steel_sword"]
const GEAR_SLOTS := ["weapon", "head", "chest", "legs", "feet", "tool"]
const TAUNTS := ["Your days are numbered.", "I see you.", "Turn around.", "Not so brave now?", "This land is mine."]
const GREETS := ["Hey! Lead the way, I'm with you.", "Ready when you are.", "I'll watch your back."]

static func table(sim: Simulation) -> Dictionary:
	if not sim.world.flags.has("ai_players"): sim.world.flags["ai_players"] = {}
	return sim.world.flags["ai_players"]

static func new_state(stance: String, owner: String, count_seed: int) -> Dictionary:
	return {"stance": stance if STANCES.has(stance) else "neutral", "owner": owner, "goal": 0, "dest": [], "dest_r": 1.0, "phase": count_seed % MOVE_EVERY,
		"blocked": {}, "next_gear": 0, "next_chat": 0, "bad_nodes": {}, "wander_until": 0, "stats": {"gathers": 0, "crafts": 0, "kills": 0, "deaths": 0, "hits_on_players": 0, "builds": 0, "eats": 0, "drinks": 0, "stuck": 0, "fails": {}}}

# --- public entry -------------------------------------------------------------------------------------------------------------------------
static func tick(sim: Simulation, pid: String, a: Dictionary) -> void:
	if not sim.world.players.has(pid): return
	var p: Dictionary = sim.world.players[pid]
	if float(p.get("hp", 1.0)) <= 0.0 or bool(p.get("dead", false)): 
		return
	var t := sim.world.tick
	if (t + int(a["phase"])) % MOVE_EVERY == 0: _advance(sim, pid, a)
	if (t + int(a["phase"])) % THINK_EVERY == 0 and not bool(a.get("frozen", false)): think(sim, pid, a)      # "frozen" = tests drive the AI by hand

static func _note_death(sim: Simulation, pid: String, a: Dictionary, p: Dictionary) -> void:
	var dt := int(p.get("last_death_tick", -1))
	if dt < 0 or dt == int(a.get("seen_death", -1)): return
	a["seen_death"] = dt
	a["stats"]["deaths"] += 1
	var killer := str(p.get("last_attacker", ""))
	if killer != "" and dt - int(p.get("last_attacked_tick", -99999)) < 20 * 45 and sim.world.players.has(killer):
		a["revenge"] = {"who": killer, "until": sim.world.tick + 20 * 900}      # re-arm at once, fight them again when THEY have PvP on
		var rel: Dictionary = a.get("rel", {})
		rel[killer] = float(rel.get(killer, 0.0)) - 40.0
		a["rel"] = rel
		a["stats"]["revenge_set"] = int(a["stats"].get("revenge_set", 0)) + 1

static func think(sim: Simulation, pid: String, a: Dictionary) -> void:
	var p: Dictionary = sim.world.players[pid]
	_note_death(sim, pid, a, p)
	a["_memo"] = {}
	if str(a["stance"]) != "resident": p["pvp"] = true      # test AIs are always "chaos"; the resident NEVER raises its own flag (AiResident)
	if _care(sim, pid, a): return
	if _recover_bag(sim, pid, a): return
	if _collect_loot(sim, pid, a): return
	if sim.world.tick >= int(a["next_gear"]):
		a["next_gear"] = sim.world.tick + 600
		_gear_up(sim, pid, a)
	if str(a["stance"]) != "resident" and float(sim.world.players[pid].get("hp", 100.0)) > 0.0 and safety_reflex(sim, pid, a): return
	if str(a["stance"]) != "resident" and AiMarket.step(sim, pid, a): return
	match str(a["stance"]):
		"resident": AiResident.think(sim, pid, a)
		"friend": _friend(sim, pid, a)
		"enemy": _enemy(sim, pid, a)
		_: _lifestyle(sim, pid, a, Vector3.INF, 0.0)

# --- plumbing ----------------------------------------------------------------------------------------------------------------------------
static func _cmd(sim: Simulation, pid: String, a: Dictionary, c: Dictionary) -> Dictionary:
	var r := sim.submit(pid, c)
	if not bool(r.get("ok", false)):
		var k := "%s:%s" % [c.get("type", "?"), r.get("error", "?")]
		var f: Dictionary = a["stats"]["fails"]
		f[k] = int(f.get(k, 0)) + 1
	return r

static func _pos(p: Dictionary) -> Vector3: return p["pos"]
static func _flat(a: Vector3, b: Vector3) -> float: return Vector2(a.x - b.x, a.z - b.z).length()

## Walks to the nearest loot pile it may take (within 25 m) and takes it. True while busy with it.
static func _collect_loot(sim: Simulation, pid: String, a: Dictionary) -> bool:
	var piles: Dictionary = sim.world.flags.get(LootPileSystem.FLAG, {})
	if piles.is_empty(): return false
	var p: Dictionary = sim.world.players[pid]
	var pos := _pos(p)
	var best := ""
	var best_d := 25.0
	for id in piles:
		var pile: Dictionary = piles[id]
		if int(pile.get("map_id", 1)) != int(p.get("map_id", 1)) or LootPileSystem.can_take(pile, pid, sim.world.tick) != "": continue
		var d := _flat(pile["pos"], pos)
		if d < best_d: best_d = d; best = str(id)
	if best == "": return false
	if best_d <= 2.6:
		_cmd(sim, pid, a, {"type": Ids.CMD_TAKE_LOOT, "pile_id": best})
		return true
	set_dest(a, piles[best]["pos"], 1.8)
	return true

static func set_dest(a: Dictionary, to: Vector3, radius: float = 1.0) -> void:
	a["dest"] = [to.x, to.z]
	a["dest_r"] = radius

static func clear_dest(a: Dictionary) -> void:
	a["dest"] = []

static func _say(sim: Simulation, pid: String, a: Dictionary, text: String, every_s: float = 40.0) -> void:
	if sim.world.tick < int(a["next_chat"]): return
	a["next_chat"] = sim.world.tick + int(every_s * Simulation.TICK_RATE)
	sim.submit(pid, {"type": Ids.CMD_CHAT, "text": text})

static func _pick(sim: Simulation, list: Array) -> String:
	return str(list[sim.rng.randi_range(0, list.size() - 1)])

## One step toward a["dest"], steering round obstacles like a player would.
static func _advance(sim: Simulation, pid: String, a: Dictionary, scale: float = 1.0) -> void:
	var dest: Array = a["dest"]
	if dest.size() != 2: return
	var p: Dictionary = sim.world.players[pid]
	var pos := _pos(p)
	var d := Vector3(float(dest[0]) - pos.x, 0.0, float(dest[1]) - pos.z)
	if d.length() <= float(a["dest_r"]):
		a["dest"] = []
		return
	var run := 2.4 if sim.world.tick < int(a.get("sprint_until", 0)) else 1.0
	if run == 1.0 and a.has("danger") and float(p.get("water", 100.0)) > 25.0 and float(p.get("food", 100.0)) > 12.0:   # unless thirst/hunger forces the risk
		for z in a["danger"]:         # never walk into a spot where something dangerous waits
			if sim.world.tick < int(z[2]) and Vector2(float(dest[0]) - float(z[0]), float(dest[1]) - float(z[1])).length() < 32.0:
				a["dest"] = []
				a["wander_until"] = 0
				a["stats"]["avoided"] = int(a["stats"].get("avoided", 0)) + 1
				return
	for ang in [0.0, 0.6, -0.6, 1.2, -1.2, 2.0, -2.0]:
		var dir := d.normalized().rotated(Vector3.UP, ang)
		var step := dir * minf(d.length(), STEP * scale * run)      # scale > 1: fewer, longer moves for far-away AIs (same walking speed)
		var r := sim.submit(pid, {"type": Ids.CMD_MOVE, "pos": pos + step, "yaw": atan2(-dir.x, -dir.z)})
		if bool(r.get("ok", false)):
			a["stuck_n"] = 0
			return
		if str(r.get("error", "")) not in ["blocked", "water"]:
			var f: Dictionary = a["stats"]["fails"]
			var k := "move:" + str(r.get("error", "?"))
			f[k] = int(f.get(k, 0)) + 1
			return
	a["stuck_n"] = int(a.get("stuck_n", 0)) + 1
	if int(a["stuck_n"]) >= 6:
		a["stats"]["stuck"] += 1
		a["stuck_n"] = 0
		a["dest"] = []
		a["bad_nodes"] = {}
		a["wander_until"] = 0

# --- self care ---------------------------------------------------------------------------------------------------------------------------
## Eat / drink / heal. Returns true when the AI is busy walking to water (so nothing else should override the destination).
static func _care(sim: Simulation, pid: String, a: Dictionary) -> bool:
	var p: Dictionary = sim.world.players[pid]
	var food := float(p.get("food", 100.0)); var water := float(p.get("water", 100.0)); var hp := float(p.get("hp", 100.0))
	if food >= 55.0 and water >= 55.0 and hp >= 60.0:
		a.erase("seek_water")
		if water < 75.0 and not a.has("last_water"):          # top up early near a known spring
			var near_w := _find_water(sim, _pos(p))
			if near_w != Vector3.INF: a["last_water"] = [near_w.x, near_w.z]
		return false
	var inv: Dictionary = p["inv"]
	for item in inv.keys():
		var def := sim.data.get_def("items", str(item))
		if str(def.get("use", "")) == "canteen": continue
		var need := (food < 55.0 and float(def.get("food", 0)) > 0.0) or (water < 55.0 and float(def.get("water", 0)) > 0.0) or (hp < 60.0 and float(def.get("heal", 0)) > 0.0)
		if need and int(inv[item]) > 0:
			if bool(_cmd(sim, pid, a, {"type": Ids.CMD_USE_ITEM, "item_id": str(item)}).get("ok", false)): a["stats"]["eats"] += 1
			return false
	if food < 40.0 and _secure_food(sim, pid, a): return true
	if water < 55.0:
		if int(p.get("canteen", 0)) > 0 and InventoryOps.count(p["inv"], "waterskin") > 0 and bool(_cmd(sim, pid, a, {"type": Ids.CMD_USE_ITEM, "item_id": "waterskin"}).get("ok", false)):
			a["stats"]["drinks"] += 1
			return false
		for k in 8:
			var pos := _pos(p)
			sim.submit(pid, {"type": Ids.CMD_MOVE, "pos": pos, "yaw": TAU * k / 8.0})
			if bool(sim.submit(pid, {"type": Ids.CMD_DRINK_WATER}).get("ok", false)):
				a["stats"]["drinks"] += 1
				a["last_water"] = [_pos(p).x, _pos(p).z]            # remember where I drank
				clear_dest(a)
				return false
		if water < 45.0:
			var w := _find_water(sim, _pos(p))
			if w != Vector3.INF:
				set_dest(a, w, 0.5)
				return true
			# no water in sight: walk back to the last place I drank, else home, else explore
			var back: Array = a.get("last_water", a.get("home", []))
			if back.size() >= 2:
				set_dest(a, Vector3(float(back[0]), _pos(p).y, float(back[1])), 2.0)
				a["sprint_until"] = sim.world.tick + 40
				return true
			_wander(sim, a, _pos(p), 90.0)
			return true
	return false

const FOOD_WISHES := ["bread", "cooked_meat", "cooked_fish", "berry"]

## Hungry with nothing to eat: buy it from the player market, else let the shared planner gather/cook/buy it. True while working on it.
static func _secure_food(sim: Simulation, pid: String, a: Dictionary) -> bool:
	var p: Dictionary = sim.world.players[pid]
	var all := MarketSystem.listings(sim)
	for id in all:
		var l: Dictionary = all[id]
		if str(l["seller"]) == pid: continue
		if float(sim.data.get_def("items", str(l["item"])).get("food", 0)) > 0.0 and Currency.can_afford(p["inv"], int(l["price"])):
			if bool(sim.submit(pid, {"type": Ids.CMD_MARKET_BUY, "listing_id": str(id), "count": mini(int(l["count"]), 4)}).get("ok", false)): return false
	for item in FOOD_WISHES:
		if sim.data.get_def("items", item).is_empty(): continue
		var step := plan(sim, p, a, item, 2, 0)
		if str(step.get("do", "blocked")) in ["done", "blocked"]: continue
		_do_step(sim, pid, a, step, _pos(p), 80.0)
		return true
	return false

## After dying, walk back to the death bag and pick the belongings up (counts each new bag as a death).
static func _recover_bag(sim: Simulation, pid: String, a: Dictionary) -> bool:
	var bags: Dictionary = sim.world.flags.get("death_bags", {})
	var seen: Dictionary = a.get("seen_bags", {})
	var p: Dictionary = sim.world.players[pid]
	for bid in bags:
		var bag: Dictionary = bags[bid]
		if str(bag.get("owner", "")) != pid: continue
		if not seen.has(bid):
			seen[bid] = true
			a["seen_bags"] = seen
		if int(bag.get("map_id", 1)) != int(p.get("map_id", 1)) or float(p.get("hp", 100.0)) < 40.0: continue
		var bp: Vector3 = bag["pos"]
		if _flat(bp, _pos(p)) > 2.5:
			set_dest(a, bp, 1.5)
			return true
		_cmd(sim, pid, a, {"type": Ids.CMD_RECOVER_DEATH_BAG, "bag_id": str(bid)})
		return true
	return false

static func _find_water(sim: Simulation, pos: Vector3) -> Vector3:
	for r in [8.0, 16.0, 32.0, 64.0, 128.0, 220.0, 360.0]:
		var dirs := 16 if r <= 128.0 else 32
		for k in dirs:
			var an := TAU * k / float(dirs)
			if TerrainSampler.is_water(sim.world.world_seed, pos.x + cos(an) * r, pos.z + sin(an) * r):
				return pos + Vector3(cos(an) * (r - 2.0), 0.0, sin(an) * (r - 2.0))
	return Vector3.INF

## A ranged weapon with no usable ammo in the backpack cannot attack at all (no_ammo).
static func _out_of_ammo(sim: Simulation, p: Dictionary, weapon: Dictionary) -> bool:
	return bool(weapon.get("ranged", false)) and CombatSystem.pick_ammo_from(sim.data, p.get("inv", {}), weapon).is_empty()

static func _score(def: Dictionary, slot: String) -> float:
	if slot == "weapon": return float(def.get("damage", 0)) * 2.0 + float(def.get("tier", 0))
	if slot == "tool": return float(def.get("tier", 0)) * 2.0 + float(def.get("power", 0))
	return float(def.get("armor", 0)) * 2.0 + float(def.get("tier", 0))

## Equip the best weapon / armour / tool carried.
static func _gear_up(sim: Simulation, pid: String, a: Dictionary) -> void:
	var p: Dictionary = sim.world.players[pid]
	var equip: Dictionary = p.get("equip", {})
	for slot in GEAR_SLOTS:
		var best := ""
		var best_score := -1.0
		if equip.has(slot):
			var cur := sim.data.get_def("items", str(equip[slot]))
			best_score = _score(cur, slot)
			if slot == "weapon" and _out_of_ammo(sim, p, cur): best_score = -1.0   # a dry bow is worse than bare fists
		for item in p["inv"]:
			var def := sim.data.get_def("items", str(item))
			if str(def.get("slot", "")) != slot or int(p["inv"][item]) < 1: continue
			if slot == "weapon" and _out_of_ammo(sim, p, def): continue
			var s := _score(def, slot)
			if s > best_score: best = str(item); best_score = s
		if best != "": _cmd(sim, pid, a, {"type": Ids.CMD_EQUIP, "item_id": best, "slot": slot})

# --- targeting ---------------------------------------------------------------------------------------------------------------------------
static func _nearest(sim: Simulation, dict: Dictionary, centre: Vector3, maxd: float, pred: Callable) -> String:
	var best := ""
	var bd := maxd
	for id in dict:
		var d: Dictionary = dict[id]
		if not pred.call(d): continue
		var dp: Vector3 = d.get("pos", Vector3(1e9, 0, 1e9))
		var dist := _flat(dp, centre)
		if dist < bd: bd = dist; best = str(id)
	return best

static func _hostile(sim: Simulation, c: Dictionary, map_id: int) -> bool:
	if not bool(c.get("alive", true)) or bool(c.get("tamed", false)) or int(c.get("map_id", 1)) != map_id: return false
	var def := sim.data.get_def("creatures", str(c.get("type", "")))
	return str(def.get("behavior", "passive")) == "hostile" or bool(c.get("aggro", false))

## Survival reflex for every AI: when a hostile creature is close, either fight it (healthy and the odds are fine) or heal and run
## (low health, or the creature can kill me in a few hits). Returns true when this think was spent on it.
static func safety_reflex(sim: Simulation, pid: String, a: Dictionary) -> bool:
	var p: Dictionary = sim.world.players[pid]
	var pos := _pos(p)
	var map_id := int(p.get("map_id", 1))
	var cid := _nearest(sim, sim.world.creatures, pos, 13.0, func(c): return _hostile(sim, c, map_id))
	if cid == "": return false
	var c: Dictionary = sim.world.creatures[cid]
	var def := sim.data.get_def("creatures", str(c.get("type", "")))
	var hp := float(p.get("hp", 100.0))
	var max_hp := float(p.get("max_hp", 100.0))
	var hits_to_die := hp / maxf(1.0, float(def.get("damage", 5)) * 0.8)
	var too_strong := str(def.get("behavior", "")) == "boss" or (float(c.get("hp", 0.0)) > 160.0 and hits_to_die < 12.0)
	if hp >= max_hp * 0.5 and hits_to_die >= 5.0 and not too_strong:
		return _fight_creatures(sim, pid, a, pos, 13.0)
	a["stats"]["fled"] = int(a["stats"].get("fled", 0)) + 1
	# heal on the run: bandage / potion / food, one per think
	for item in ["health_potion", "bandage", "bread", "cooked_meat"]:
		if InventoryOps.count(p["inv"], item) > 0 and hp < max_hp * 0.7:
			_cmd(sim, pid, a, {"type": Ids.CMD_USE_ITEM, "item_id": item})
			break
	# remember the danger: resources around the threat are avoided until the next bad-node reset
	var cpos: Vector3 = c["pos"]
	for nid in sim.world.nodes:
		var nd: Dictionary = sim.world.nodes[nid]
		if absf(nd["pos"].x - cpos.x) < 30.0 and absf(nd["pos"].z - cpos.z) < 30.0: a["bad_nodes"][str(nid)] = true
	var zones: Array = a.get("danger", [])
	zones.append([cpos.x, cpos.z, sim.world.tick + 20 * 360])          # stay out of this spot for 6 minutes
	if zones.size() > 5: zones.pop_front()
	a["danger"] = zones
	var away: Vector3 = (pos - Vector3(c["pos"])).normalized()
	var home: Array = a.get("home", [])
	var target := pos + away * 30.0
	if home.size() >= 2 and _flat(pos, Vector3(float(home[0]), pos.y, float(home[1]))) < 160.0 and _flat(c["pos"], Vector3(float(home[0]), pos.y, float(home[1]))) > 60.0:
		target = Vector3(float(home[0]), pos.y, float(home[1]))          # run to the colony: friends and fires are there (unless the threat sits at home)
	set_dest(a, target, 3.0)
	a["sprint_until"] = sim.world.tick + 80          # run (players can move up to 7 m/s; normal AI walking is 2.4)
	return true

## Fight an enemy creature near `centre`; returns true if this think was spent fighting.
static func _fight_creatures(sim: Simulation, pid: String, a: Dictionary, centre: Vector3, radius: float) -> bool:
	var p: Dictionary = sim.world.players[pid]
	if float(p.get("hp", 100.0)) < 45.0: return false
	var pos := _pos(p)
	var map_id := int(p.get("map_id", 1))
	var cid := _nearest(sim, sim.world.creatures, centre, radius, func(c): return _hostile(sim, c, map_id))
	if cid == "": return false
	var cpos: Vector3 = sim.world.creatures[cid]["pos"]
	if _flat(cpos, pos) > 2.4:
		set_dest(a, cpos, 1.6)
		return true
	var r := _cmd(sim, pid, a, {"type": Ids.CMD_ATTACK, "target_id": cid})
	if bool(r.get("ok", false)) and not bool(sim.world.creatures.get(cid, {}).get("alive", true)): a["stats"]["kills"] += 1
	clear_dest(a)
	return true

# --- goal planner (what to craft / gather next) -----------------------------------------------------------------------------------------
static func _have(p: Dictionary, item: String) -> int:
	var n := InventoryOps.count(p["inv"], item)
	for s in p.get("equip", {}): if str(p["equip"][s]) == item: n += 1
	return n

static var _node_cache: Dictionary = {}
static var _recipe_cache: Dictionary = {}

static func _nodes_for(sim: Simulation, item: String) -> Array:
	var key := str(sim.data.get_instance_id()) + item
	if _node_cache.has(key): return _node_cache[key]
	var found: Array = []
	for nid in sim.data.table("resource_nodes"):
		if "chest" in str(nid) or str(nid).begins_with("event"): continue
		var lt := str(sim.data.get_def("resource_nodes", str(nid)).get("loot_table", ""))
		var tbl: Variant = sim.data.get_def("loot_tables", lt)
		var entries: Array = tbl.get("entries", []) if tbl is Dictionary else []
		for e in entries:
			if e is Dictionary and str(e.get("item", "")) == item: found.append([str(nid), float(e.get("chance", 1.0))])
	found.sort_custom(func(x, y): return float(x[1]) > float(y[1]))
	_node_cache[key] = found.map(func(x): return x[0])
	return _node_cache[key]

static var _avail: Dictionary = {}

## node types that currently have at least one live node in the world (refreshed every 10 s of game time)
static func _available(sim: Simulation) -> Dictionary:
	var key := sim.get_instance_id()
	var cached: Dictionary = _avail.get(key, {})
	if not cached.is_empty() and sim.world.tick - int(cached["tick"]) < 200: return cached["types"]
	var types := {}
	for nid in sim.world.nodes:
		var n: Dictionary = sim.world.nodes[nid]
		if bool(n.get("alive", true)): types[str(n.get("type", ""))] = true
	_avail[key] = {"tick": sim.world.tick, "types": types}
	return types

static func _recipe_for(sim: Simulation, item: String) -> String:
	var key := str(sim.data.get_instance_id()) + item
	if _recipe_cache.has(key): return _recipe_cache[key]
	var found := ""
	for rid in sim.data.table("recipes"):
		if (sim.data.get_def("recipes", str(rid)).get("outputs", {}) as Dictionary).has(item): found = str(rid); break
	_recipe_cache[key] = found
	return found

static func _near_building(sim: Simulation, p: Dictionary, station: String, reach: float) -> bool:
	var pos := _pos(p)
	for sid in sim.world.structures:
		var st: Dictionary = sim.world.structures[sid]
		if str(sim.data.get_def("buildings", str(st.get("building_id", ""))).get("station", "")) != station: continue
		if _flat(st.get("pos", Vector3.ZERO), pos) <= reach: return true
	return false

static func _shop_for(sim: Simulation, item: String) -> String:
	var npcs: Dictionary = sim.world.flags.get("npcs", {})
	var fallback := ""
	for sid in sim.data.table("shops"):
		var def := sim.data.get_def("shops", str(sid))
		if not npcs.has(str(sid)) or not (def.get("sells", {}) as Dictionary).has(item): continue
		if (def.get("buys", {}) as Dictionary).has("wood"): return str(sid)       # a vendor that also buys wood lets a new character pay for it
		if fallback == "": fallback = str(sid)
	return fallback

const SELLABLE := ["wood", "stone", "fiber", "resin", "berry", "clay", "flint", "stick"]

## Walk to the vendor, sell surplus raw materials until the price is covered, buy the item.
static func _shop_step(sim: Simulation, pid: String, a: Dictionary, step: Dictionary) -> void:
	var p: Dictionary = sim.world.players[pid]
	var sid := str(step["shop"])
	var npc: Dictionary = sim.world.flags["npcs"][sid]
	var npos: Vector3 = npc["pos"]
	if _flat(npos, _pos(p)) > 3.5:
		set_dest(a, npos, 2.5)
		return
	clear_dest(a)
	var price := int(sim.data.get_def("shops", sid).get("sells", {}).get(str(step["item"]), 0))
	if Currency.can_afford(p["inv"], price):
		if bool(_cmd(sim, pid, a, {"type": Ids.CMD_SHOP_BUY, "shop_id": sid, "item_id": str(step["item"]), "count": 1}).get("ok", false)): a["stats"]["buys"] = int(a["stats"].get("buys", 0)) + 1
		return
	var buys: Dictionary = sim.data.get_def("shops", sid).get("buys", {})
	for item in SELLABLE:
		var spare := InventoryOps.count(p["inv"], item) - (12 if item == "wood" else 0)
		if spare > 0 and buys.has(item):
			_cmd(sim, pid, a, {"type": Ids.CMD_SHOP_SELL, "shop_id": sid, "item_id": item, "count": mini(spare, 99)})
			return
	a["blocked"][str(step["item"])] = sim.world.tick + 1200      # nothing left to sell: go gather more first
	a["shop_short"] = true

static func _station_pos(sim: Simulation, station: String, near: Vector3) -> Vector3:
	var best := Vector3.INF
	var bd := 1e9
	for sid in sim.world.structures:
		var st: Dictionary = sim.world.structures[sid]
		if str(sim.data.get_def("buildings", str(st.get("building_id", ""))).get("station", "")) != station: continue
		var sp: Vector3 = st.get("pos", Vector3.ZERO)
		if _flat(sp, near) < bd: bd = _flat(sp, near); best = sp
	return best

## Next concrete action needed to hold `count` of `item`: {do: done|craft|station|gather|blocked, ...}.
static func plan(sim: Simulation, p: Dictionary, a: Dictionary, item: String, count: int = 1, depth: int = 0) -> Dictionary:
	if _have(p, item) >= count: return {"do": "done"}
	if depth > 8: return {"do": "blocked", "why": "deep"}
	# memo per think (a["_memo"] is cleared at the start of every think): the recursion revisits the same sub-goals many times
	var memo: Dictionary = a.get("_memo", {})
	var mk := "%s*%d" % [item, count]
	if memo.has(mk): return memo[mk]
	memo[mk] = {"do": "blocked", "why": "cycle"}      # breaks recipe cycles
	a["_memo"] = memo
	var res := _plan_inner(sim, p, a, item, count, depth)
	if str(res["do"]) == "blocked" and not _shop_for(sim, item).is_empty():
		res = {"do": "shop", "item": item, "shop": _shop_for(sim, item)}       # the first pickaxe etc.: earn coins and buy it, like a new player
	memo[mk] = res
	return res

## Can this character work a node of this type with a tool it owns? (Nodes up to tier 0 need no tool.)
static func _can_work_node(sim: Simulation, p: Dictionary, ntype: String) -> bool:
	var ndef: Dictionary = sim.data.get_def("resource_nodes", ntype)
	var tier := int(ndef.get("tool_tier", 0))
	var kind := str(ndef.get("tool", ""))
	if kind == "" or tier == 0 and kind == "axe": return true
	for it in p["inv"].keys() + p.get("equip", {}).values():
		var d: Dictionary = sim.data.get_def("items", str(it))
		if str(d.get("tool", "")) == kind and int(d.get("tier", 0)) >= tier: return true
	return false

static func _plan_inner(sim: Simulation, p: Dictionary, a: Dictionary, item: String, count: int, depth: int) -> Dictionary:
	var nodes := _nodes_for(sim, item)
	var rid := "" if not nodes.is_empty() else _recipe_for(sim, item)
	if rid != "":
		if int(a["blocked"].get(rid, 0)) > sim.world.tick: return {"do": "blocked", "why": "recipe_blocked"}
		var r: Dictionary = sim.data.get_def("recipes", rid)
		for inp in r.get("inputs", {}):
			var need := int(r["inputs"][inp])
			var sub2 := plan(sim, p, a, str(inp), need, depth + 1)
			if str(sub2["do"]) != "done": return sub2
		var station := str(r.get("station", "none"))
		if station != "none" and station != "" and not _near_building(sim, p, station, Rules.STATION_REACH - 0.5):
			var near := _station_pos(sim, station, _pos(p))
			if near != Vector3.INF and _flat(near, _pos(p)) < 80.0: return {"do": "goto", "pos": near}
			var b := ""
			for bid in sim.data.table("buildings"):
				if str(sim.data.get_def("buildings", str(bid)).get("station", "")) == station: b = str(bid); break
			if b == "": return {"do": "blocked", "why": "no_station"}
			var cost: Dictionary = sim.data.get_def("buildings", b).get("cost", {})
			for it in cost:
				var sub := plan(sim, p, a, str(it), int(cost[it]), depth + 1)
				if str(sub["do"]) != "done": return sub
			return {"do": "station", "building": b}
		return {"do": "craft", "recipe": rid}
	if nodes.is_empty(): return {"do": "blocked", "why": "no_source"}
	# gather: pick the first node type whose tool we own or can make
	var last := {"do": "blocked", "why": "no_tool"}
	var here := _available(sim)
	for n in nodes:
		if not here.has(str(n)): continue
		var ndef := sim.data.get_def("resource_nodes", str(n))
		var kind := str(ndef.get("tool", ""))
		var tier := int(ndef.get("tool_tier", 0))
		if kind == "" or (kind == "axe" and tier == 0): return {"do": "gather", "node": str(n), "item": item, "tool": ""}
		var owned := ""
		for it in p["inv"].keys() + p.get("equip", {}).values():
			var d := sim.data.get_def("items", str(it))
			if str(d.get("tool", "")) == kind and int(d.get("tier", 0)) >= tier and _have(p, str(it)) > 0: owned = str(it); break
		if owned != "": return {"do": "gather", "node": str(n), "item": item, "tool": owned}
		var cands: Array = []
		for iid in sim.data.table("items"):
			var d2 := sim.data.get_def("items", str(iid))
			if str(d2.get("tool", "")) == kind and int(d2.get("tier", 0)) >= tier and _recipe_for(sim, str(iid)) != "": cands.append([int(d2.get("tier", 0)), str(iid)])
		cands.sort_custom(func(x, y): return int(x[0]) < int(y[0]))
		for c in cands:
			var sub3 := plan(sim, p, a, str(c[1]), 1, depth + 1)
			if str(sub3["do"]) != "blocked": return sub3
			last = sub3
	return last

# --- lifestyle: the shared "live your life" loop ------------------------------------------------------------------------------------------
## centre/radius restrict where it gathers (friends stay around their owner); centre = INF means "anywhere around me".
static func _lifestyle(sim: Simulation, pid: String, a: Dictionary, centre: Vector3, radius: float) -> void:
	var p: Dictionary = sim.world.players[pid]
	var pos := _pos(p)
	var origin := pos if centre == Vector3.INF else centre
	var span := 70.0 if centre == Vector3.INF else radius
	if _fight_creatures(sim, pid, a, pos, 14.0): return
	var goals: Array = GOALS
	var gi := 0                                  # always re-check from the start: a broken axe puts "stone_axe" back on the list
	while gi < goals.size() and str(plan(sim, p, a, str(goals[gi]))["do"]) == "done": gi += 1     # finished goals fall away
	a["goal"] = gi                               # = how many leading goals are currently satisfied (for reports)
	var step := {"do": "done"}
	for k in range(gi, goals.size()):                                                            # first goal that can make progress now
		step = plan(sim, p, a, str(goals[k]))
		if str(step["do"]) != "done" and str(step["do"]) != "blocked": break
		step = {"do": "done"}
	if _do_step(sim, pid, a, step, origin, span): return
	if _make_camp(sim, pid, a): return
	# nothing planned: take whatever resource is closest, else wander
	var map_id := int(p.get("map_id", 1))
	var nid := _nearest(sim, sim.world.nodes, pos, 2.6, func(n): return bool(n.get("alive", true)) and _can_work_node(sim, p, str(n.get("type", ""))) and not a["bad_nodes"].has(str(n.get("id", ""))))
	if nid != "":
		_equip_for(sim, pid, a, str(sim.world.nodes[nid].get("type", "")))
		if bool(_cmd(sim, pid, a, {"type": Ids.CMD_GATHER, "node_id": nid}).get("ok", false)): a["stats"]["gathers"] += 1
		else: a["bad_nodes"][nid] = true
		p["stamina"] = maxf(float(p.get("stamina", 0)), 20.0)
		return
	var far := _nearest(sim, sim.world.nodes, origin, span, func(n): return bool(n.get("alive", true)) and _can_work_node(sim, p, str(n.get("type", ""))) and not a["bad_nodes"].has(str(n.get("id", ""))) and int(n.get("map_id", 1)) == map_id)
	if far != "" and sim.rng.randf() < 0.85: set_dest(a, sim.world.nodes[far]["pos"], 1.8)
	else: _wander(sim, a, origin, minf(span, 40.0))

## Equip the best owned tool of the kind this node type needs (an axe for trees, a pickaxe for rock...).
static func _equip_for(sim: Simulation, pid: String, a: Dictionary, ntype: String) -> void:
	var p: Dictionary = sim.world.players[pid]
	var kind := str(sim.data.get_def("resource_nodes", ntype).get("tool", ""))
	if kind == "": return
	var cur := str(p.get("equip", {}).get("tool", ""))
	if cur != "" and str(sim.data.get_def("items", cur).get("tool", "")) == kind: return
	var best := ""
	var bt := -1
	for it in p["inv"]:
		var d := sim.data.get_def("items", str(it))
		if str(d.get("tool", "")) == kind and int(d.get("tier", 0)) > bt and int(p["inv"][it]) > 0: best = str(it); bt = int(d.get("tier", 0))
	if best != "": _cmd(sim, pid, a, {"type": Ids.CMD_EQUIP, "item_id": best, "slot": "tool"})
	elif kind == "axe" and cur != "":
		_cmd(sim, pid, a, {"type": Ids.CMD_UNEQUIP, "slot": "tool"})       # no axe yet: trees can still be chopped bare-handed, but not with a pickaxe in hand

## A lived-in look: when it has the materials and no campfire is within 40 m, set one down (at most once every 5 minutes).
static func _make_camp(sim: Simulation, pid: String, a: Dictionary) -> bool:
	if sim.world.tick < int(a.get("next_camp", 0)): return false
	var p: Dictionary = sim.world.players[pid]
	var cost: Dictionary = sim.data.get_def("buildings", "campfire").get("cost", {})
	for it in cost:
		if InventoryOps.count(p["inv"], str(it)) < int(cost[it]): return false
	a["next_camp"] = sim.world.tick + 20 * 300
	if _near_building(sim, p, "campfire", 40.0): return false
	for off in [Vector3(2.5, 0, 0), Vector3(-3.5, 0, 2), Vector3(0, 0, 4.5)]:
		if bool(_cmd(sim, pid, a, {"type": Ids.CMD_PLACE_STRUCTURE, "building_id": "campfire", "pos": _pos(p) + off, "yaw": 0.0}).get("ok", false)):
			a["stats"]["builds"] += 1
			return true
	return false

## Carries out one planned step (craft / place station / walk / gather / shop). Returns true when it used this think.
static func _do_step(sim: Simulation, pid: String, a: Dictionary, step: Dictionary, origin: Vector3, span: float) -> bool:
	var p: Dictionary = sim.world.players[pid]
	var pos := _pos(p)
	match str(step["do"]):
		"craft":
			var r := _cmd(sim, pid, a, {"type": Ids.CMD_CRAFT, "recipe_id": str(step["recipe"]), "count": 1})
			if bool(r.get("ok", false)): a["stats"]["crafts"] += 1
			else: a["blocked"][str(step["recipe"])] = sim.world.tick + 1200 * 5
			return true
		"station":
			for off in [Vector3(2.5, 0, 0), Vector3(-3.5, 0, 2), Vector3(0, 0, 4.5), Vector3(5, 0, -3), Vector3(-6, 0, -4)]:
				if bool(_cmd(sim, pid, a, {"type": Ids.CMD_PLACE_STRUCTURE, "building_id": str(step["building"]), "pos": pos + off, "yaw": 0.0}).get("ok", false)):
					a["stats"]["builds"] += 1
					return true
			a["wander_until"] = 0
		"goto":
			set_dest(a, step["pos"], Rules.STATION_REACH - 1.5)
			return true
		"shop":
			if int(a["blocked"].get(str(step["item"]), 0)) > sim.world.tick:
				if _gather_step(sim, pid, a, {"node": "oak_tree", "tool": ""}, origin, span): return true
			else:
				_shop_step(sim, pid, a, step)
				return true
		"gather":
			if _gather_step(sim, pid, a, step, origin, span): return true
	return false

static func _wander(sim: Simulation, a: Dictionary, origin: Vector3, radius: float) -> void:
	if a["dest"].size() == 2 and sim.world.tick < int(a["wander_until"]): return
	var an := sim.rng.randf() * TAU
	var r := sim.rng.randf_range(4.0, maxf(5.0, radius))
	set_dest(a, origin + Vector3(cos(an) * r, 0, sin(an) * r), 1.5)
	a["wander_until"] = sim.world.tick + 20 * 12

static func _gather_step(sim: Simulation, pid: String, a: Dictionary, step: Dictionary, origin: Vector3, span: float) -> bool:
	var p: Dictionary = sim.world.players[pid]
	var pos := _pos(p)
	var map_id := int(p.get("map_id", 1))
	var ntype := str(step["node"])
	var nid := _nearest(sim, sim.world.nodes, origin, span + 30.0, func(n): return str(n.get("type", "")) == ntype and bool(n.get("alive", true)) and int(n.get("map_id", 1)) == map_id and not a["bad_nodes"].has(str(n.get("id", ""))))
	if nid == "": return false
	var npos: Vector3 = sim.world.nodes[nid]["pos"]
	if _flat(npos, pos) > 2.4:
		set_dest(a, npos, 1.8)
		return true
	_equip_for(sim, pid, a, ntype)
	var r := _cmd(sim, pid, a, {"type": Ids.CMD_GATHER, "node_id": nid})
	if bool(r.get("ok", false)): a["stats"]["gathers"] += 1
	elif str(r.get("error", "")) not in ["cooldown", "too_fast"]: a["bad_nodes"][nid] = true
	p["stamina"] = maxf(float(p.get("stamina", 0)), 20.0)
	return true

# --- friend ------------------------------------------------------------------------------------------------------------------------------
static func _friend(sim: Simulation, pid: String, a: Dictionary) -> void:
	var p: Dictionary = sim.world.players[pid]
	var owner_id := str(a.get("owner", ""))
	if not sim.world.players.has(owner_id):
		_lifestyle(sim, pid, a, Vector3.INF, 0.0)
		return
	var o: Dictionary = sim.world.players[owner_id]
	var pos := _pos(p)
	var opos := _pos(o)
	# companion catch-up: far away or on another map -> appear beside the owner
	if int(o.get("map_id", 1)) != int(p.get("map_id", 1)) or _flat(opos, pos) > 90.0:
		p["map_id"] = int(o.get("map_id", 1))
		p["pos"] = opos + Vector3(2.0, 0.0, 2.0)
		clear_dest(a)
		return
	if not a.has("greeted"):
		a["greeted"] = true
		_say(sim, pid, a, _pick(sim, GREETS), 600.0)
	# an enemy AI / chaos player threatening the owner
	var foe := _foe_near(sim, pid, a, opos, 14.0)
	if foe != "":
		_attack_player(sim, pid, a, foe)
		return
	if _fight_creatures(sim, pid, a, opos, 12.0): return
	if float(o.get("hp", 100.0)) < 40.0: _say(sim, pid, a, "Careful — you're hurt!", 30.0)
	var dist := _flat(opos, pos)
	if dist > 9.0:
		set_dest(a, opos + Vector3(sim.rng.randf_range(-3, 3), 0, sim.rng.randf_range(-3, 3)), 4.0)
		return
	_lifestyle(sim, pid, a, opos, 16.0)

## Another player (never the owner / a fellow friend) that is hostile and close to `centre`.
static func _foe_near(sim: Simulation, pid: String, a: Dictionary, centre: Vector3, radius: float) -> String:
	var owner_id := str(a.get("owner", ""))
	var table_ := table(sim)
	for other in sim.world.players:
		if other == pid or other == owner_id: continue
		var op: Dictionary = sim.world.players[other]
		if float(op.get("hp", 0.0)) <= 0.0 or int(op.get("map_id", 1)) != int(sim.world.players[pid].get("map_id", 1)): continue
		if _flat(_pos(op), centre) > radius: continue
		var oa: Dictionary = table_.get(other, {})
		if str(oa.get("stance", "")) == "enemy": return str(other)
	return ""

static func _attack_player(sim: Simulation, pid: String, a: Dictionary, target: String) -> void:
	var p: Dictionary = sim.world.players[pid]
	var t: Dictionary = sim.world.players[target]
	var d := _flat(_pos(t), _pos(p))
	var stats := EquipmentSystem.stats_of(sim, pid)
	if d > float(stats.reach) + 0.4:
		set_dest(a, _pos(t), maxf(1.0, float(stats.reach) - 0.6))
		return
	clear_dest(a)
	var r := _cmd(sim, pid, a, {"type": Ids.CMD_ATTACK_PLAYER, "target_player": target})
	if bool(r.get("ok", false)): a["stats"]["hits_on_players"] += 1

# --- enemy -------------------------------------------------------------------------------------------------------------------------------
static func _enemy(sim: Simulation, pid: String, a: Dictionary) -> void:
	var p: Dictionary = sim.world.players[pid]
	var pos := _pos(p)
	var map_id := int(p.get("map_id", 1))
	var hp_frac := float(p.get("hp", 100.0)) / maxf(1.0, float(p.get("max_hp", Rules.PLAYER_MAX_HP)))
	var target := ""
	var best := 70.0
	var table_ := table(sim)
	for other in sim.world.players:
		if other == pid: continue
		var op: Dictionary = sim.world.players[other]
		if float(op.get("hp", 0.0)) <= 0.0 or int(op.get("map_id", 1)) != map_id or not bool(op.get("online", true)): continue
		if str(table_.get(other, {}).get("stance", "")) == "enemy": continue          # enemies do not fight each other
		var d := _flat(_pos(op), pos)
		if table_.has(other): d += 25.0                                              # humans first
		if d < best: best = d; target = str(other)
	if target == "" or hp_frac < 0.35:
		if hp_frac < 0.35 and target != "":
			var away := pos + (pos - _pos(sim.world.players[target])).normalized() * 12.0
			set_dest(a, away, 2.0)
			return
		_lifestyle(sim, pid, a, Vector3.INF, 0.0)
		return
	var t: Dictionary = sim.world.players[target]
	if bool(t.get("pvp", false)) and not PvpSystem.is_in_safe_zone(sim, _pos(t)):
		_attack_player(sim, pid, a, target)
	else:
		# Peace player (or standing in a sanctuary): the rules forbid hitting them. Stalk at a distance and taunt.
		a["stats"]["stalking"] = int(a["stats"].get("stalking", 0)) + 1
		if _flat(_pos(t), pos) > 9.0: set_dest(a, _pos(t), 7.0)
		else: clear_dest(a)
		_say(sim, pid, a, _pick(sim, TAUNTS), 45.0)

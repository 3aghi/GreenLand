# STATUS: PARTIAL
# NOTE: headless-verified only; not tested on a phone.
# SPEC: AI players tame animals exactly the way a person does, with no shortcuts: find a tameable animal, get its food and the capture tool
#   (collar / snare / saddle) by gathering or crafting or buying, stun it with a club when the species needs that, feed it until it is
#   ready, then capture it. Only game commands are used. Keeps at most MAX_PETS animals; gives up on a target after repeated failures.
class_name AiTamer
extends RefCounted

const MAX_PETS := 3
const SEARCH_RANGE := 90.0
const GIVE_UP_TICKS := 20 * 900    # time budget per animal (15 minutes) before it is ignored

static func pets_of(sim: Simulation, pid: String) -> int:
	var n := 0
	for cid in sim.world.creatures:
		var c: Dictionary = sim.world.creatures[cid]
		if bool(c.get("tamed", false)) and str(c.get("owner", "")) == pid and bool(c.get("alive", true)): n += 1
	return n

static func capture_item(role: String) -> String:
	return "saddle" if role == "mount" else ("petui_collar" if role == "farm" else "petui_snare")

static func feeds_needed(taming: Dictionary) -> int:
	var req := int(taming.get("required_feed_count", 0))
	if req > 1: return req
	return int(ceil(maxf(1.0, float(taming.get("difficulty", 1))))) + 1

## True when the AI did something toward taming this think (so the caller should not do anything else).
static func step(sim: Simulation, pid: String, a: Dictionary) -> bool:
	var p: Dictionary = sim.world.players[pid]
	if float(p.get("hp", 100.0)) < 60.0: return false
	var t: Dictionary = a.get("tame", {})
	a["tame"] = t
	var bad: Dictionary = a.get("tame_bad", {})
	a["tame_bad"] = bad
	var cid := str(t.get("cid", ""))
	if cid != "" and not _valid(sim, cid):
		cid = ""
		t.clear()
	if cid == "":
		if pets_of(sim, pid) >= MAX_PETS: return false
		cid = _pick(sim, p, a)
		if cid == "": return false
		t["cid"] = cid
		t["since"] = sim.world.tick
	var c: Dictionary = sim.world.creatures[cid]
	var def := sim.data.get_def("creatures", str(c.get("type", "")))
	var taming: Dictionary = def.get("taming", {})
	var role := str(taming.get("role", "companion"))
	var food := _food_item(p, taming)
	if sim.world.tick - int(t.get("since", sim.world.tick)) > GIVE_UP_TICKS:
		bad[cid] = 1
		t.clear()
		return false
	# 1. supplies: capture tool, food, club
	var need_food := 0 if bool(c.get("tame_ready", false)) else feeds_needed(taming)
	var tool_id := capture_item(role)
	if not _ensure(sim, pid, a, tool_id, 1): return true
	if need_food > 0 and food == "":
		food = str((taming.get("foods", []) as Array)[0])
		if not _ensure(sim, pid, a, food, need_food): return true
	var club := ""
	if bool(taming.get("requires_stun", false)) and not bool(c.get("stunned", false)) and not bool(c.get("tame_ready", false)):
		club = _club(sim, p)
		if club == "":
			if not _ensure(sim, pid, a, "stone_club", 1): return true
			club = _club(sim, p)
			if club == "": return true
	# 2. go to the animal
	var cp: Vector3 = c["pos"]
	if AiBrain._flat(cp, p["pos"]) > Rules.INTERACT_REACH - 0.8:
		AiBrain.set_dest(a, cp, 1.8)
		return true
	AiBrain.clear_dest(a)
	# 3. stun, feed, capture
	if club != "":
		if str(p.get("equip", {}).get("weapon", "")) != club:
			AiBrain._cmd(sim, pid, a, {"type": Ids.CMD_EQUIP, "item_id": club, "slot": "weapon"})
		AiBrain._cmd(sim, pid, a, {"type": Ids.CMD_ATTACK, "target_id": cid})
		return true
	if bool(c.get("tame_ready", false)):
		var r := AiBrain._cmd(sim, pid, a, {"type": "petui_capture", "creature_id": cid})
		if bool(r.get("ok", false)):
			a["stats"]["tamed"] = int(a["stats"].get("tamed", 0)) + 1
			t.clear()
		return true
	var food_now := _food_item(p, taming)
	if food_now == "": return true
	AiBrain._cmd(sim, pid, a, {"type": Ids.CMD_TAME_FEED, "creature_id": cid, "item_id": food_now})
	return true

static func _valid(sim: Simulation, cid: String) -> bool:
	if not sim.world.creatures.has(cid): return false
	var c: Dictionary = sim.world.creatures[cid]
	return bool(c.get("alive", true)) and not bool(c.get("tamed", false))

static func _food_item(p: Dictionary, taming: Dictionary) -> String:
	for f in taming.get("foods", []):
		if InventoryOps.count(p["inv"], str(f)) > 0: return str(f)
	return ""

static func _club(sim: Simulation, p: Dictionary) -> String:
	var cur := str(p.get("equip", {}).get("weapon", ""))
	if cur != "" and _is_club(sim, cur): return cur
	for it in p["inv"]:
		if int(p["inv"][it]) > 0 and _is_club(sim, str(it)): return str(it)
	return ""

static func _is_club(sim: Simulation, item: String) -> bool:
	var d := sim.data.get_def("items", item)
	return str(d.get("slot", "")) == "weapon" and (bool(d.get("stun", false)) or bool(d.get("stun_tool", false)))     # must be equippable as a weapon

## Easiest sensible target first: cheap farm animals, then companions, then mounts; skips what we already failed on.
static func _pick(sim: Simulation, p: Dictionary, a: Dictionary) -> String:
	var best := ""
	var best_score := 1e9
	var map_id := int(p.get("map_id", 1))
	for cid in sim.world.creatures:
		var c: Dictionary = sim.world.creatures[cid]
		if not bool(c.get("alive", true)) or bool(c.get("tamed", false)) or int(c.get("map_id", 1)) != map_id: continue
		if int(a["tame_bad"].get(str(cid), 0)) > 0: continue
		var d := sim.data.get_def("creatures", str(c.get("type", "")))
		if not bool(d.get("tameable", false)): continue
		var dist := AiBrain._flat(c["pos"], p["pos"])
		if dist > SEARCH_RANGE: continue
		var taming: Dictionary = d.get("taming", {})
		var difficulty := float(taming.get("difficulty", 1))
		var score := dist + difficulty * 12.0 + (30.0 if str(taming.get("role", "")) == "mount" else 0.0)
		if score < best_score: best_score = score; best = str(cid)
	return best

## Gets one step closer to holding `count` of an item (gather / craft / buy via the shared planner, or from the player market). True when held.
static func _ensure(sim: Simulation, pid: String, a: Dictionary, item: String, count: int) -> bool:
	var p: Dictionary = sim.world.players[pid]
	if InventoryOps.count(p["inv"], item) >= count: return true
	if _market_buy(sim, pid, a, item, count - InventoryOps.count(p["inv"], item)): return false
	var step := AiBrain.plan(sim, p, a, item, count, 0)
	if str(step.get("do", "blocked")) in ["done", "blocked"]:
		return str(step.get("do", "")) == "done"
	AiBrain._do_step(sim, pid, a, step, p["pos"], 60.0)
	return false

static func _market_buy(sim: Simulation, pid: String, a: Dictionary, item: String, n: int) -> bool:
	var all := MarketSystem.listings(sim)
	for id in all:
		var l: Dictionary = all[id]
		if str(l["item"]) != item or str(l["seller"]) == pid: continue
		var take := mini(n, int(l["count"]))
		var r := sim.submit(pid, {"type": Ids.CMD_MARKET_BUY, "listing_id": str(id), "count": take})
		if bool(r.get("ok", false)): return true
	return false

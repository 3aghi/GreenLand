# STATUS: EXPERIMENTAL — code-driven population brain; no external model or network AI.
# Reuses AiBrain planning/care helpers and sends gameplay actions through Simulation.submit().
class_name AiPopulationBrain
extends RefCounted

const MOVE_INTERVAL := 5
const THINK_INTERVAL := 20

static func new_state(profile: Dictionary, index: int) -> Dictionary:
	var state := AiBrain.new_state("neutral", "", index)
	state["profile_id"] = str(profile.get("id", ""))
	state["profile"] = profile.duplicate(true)
	state["role"] = str(profile.get("role", "gatherer"))
	state["traits"] = (profile.get("traits", {}) as Dictionary).duplicate(true)
	state["think_phase"] = index % THINK_INTERVAL
	state["move_phase"] = index % MOVE_INTERVAL
	state["goal_cursor"] = 0
	state["next_gear"] = 0
	state["next_chat"] = 0
	state["next_explore"] = 0
	state["memory"] = {"market": {}, "relationships": {}, "observations": []}
	state["stats"].merge({
		"buys": 0, "sells": 0, "fish": 0, "harvests": 0, "boss_hits": 0,
		"boss_kills": 0, "social_chats": 0, "exploration_steps": 0, "role_actions": 0
	}, true)
	return state

static func tick(sim: Simulation, pid: String, state: Dictionary) -> void:
	if not sim.world.players.has(pid):
		return
	var player: Dictionary = sim.world.players[pid]
	if float(player.get("hp", 0.0)) <= 0.0 or bool(player.get("dead", false)):
		return
	var now := sim.world.tick
	if now % MOVE_INTERVAL == int(state.get("move_phase", 0)):
		AiBrain._advance(sim, pid, state)
	if now % THINK_INTERVAL == int(state.get("think_phase", 0)):
		_think(sim, pid, state)

static func _think(sim: Simulation, pid: String, state: Dictionary) -> void:
	var player: Dictionary = sim.world.players[pid]
	state["_memo"] = {}
	_remember_nearby(sim, pid, state)
	if AiBrain._care(sim, pid, state) or AiBrain._recover_bag(sim, pid, state):
		return
	var traits := _traits(state)
	if float(player.get("stamina", 100.0)) < 9.0 and int(traits.get("stamina_management", 50)) > 65:
		return
	if sim.world.tick >= int(state.get("next_gear", 0)):
		state["next_gear"] = sim.world.tick + 600
		AiBrain._gear_up(sim, pid, state)

	var role := str(state.get("role", "gatherer"))
	var acted := false
	match role:
		"boss_raider":
			acted = _market_buy(sim, pid, state)
			if not acted: acted = _raid_boss(sim, pid, state)
			if not acted: acted = _role_goal(sim, pid, state)
		"hunter":
			acted = _market_buy(sim, pid, state)
			if not acted: acted = _hunt(sim, pid, state)
			if not acted: acted = _role_goal(sim, pid, state)
		"trader":
			_market_observe(sim, pid, state)
			acted = _market_sell(sim, pid, state)
			if not acted: acted = _market_arbitrage(sim, pid, state)
			if not acted: acted = _market_buy(sim, pid, state)
			if not acted: acted = _role_goal(sim, pid, state)
		"shopper":
			_market_observe(sim, pid, state)
			acted = _market_buy(sim, pid, state)
			if not acted: acted = _market_sell(sim, pid, state)
			if not acted: acted = _role_goal(sim, pid, state)
		"crafter":
			acted = _role_goal(sim, pid, state)
		"farmer":
			acted = _farm(sim, pid, state)
			if not acted: acted = _role_goal(sim, pid, state)
		"fisher":
			acted = _fish(sim, pid, state)
			if not acted: acted = _role_goal(sim, pid, state)
		"builder":
			acted = AiBrain._make_camp(sim, pid, state)
			if not acted: acted = _build(sim, pid, state)
			if not acted: acted = _role_goal(sim, pid, state)
		"explorer":
			acted = _explore(sim, pid, state)
			if not acted: acted = _role_goal(sim, pid, state)
		"social_helper":
			acted = _support_nearby_player(sim, pid, state)
			if not acted: acted = _role_goal(sim, pid, state)
		_:
			acted = _role_goal(sim, pid, state)
	if not acted:
		AiBrain._lifestyle(sim, pid, state, Vector3.INF, 0.0)
	else:
		state["stats"]["role_actions"] = int(state["stats"].get("role_actions", 0)) + 1

static func _traits(state: Dictionary) -> Dictionary:
	return state.get("traits", {})

static func _profile(state: Dictionary) -> Dictionary:
	return state.get("profile", {})

static func _role_goal(sim: Simulation, pid: String, state: Dictionary) -> bool:
	var goals: Array = _profile(state).get("focus_items", [])
	if goals.is_empty():
		return false
	var player: Dictionary = sim.world.players[pid]
	var start := int(state.get("goal_cursor", 0)) % goals.size()
	var traits := _traits(state)
	for offset in goals.size():
		var index := (start + offset) % goals.size()
		var item_id := str(goals[index])
		if not sim.data.has_def("items", item_id):
			continue
		var wanted := 1
		if item_id in ["wood", "stone", "iron_ore", "copper_ore", "wheat", "carrot", "raw_meat"]:
			wanted = clampi(1 + int((int(traits.get("ambition", 50)) + int(traits.get("gathering_skill", 50)) + int(traits.get("intelligence", 50))) / 150), 1, 3)
		if AiBrain._have(player, item_id) >= wanted:
			continue
		state["goal_cursor"] = index
		return _pursue(sim, pid, state, item_id, wanted)
	state["goal_cursor"] = (start + 1) % goals.size()
	return false

static func _pursue(sim: Simulation, pid: String, state: Dictionary, item_id: String, count: int = 1) -> bool:
	if not sim.data.has_def("items", item_id):
		return false
	var player: Dictionary = sim.world.players[pid]
	var step := AiBrain.plan(sim, player, state, item_id, count)
	return _execute_plan(sim, pid, state, step)

static func _execute_plan(sim: Simulation, pid: String, state: Dictionary, step: Dictionary) -> bool:
	var player: Dictionary = sim.world.players[pid]
	match str(step.get("do", "blocked")):
		"done":
			return false
		"gather":
			return AiBrain._gather_step(sim, pid, state, step, player.get("pos", Vector3.ZERO), 120.0)
		"craft":
			var result := sim.submit(pid, {"type": Ids.CMD_CRAFT, "recipe_id": str(step.get("recipe", "")), "count": 1})
			if bool(result.get("ok", false)):
				state["stats"]["crafts"] = int(state["stats"].get("crafts", 0)) + 1
				return true
			state["blocked"][str(step.get("recipe", ""))] = sim.world.tick + 1200
			return false
		"station":
			var here: Vector3 = player.get("pos", Vector3.ZERO)
			for offset in [Vector3(2.5, 0, 0), Vector3(-3.5, 0, 2), Vector3(0, 0, 4.5), Vector3(5, 0, -3)]:
				var result := sim.submit(pid, {"type": Ids.CMD_PLACE_STRUCTURE, "building_id": str(step.get("building", "")), "pos": here + offset, "yaw": 0.0})
				if bool(result.get("ok", false)):
					state["stats"]["builds"] = int(state["stats"].get("builds", 0)) + 1
					return true
			return false
		"goto":
			AiBrain.set_dest(state, step.get("pos", Vector3.ZERO), 3.0)
			return true
		"shop":
			return _market_buy_item(sim, pid, state, str(step.get("item", "")))
	return false

static func _best_shop(sim: Simulation, pid: String, item_id: String, price_key: String, want_lowest: bool) -> Dictionary:
	var npcs: Dictionary = sim.world.flags.get("npcs", {})
	var player: Dictionary = sim.world.players.get(pid, {})
	var best: Dictionary = {}
	var best_price := 2147483647 if want_lowest else -1
	var best_distance := 1e9
	for npc_id in npcs:
		var npc: Dictionary = npcs[npc_id]
		var shop_id := str(npc.get("shop_id", ""))
		if shop_id.is_empty():
			continue
		var shop := sim.data.get_def("shops", shop_id)
		var prices: Dictionary = shop.get(price_key, {})
		if not prices.has(item_id):
			continue
		var price := int(prices[item_id])
		var npc_pos: Vector3 = npc.get("pos", Vector3.ZERO)
		var player_pos: Vector3 = player.get("pos", Vector3.ZERO)
		var distance := Vector2(npc_pos.x - player_pos.x, npc_pos.z - player_pos.z).length()
		var better := price < best_price if want_lowest else price > best_price
		if better or (price == best_price and distance < best_distance):
			best_price = price
			best_distance = distance
			best = {"npc_id": str(npc_id), "shop_id": shop_id, "pos": npc_pos, "price": price, "distance": distance}
	return best

static func _market_observe(sim: Simulation, pid: String, state: Dictionary) -> void:
	var profile := _profile(state)
	var memory: Dictionary = state.get("memory", {})
	var market: Dictionary = memory.get("market", {})
	var items: Array = []
	items.append_array(profile.get("focus_items", []))
	items.append_array(profile.get("desired_items", []))
	var learning := int(_traits(state).get("learning", 50))
	for item_value in items:
		var item_id := str(item_value)
		if not sim.data.has_def("items", item_id):
			continue
		var buy := _best_shop(sim, pid, item_id, "sells", true)
		var sell := _best_shop(sim, pid, item_id, "buys", false)
		var previous: Dictionary = market.get(item_id, {})
		var current_buy := int(buy.get("price", -1))
		var current_sell := int(sell.get("price", -1))
		if learning >= 50:
			if current_buy > 0 and int(previous.get("best_buy", -1)) > 0:
				current_buy = mini(current_buy, int(previous["best_buy"]))
			if current_sell > 0:
				current_sell = maxi(current_sell, int(previous.get("best_sell", -1)))
		market[item_id] = {
			"best_buy": current_buy, "best_sell": current_sell,
			"buy_shop": str(buy.get("shop_id", "")), "sell_shop": str(sell.get("shop_id", "")),
			"last_seen_tick": sim.world.tick
		}
	memory["market"] = market
	state["memory"] = memory

static func _trade_at_shop(sim: Simulation, pid: String, state: Dictionary, shop: Dictionary, item_id: String, side: String, count: int) -> bool:
	if shop.is_empty():
		return false
	var player: Dictionary = sim.world.players[pid]
	var shop_pos: Vector3 = shop.get("pos", Vector3.ZERO)
	if Vector2(player["pos"].x - shop_pos.x, player["pos"].z - shop_pos.z).length() > 4.2:
		AiBrain.set_dest(state, shop_pos, 3.2)
		return true
	AiBrain.clear_dest(state)
	var command := Ids.CMD_SHOP_BUY if side == "buy" else Ids.CMD_SHOP_SELL
	var result := sim.submit(pid, {"type": command, "shop_id": str(shop.get("shop_id", "")), "item_id": item_id, "count": clampi(count, 1, 99)})
	if bool(result.get("ok", false)):
		var stat := "buys" if side == "buy" else "sells"
		state["stats"][stat] = int(state["stats"].get(stat, 0)) + count
		_market_observe(sim, pid, state)
	return true

static func _market_sell(sim: Simulation, pid: String, state: Dictionary) -> bool:
	var player: Dictionary = sim.world.players[pid]
	var focus: Array = _profile(state).get("focus_items", [])
	var desired: Array = _profile(state).get("desired_items", [])
	var greed := int(_traits(state).get("greed", 50))
	var reserve := 1 + int((100 - greed) / 35)
	var best_item := ""
	var best_shop: Dictionary = {}
	var best_score := -1.0
	for item_value in player.get("inv", {}).keys():
		var item_id := str(item_value)
		if item_id == "coin" or not sim.data.has_def("items", item_id):
			continue
		var item_def := sim.data.get_def("items", item_id)
		if not str(item_def.get("slot", "")).is_empty() or bool(item_def.get("quest", false)) or item_id in desired:
			continue
		var owned := InventoryOps.count(player["inv"], item_id)
		var keep := reserve + (2 if item_id in focus else 0)
		if owned <= keep:
			continue
		var shop := _best_shop(sim, pid, item_id, "buys", false)
		if shop.is_empty():
			continue
		var price := int(shop.get("price", 0))
		var negotiation := float(_traits(state).get("negotiation", 50)) / 100.0
		var market_skill := float(_traits(state).get("market_awareness", 50)) / 100.0
		var score := float(price) * (0.45 + market_skill * 0.4 + negotiation * 0.15)
		if score > best_score:
			best_score = score
			best_item = item_id
			best_shop = shop
	if best_item.is_empty():
		return false
	var quantity := mini(99, InventoryOps.count(player["inv"], best_item) - reserve - (2 if best_item in focus else 0))
	return _trade_at_shop(sim, pid, state, best_shop, best_item, "sell", quantity)

static func _market_buy_item(sim: Simulation, pid: String, state: Dictionary, item_id: String) -> bool:
	if item_id.is_empty() or not sim.data.has_def("items", item_id):
		return false
	var player: Dictionary = sim.world.players[pid]
	var shop := _best_shop(sim, pid, item_id, "sells", true)
	if shop.is_empty() or InventoryOps.count(player["inv"], "coin") < int(shop.get("price", 0)):
		return false
	return _trade_at_shop(sim, pid, state, shop, item_id, "buy", 1)

static func _market_buy(sim: Simulation, pid: String, state: Dictionary) -> bool:
	var player: Dictionary = sim.world.players[pid]
	for item_value in _profile(state).get("desired_items", []):
		var item_id := str(item_value)
		if not sim.data.has_def("items", item_id) or AiBrain._have(player, item_id) > 0:
			continue
		var shop := _best_shop(sim, pid, item_id, "sells", true)
		if shop.is_empty():
			return _pursue(sim, pid, state, item_id, 1)
		var price := int(shop.get("price", 0))
		if InventoryOps.count(player["inv"], "coin") < price:
			if _market_sell(sim, pid, state):
				return true
			return _pursue(sim, pid, state, "wood", 4)
		return _trade_at_shop(sim, pid, state, shop, item_id, "buy", 1)
	return false

static func _market_arbitrage(sim: Simulation, pid: String, state: Dictionary) -> bool:
	var player: Dictionary = sim.world.players[pid]
	var best_item := ""
	var buy_shop: Dictionary = {}
	var sell_shop: Dictionary = {}
	var best_margin := 0
	for item_value in sim.data.table("items"):
		var item_id := str(item_value)
		var item_def := sim.data.get_def("items", item_id)
		if not str(item_def.get("slot", "")).is_empty() or bool(item_def.get("quest", false)) or item_id in _profile(state).get("desired_items", []):
			continue
		var low := _best_shop(sim, pid, item_id, "sells", true)
		var high := _best_shop(sim, pid, item_id, "buys", false)
		if low.is_empty() or high.is_empty():
			continue
		var margin := int(high.price) - int(low.price)
		if margin > best_margin and (InventoryOps.count(player["inv"], item_id) > 0 or InventoryOps.count(player["inv"], "coin") >= int(low.price)):
			best_margin = margin
			best_item = item_id
			buy_shop = low
			sell_shop = high
	if best_item.is_empty():
		return false
	if InventoryOps.count(player["inv"], best_item) > 0:
		return _trade_at_shop(sim, pid, state, sell_shop, best_item, "sell", mini(99, InventoryOps.count(player["inv"], best_item)))
	return _trade_at_shop(sim, pid, state, buy_shop, best_item, "buy", 1)

static func _raid_boss(sim: Simulation, pid: String, state: Dictionary) -> bool:
	var player: Dictionary = sim.world.players[pid]
	var map_id := int(player.get("map_id", 1))
	var best_id := ""
	var best_distance := 180.0
	for cid in sim.world.creatures:
		var creature: Dictionary = sim.world.creatures[cid]
		if not bool(creature.get("alive", true)) or not bool(creature.get("boss", false) or creature.get("dungeon_boss", false)):
			continue
		if int(creature.get("map_id", map_id)) != map_id:
			continue
		var cpos: Vector3 = creature.get("pos", Vector3.ZERO)
		var distance := Vector2(cpos.x - player["pos"].x, cpos.z - player["pos"].z).length()
		if distance < best_distance:
			best_distance = distance
			best_id = str(cid)
	if best_id.is_empty():
		return false
	var boss: Dictionary = sim.world.creatures[best_id]
	var boss_pos: Vector3 = boss.get("pos", Vector3.ZERO)
	var traits := _traits(state)
	var courage := float(traits.get("courage", 50))
	var risk := float(traits.get("risk_tolerance", 50))
	var survival := float(traits.get("survival_instinct", 50))
	var confidence := float(traits.get("confidence", 50))
	var stress := float(traits.get("stress_control", 50))
	var retreat_at := clampf(65.0 - courage * 0.20 - risk * 0.20 - confidence * 0.10 + survival * 0.12 + stress * 0.08, 18.0, 75.0)
	if float(player.get("hp", 100.0)) < retreat_at:
		var away := (player["pos"] - boss_pos).normalized()
		if away.length() < 0.1:
			away = Vector3.RIGHT
		AiBrain.set_dest(state, player["pos"] + away * 14.0, 2.0)
		return true
	var reach := float(EquipmentSystem.stats_of(sim, pid).reach)
	if Vector2(player["pos"].x - boss_pos.x, player["pos"].z - boss_pos.z).length() > reach + 0.3:
		var profile_hash := abs(str(state.get("profile_id", "")).hash())
		var offset_angle := float(profile_hash % 628) / 100.0
		var teamwork := float(traits.get("teamwork", 50)) / 100.0
		var offset := Vector3(cos(offset_angle), 0.0, sin(offset_angle)) * lerpf(3.0, 1.5, teamwork)
		AiBrain.set_dest(state, boss_pos + offset, maxf(1.0, reach - 0.5))
		state["memory"]["boss_target"] = best_id
		return true
	AiBrain.clear_dest(state)
	var weapon_id := str(player.get("equip", {}).get("weapon", ""))
	var weapon := sim.data.get_def("items", weapon_id)
	var charged := float(weapon.get("charge_mult", 0.0)) > 1.0 and float(traits.get("accuracy", 50)) >= 58.0
	var result := sim.submit(pid, {"type": Ids.CMD_ATTACK, "target_id": best_id, "charged": charged})
	if bool(result.get("ok", false)):
		state["stats"]["boss_hits"] = int(state["stats"].get("boss_hits", 0)) + 1
		if not bool(sim.world.creatures.get(best_id, {}).get("alive", true)):
			state["stats"]["boss_kills"] = int(state["stats"].get("boss_kills", 0)) + 1
	return true

static func _hunt(sim: Simulation, pid: String, state: Dictionary) -> bool:
	var radius := lerpf(30.0, 90.0, float(_traits(state).get("aggression", 50)) / 100.0)
	return AiBrain._fight_creatures(sim, pid, state, sim.world.players[pid].get("pos", Vector3.ZERO), radius)

static func _farm(sim: Simulation, pid: String, state: Dictionary) -> bool:
	var player: Dictionary = sim.world.players[pid]
	var field_id := ""
	var field_distance := 1e9
	for sid in sim.world.structures:
		var structure: Dictionary = sim.world.structures[sid]
		if str(structure.get("building_id", "")) != "crop_field" or str(structure.get("owner", "")) != pid:
			continue
		var pos: Vector3 = structure.get("pos", Vector3.ZERO)
		var distance := Vector2(pos.x - player["pos"].x, pos.z - player["pos"].z).length()
		if distance < field_distance:
			field_distance = distance
			field_id = str(sid)
	if field_id.is_empty():
		var building := sim.data.get_def("buildings", "crop_field")
		if building.is_empty():
			return false
		for item_value in building.get("cost", {}):
			var item_id := str(item_value)
			var required := int(building["cost"][item_value])
			if InventoryOps.count(player["inv"], item_id) < required:
				return _pursue(sim, pid, state, item_id, required)
		var here: Vector3 = player["pos"]
		for offset in [Vector3(4, 0, 0), Vector3(-4, 0, 3), Vector3(0, 0, -5), Vector3(6, 0, 4)]:
			var result := sim.submit(pid, {"type": Ids.CMD_PLACE_STRUCTURE, "building_id": "crop_field", "pos": here + offset, "yaw": 0.0})
			if bool(result.get("ok", false)):
				state["stats"]["builds"] = int(state["stats"].get("builds", 0)) + 1
				return true
		return false
	var field: Dictionary = sim.world.structures[field_id]
	var field_pos: Vector3 = field.get("pos", Vector3.ZERO)
	if field_distance > 4.5:
		AiBrain.set_dest(state, field_pos, 3.2)
		return true
	var has_seed := false
	for seed_value in sim.data.table("crops"):
		if InventoryOps.count(player["inv"], str(seed_value)) > 0:
			has_seed = true
			break
	if not has_seed:
		for seed_value in sim.data.table("crops"):
			var seed_id := str(seed_value)
			if sim.data.has_def("items", seed_id):
				return _pursue(sim, pid, state, seed_id, 1)
	return bool(sim.submit(pid, {"type": Ids.CMD_INTERACT, "structure_id": field_id}).get("ok", false))

static func _fish(sim: Simulation, pid: String, state: Dictionary) -> bool:
	var player: Dictionary = sim.world.players[pid]
	var fishing: Dictionary = player.get("fishing", {})
	if not fishing.is_empty():
		var elapsed := sim.world.tick - int(fishing.get("cast_tick", 0))
		if elapsed > FishingSystem.EXPIRE_TICKS:
			sim.submit(pid, {"type": Ids.CMD_FISH_REEL})
			return true
		if elapsed >= FishingSystem.BITE_DELAY_TICKS:
			var result := sim.submit(pid, {"type": Ids.CMD_FISH_REEL})
			if bool(result.get("ok", false)):
				state["stats"]["fish"] = int(state["stats"].get("fish", 0)) + 1
			return true
		return true
	if InventoryOps.count(player["inv"], "fishing_rod") < 1 and str(player.get("equip", {}).get("tool", "")) != "fishing_rod":
		return _pursue(sim, pid, state, "fishing_rod", 1)
	var here: Vector3 = player.get("pos", Vector3.ZERO)
	for k in 16:
		var angle := TAU * float(k) / 16.0
		var direction := Vector3(cos(angle), 0.0, sin(angle))
		var shore := here + direction * 3.0
		var water_probe := shore + direction * 2.0
		if TerrainSampler.is_water(sim.world.world_seed, shore.x, shore.z) or not TerrainSampler.is_water(sim.world.world_seed, water_probe.x, water_probe.z):
			continue
		if Vector2(shore.x - here.x, shore.z - here.z).length() > 2.2:
			AiBrain.set_dest(state, shore, 1.0)
			return true
		var yaw := atan2(-direction.x, -direction.z)
		sim.submit(pid, {"type": Ids.CMD_MOVE, "pos": here, "yaw": yaw})
		var cast := sim.submit(pid, {"type": Ids.CMD_FISH_CAST})
		return bool(cast.get("ok", false))
	return false

static func _build(sim: Simulation, pid: String, state: Dictionary) -> bool:
	var player: Dictionary = sim.world.players[pid]
	if InventoryOps.count(player["inv"], "wood") < 8:
		return _pursue(sim, pid, state, "wood", 8)
	if InventoryOps.count(player["inv"], "stone") < 4:
		return _pursue(sim, pid, state, "stone", 4)
	return false

static func _explore(sim: Simulation, pid: String, state: Dictionary) -> bool:
	if sim.world.tick < int(state.get("next_explore", 0)):
		return false
	var player: Dictionary = sim.world.players[pid]
	var curiosity := float(_traits(state).get("curiosity", 50)) / 100.0
	var skill := float(_traits(state).get("exploration_skill", 50)) / 100.0
	var radius := lerpf(24.0, 85.0, (curiosity + skill) * 0.5)
	var angle := sim.rng.randf_range(0.0, TAU)
	var distance := sim.rng.randf_range(18.0, radius)
	var target: Vector3 = player["pos"] + Vector3(cos(angle) * distance, 0.0, sin(angle) * distance)
	if TerrainSampler.is_water(sim.world.world_seed, target.x, target.z):
		return false
	WorldGenerator.ensure_around(sim, target, 1)
	AiBrain.set_dest(state, target, 2.5)
	state["next_explore"] = sim.world.tick + 1200
	state["stats"]["exploration_steps"] = int(state["stats"].get("exploration_steps", 0)) + 1
	return true

static func _support_nearby_player(sim: Simulation, pid: String, state: Dictionary) -> bool:
	var player: Dictionary = sim.world.players[pid]
	var best_id := ""
	var cooperation := float(_traits(state).get("cooperation", 50)) / 100.0
	var best_distance := lerpf(40.0, 100.0, cooperation)
	for other in sim.world.players:
		if str(other) == pid:
			continue
		var candidate: Dictionary = sim.world.players[other]
		if bool(candidate.get("is_ai", false)) or bool(candidate.get("ai_population", false)):
			continue
		if not bool(candidate.get("online", true)) or float(candidate.get("hp", 0.0)) <= 0.0:
			continue
		if int(candidate.get("map_id", 1)) != int(player.get("map_id", 1)):
			continue
		var pos: Vector3 = candidate.get("pos", Vector3.ZERO)
		var distance := Vector2(pos.x - player["pos"].x, pos.z - player["pos"].z).length()
		if distance < best_distance:
			best_distance = distance
			best_id = str(other)
	if best_id.is_empty():
		return false
	var target: Dictionary = sim.world.players[best_id]
	var target_pos: Vector3 = target.get("pos", Vector3.ZERO)
	if best_distance > 9.0:
		AiBrain.set_dest(state, target_pos + Vector3(2.0, 0.0, 2.0), 4.0)
		return true
	if AiBrain._fight_creatures(sim, pid, state, target_pos, 16.0):
		return true
	var traits := _traits(state)
	if float(traits.get("empathy", 50)) > 60.0 and float(traits.get("sociability", 50)) > 55.0 and sim.world.tick >= int(state.get("next_chat", 0)):
		var line := "Need a hand? I can help you gather or hunt."
		if int(traits.get("generosity", 50)) > 75:
			line = "I have spare supplies. Tell me what you need."
		_say(sim, pid, state, line)
		return true
	return false

static func _say(sim: Simulation, pid: String, state: Dictionary, message: String) -> void:
	if sim.world.tick < int(state.get("next_chat", 0)):
		return
	state["next_chat"] = sim.world.tick + 600
	var result := sim.submit(pid, {"type": Ids.CMD_CHAT, "text": message})
	if bool(result.get("ok", false)):
		state["stats"]["social_chats"] = int(state["stats"].get("social_chats", 0)) + 1

static func _remember_nearby(sim: Simulation, pid: String, state: Dictionary) -> void:
	var traits := _traits(state)
	var memory: Dictionary = state.get("memory", {})
	var relationships: Dictionary = memory.get("relationships", {})
	var observations: Array = memory.get("observations", [])
	var player: Dictionary = sim.world.players[pid]
	var radius := lerpf(10.0, 35.0, float(traits.get("perception", 50)) / 100.0)
	for other in sim.world.players:
		if str(other) == pid:
			continue
		var candidate: Dictionary = sim.world.players[other]
		if not bool(candidate.get("online", true)) or int(candidate.get("map_id", 1)) != int(player.get("map_id", 1)):
			continue
		var pos: Vector3 = candidate.get("pos", Vector3.ZERO)
		if Vector2(pos.x - player["pos"].x, pos.z - player["pos"].z).length() > radius:
			continue
		var old: Dictionary = relationships.get(str(other), {})
		relationships[str(other)] = {
			"name": str(candidate.get("name", "Player")),
			"last_seen_tick": sim.world.tick,
			"trust": int(old.get("trust", 50))
		}
		observations.append({"kind": "player_seen", "id": str(other), "tick": sim.world.tick})
	var memory_cap := clampi(int(traits.get("memory", 50)) / 3, 4, 32)
	while observations.size() > memory_cap:
		observations.pop_front()
	memory["relationships"] = relationships
	memory["observations"] = observations
	state["memory"] = memory

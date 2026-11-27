# STATUS: PARTIAL
# NOTE: headless-verified only; not tested on a phone
# Reuses AiBrain planning/care helpers and sends gameplay actions through Simulation.submit().
class_name AiPopulationBrain
extends RefCounted

const MOVE_INTERVAL := 5
const THINK_INTERVAL := 20
const MARKET_WATCHLIST := ["wood", "stone", "fiber", "resin", "berry", "raw_meat", "copper_ore", "iron_ore", "plank", "bread", "hide", "fish"]

static func new_state(profile: Dictionary, index: int) -> Dictionary:
	var state := AiBrain.new_state("neutral", "", index)
	state["brain_version"] = 2
	state["profile_id"] = str(profile.get("id", ""))
	state["profile"] = profile.duplicate(true)
	state["role"] = str(profile.get("role", "gatherer"))
	state["traits"] = (profile.get("traits", {}) as Dictionary).duplicate(true)
	state["think_interval"] = clampi(24 - int(float(profile.get("traits", {}).get("intelligence", 50)) / 20.0), 18, 24)
	state["move_interval"] = clampi(7 - int(float(profile.get("traits", {}).get("adaptability", 50)) / 25.0), 4, 7)
	state["think_phase"] = index % int(state["think_interval"])
	state["move_phase"] = index % int(state["move_interval"])
	state["goal_cursor"] = 0
	state["next_gear"] = 0
	state["next_chat"] = 0
	state["next_explore"] = 0
	state["memory"] = {"market": {}, "relationships": {}, "observations": [], "known_places": {}, "lessons": {}}
	state["rng_state"] = posmod(str(profile.get("id", index)).hash(), 2147483646) + 1
	state["activity_history"] = []
	state["activity_failures"] = {}
	state["activity_cooldowns"] = {}
	state["current_activity"] = ""
	state["activity_until"] = 0
	state["next_socialize"] = 0
	state["rest_until"] = 0
	state["stats"].merge({
		"buys": 0, "sells": 0, "fish": 0, "harvests": 0, "boss_hits": 0,
		"boss_kills": 0, "social_chats": 0, "exploration_steps": 0, "role_actions": 0
	}, true)
	return state

static func tick(sim: Simulation, pid: String, state: Dictionary, lod: int = 1) -> void:
	_migrate_state(state)
	if not sim.world.players.has(pid):
		return
	var player: Dictionary = sim.world.players[pid]
	if float(player.get("hp", 0.0)) <= 0.0 or bool(player.get("dead", false)):
		return
	var now := sim.world.tick
	var move_interval := clampi(int(state.get("move_interval", MOVE_INTERVAL)), 3, 8)
	var think_interval := clampi(int(state.get("think_interval", THINK_INTERVAL)), 12, 30)
	if now % (move_interval * lod) == int(state.get("move_phase", 0)):
		AiBrain._advance(sim, pid, state, float(lod))
	if now % (think_interval * lod) == int(state.get("think_phase", 0)):
		_think(sim, pid, state)


static func _migrate_state(state: Dictionary) -> void:
	if int(state.get("brain_version", 0)) >= 2:
		return
	var role := str(state.get("role", "gatherer"))
	var profile: Dictionary = state.get("profile", {})
	var profile_id := str(state.get("profile_id", profile.get("id", "legacy_ai")))
	var canonical := {}
	for index in AiPopulationProfiles.count():
		var candidate := AiPopulationProfiles.get_profile(index)
		if str(candidate.get("id", "")) == profile_id:
			canonical = candidate
			break
	if canonical.is_empty():
		canonical = AiPopulationProfiles.get_profile(0)
	# Refresh descriptive profile fields while preserving already-earned trait values in older saves.
	for key in ["id", "name", "gender", "role", "focus_items", "desired_items", "quirks"]:
		if canonical.has(key):
			profile[key] = canonical[key]
	if not profile.has("traits"):
		profile["traits"] = state.get("traits", canonical.get("traits", {}))
	state["profile"] = profile
	state["profile_id"] = str(profile.get("id", profile_id))
	state["role"] = str(profile.get("role", role))
	if not state.has("traits"):
		state["traits"] = profile.get("traits", canonical.get("traits", {})).duplicate(true)
	if not state.has("memory"):
		state["memory"] = {}
	var memory: Dictionary = state.get("memory", {})
	for key in ["market", "relationships", "observations", "known_places", "lessons"]:
		if not memory.has(key):
			memory[key] = {} if key in ["market", "relationships", "known_places", "lessons"] else []
	state["memory"] = memory
	for key in ["activity_history", "activity_failures", "activity_cooldowns"]:
		if not state.has(key):
			state[key] = [] if key == "activity_history" else {}
	for key in ["current_activity", "goal_item"]:
		if not state.has(key):
			state[key] = ""
	for key in ["activity_until", "next_socialize", "rest_until", "goal_until", "think_interval", "move_interval"]:
		if not state.has(key):
			state[key] = 0
	if not state.has("rng_state"):
		state["rng_state"] = posmod(profile_id.hash(), 2147483646) + 1
	if int(state.get("think_interval", 0)) <= 0: state["think_interval"] = THINK_INTERVAL
	if int(state.get("move_interval", 0)) <= 0: state["move_interval"] = MOVE_INTERVAL
	if not state.has("stats"):
		state["stats"] = {}
	state["stats"].merge({
		"buys": 0, "sells": 0, "fish": 0, "harvests": 0, "boss_hits": 0,
		"boss_kills": 0, "social_chats": 0, "exploration_steps": 0, "role_actions": 0,
		"gathers": 0, "crafts": 0, "builds": 0, "kills": 0, "eats": 0, "drinks": 0
	}, false)
	state["brain_version"] = 2

static func _think(sim: Simulation, pid: String, state: Dictionary) -> void:
	var player: Dictionary = sim.world.players[pid]
	state["_memo"] = {}
	_remember_nearby(sim, pid, state)
	if AiBrain._care(sim, pid, state) or AiBrain._recover_bag(sim, pid, state):
		return
	var traits := _traits(state)
	# Survival decisions happen before profession goals, as they would for a real player.
	if _seek_warmth(sim, pid, state):
		return
	if float(player.get("stamina", 100.0)) < lerpf(22.0, 42.0, float(traits.get("stamina_management", 50)) / 100.0):
		state["rest_until"] = maxi(int(state.get("rest_until", 0)), sim.world.tick + 80)
		return
	if sim.world.tick < int(state.get("rest_until", 0)):
		return
	if sim.world.tick >= int(state.get("next_gear", 0)):
		state["next_gear"] = sim.world.tick + 600
		AiBrain._gear_up(sim, pid, state)

	if AiBrain.safety_reflex(sim, pid, state):
		return
	if AiMarket.step(sim, pid, state):
		return
	# Finish the house once started: committed building work continues until the commitment window ends.
	if str(state.get("current_activity", "")) == "build" and sim.world.tick < int(state.get("activity_until", 0)) and not _home_done(sim, state):
		if _colony_home(sim, pid, state):
			return
	var candidates := _rank_activities(sim, pid, state)
	for candidate in candidates:
		var activity := str(candidate.get("id", ""))
		if activity.is_empty():
			continue
		if int(state.get("activity_cooldowns", {}).get(activity, 0)) > sim.world.tick:
			continue
		if _run_activity(sim, pid, state, activity):
			state["current_activity"] = activity
			state["activity_until"] = sim.world.tick + int(lerpf(100.0, 500.0, float(traits.get("patience", 50)) / 100.0))
			state["last_activity"] = activity
			state["last_activity_tick"] = sim.world.tick
			state["activity_failures"][activity] = 0
			var memory: Dictionary = state.get("memory", {})
			var lessons: Dictionary = memory.get("lessons", {})
			lessons[activity] = mini(100, int(lessons.get(activity, 0)) + 1 + int(float(traits.get("learning", 50)) / 25.0))
			memory["lessons"] = lessons
			state["memory"] = memory
			var history: Array = state.get("activity_history", [])
			history.append({"id": activity, "tick": sim.world.tick})
			while history.size() > 12:
				history.pop_front()
			state["activity_history"] = history
			state["stats"]["role_actions"] = int(state["stats"].get("role_actions", 0)) + 1
			return
		var failures: Dictionary = state.get("activity_failures", {})
		var fail_count := int(failures.get(activity, 0)) + 1
		failures[activity] = mini(fail_count, 8)
		state["activity_failures"] = failures
		var cooldowns: Dictionary = state.get("activity_cooldowns", {})
		var learning_factor := 1.25 - float(traits.get("learning", 50)) * 0.006
		cooldowns[activity] = sim.world.tick + mini(1800, int(80.0 * fail_count * fail_count * learning_factor))
		state["activity_cooldowns"] = cooldowns
	# No useful task: retain a safe, low-pressure lifestyle loop rather than repeatedly retrying blocked goals.
	AiBrain._lifestyle(sim, pid, state, Vector3.INF, 0.0)

static func _rank_activities(sim: Simulation, pid: String, state: Dictionary) -> Array:
	var player: Dictionary = sim.world.players[pid]
	var traits := _traits(state)
	var role := str(state.get("role", "gatherer"))
	var hour := float(sim.world.hour)
	var candidates: Array = []
	var kinds := ["role", "market", "combat", "social", "explore", "farm", "fish", "build", "tame", "lifestyle"]
	for kind in kinds:
		var score := 10.0
		match kind:
			"role":
				score = 44.0
				match role:
					"boss_raider": score += float(traits.get("combat_skill", 50)) * 0.28 + float(traits.get("teamwork", 50)) * 0.16
					"hunter": score += float(traits.get("combat_skill", 50)) * 0.30 + float(traits.get("perception", 50)) * 0.12
					"trader": score += float(traits.get("market_awareness", 50)) * 0.30 + float(traits.get("negotiation", 50)) * 0.20
					"shopper": score += float(traits.get("market_awareness", 50)) * 0.22 + float(traits.get("caution", 50)) * 0.16
					"farmer": score += float(traits.get("gathering_skill", 50)) * 0.20 + float(traits.get("patience", 50)) * 0.20
					"fisher": score += float(traits.get("patience", 50)) * 0.24 + float(traits.get("perception", 50)) * 0.18
					"builder": score += float(traits.get("crafting_skill", 50)) * 0.24 + float(traits.get("creativity", 50)) * 0.18
					"explorer": score += float(traits.get("exploration_skill", 50)) * 0.28 + float(traits.get("curiosity", 50)) * 0.18
					"social_helper": score += float(traits.get("empathy", 50)) * 0.22 + float(traits.get("cooperation", 50)) * 0.18
					_: score += float(traits.get("gathering_skill", 50)) * 0.20 + float(traits.get("resourcefulness", 50)) * 0.12
			"tame":
				score = 14.0 + float(traits.get("patience", 50)) * 0.12 + float(traits.get("curiosity", 50)) * 0.1
				if role == "farmer": score += 14.0
				if AiTamer.pets_of(sim, pid) >= AiTamer.MAX_PETS: score = 0.0
				if str(state.get("tame", {}).get("cid", "")) != "": score += 75.0     # finish what I started (commit until captured or given up)
			"market":
				score = 17.0 + float(traits.get("market_awareness", 50)) * 0.16 + float(traits.get("negotiation", 50)) * 0.08
				if role in ["trader", "shopper"]: score += 25.0
				if Currency.total(player.get("inv", {})) < 12: score += 8.0
			"combat":
				score = 8.0 + float(traits.get("combat_skill", 50)) * 0.12 + float(traits.get("courage", 50)) * 0.10 + float(traits.get("aggression", 50)) * 0.08
				if role in ["hunter", "boss_raider"]: score += 18.0
				if float(player.get("hp", 100.0)) < 55.0: score -= 45.0
				if _nearest_boss(sim, player) != "": score += 22.0 if role == "boss_raider" else 5.0
			"social":
				score = 5.0 + float(traits.get("sociability", 50)) * 0.18 + float(traits.get("empathy", 50)) * 0.12
				if role == "social_helper": score += 14.0
				if _has_social_target(sim, pid, state): score += 18.0
			"explore":
				score = 7.0 + float(traits.get("curiosity", 50)) * 0.18 + float(traits.get("exploration_skill", 50)) * 0.18
				if role == "explorer": score += 23.0
			"farm":
				score = 3.0 + float(traits.get("patience", 50)) * 0.08
				if role == "farmer": score += 42.0
				if str(sim.world.flags.get("weather", "clear")) == "rain": score += 4.0
			"fish":
				score = 3.0 + float(traits.get("patience", 50)) * 0.08 + float(traits.get("perception", 50)) * 0.06
				if role == "fisher": score += 42.0
			"build":
				score = 4.0 + float(traits.get("creativity", 50)) * 0.10 + float(traits.get("discipline", 50)) * 0.08
				if role == "builder": score += 40.0
				if (state.get("home", []) as Array).size() >= 2 and not _home_done(sim, state):
					score += 22.0 + float(traits.get("ambition", 50)) * 0.1     # everyone wants a roof over their head
			"lifestyle":
				score = 12.0 + float(traits.get("adaptability", 50)) * 0.05
		# Daily rhythm creates different activity patterns without hard-locking a profession.
		if hour >= 5.0 and hour < 10.0 and kind in ["role", "farm", "explore"]: score += 6.0
		elif hour >= 10.0 and hour < 16.0 and kind in ["market", "build", "role"]: score += 5.0
		elif hour >= 16.0 and hour < 21.0 and kind in ["social", "fish"]: score += 6.0
		elif (hour >= 21.0 or hour < 5.0) and kind in ["social", "explore", "combat"]: score -= 5.0
		# Personality quirks are behavioral modifiers, not just labels in the character sheet.
		var quirks: Array = _profile(state).get("quirks", [])
		if "bargain_hunter" in quirks and kind == "market": score += 10.0
		if "wanderer" in quirks and kind == "explore": score += 9.0
		if "homebody" in quirks and kind == "explore": score -= 9.0
		if "night_owl" in quirks and hour >= 20.0: score += 6.0
		if "early_bird" in quirks and hour >= 5.0 and hour < 9.0: score += 6.0
		if "helpful" in quirks and kind == "social": score += 8.0
		if "collector" in quirks and kind == "role": score += 5.0
		# A short commitment makes them finish a plan instead of changing their mind every second.
		if str(state.get("current_activity", "")) == kind and sim.world.tick < int(state.get("activity_until", 0)): score += 13.0
		var failures: Dictionary = state.get("activity_failures", {})
		score -= float(failures.get(kind, 0)) * 3.5
		var lessons: Dictionary = state.get("memory", {}).get("lessons", {})
		score += minf(8.0, float(lessons.get(kind, 0)) * 0.12) * (float(traits.get("learning", 50)) / 100.0)
		var history: Array = state.get("activity_history", [])
		var repeats := 0
		for entry in history:
			if str(entry.get("id", "")) == kind: repeats += 1
		score -= float(repeats) * (1.8 + float(traits.get("adaptability", 50)) * 0.025)
		# Small per-agent deterministic variation stops all 50 agents choosing in lockstep.
		score += (_random01(state) - 0.5) * lerpf(4.0, 14.0, float(traits.get("adaptability", 50)) / 100.0)
		candidates.append({"id": kind, "score": score})
	candidates.sort_custom(func(a, b): return float(a.get("score", 0.0)) > float(b.get("score", 0.0)))
	return candidates

static func _run_activity(sim: Simulation, pid: String, state: Dictionary, activity: String) -> bool:
	match activity:
		"role":
			return _run_profession(sim, pid, state)
		"market":
			_market_observe(sim, pid, state)
			if _market_sell(sim, pid, state): return true
			if _market_arbitrage(sim, pid, state): return true
			if _market_buy(sim, pid, state): return true
			return false
		"combat":
			if _raid_boss(sim, pid, state): return true
			return _hunt(sim, pid, state)
		"social":
			if _socialize_population(sim, pid, state): return true
			return _support_nearby_player(sim, pid, state)
		"explore":
			return _explore(sim, pid, state)
		"farm":
			return _farm(sim, pid, state)
		"fish":
			return _fish(sim, pid, state)
		"tame":
			return AiTamer.step(sim, pid, state)
		"build":
			if _colony_home(sim, pid, state): return true
			if AiBrain._make_camp(sim, pid, state): return true
			return _build(sim, pid, state)
		"lifestyle":
			AiBrain._lifestyle(sim, pid, state, Vector3.INF, 0.0)
			return true
	return false

static func _run_profession(sim: Simulation, pid: String, state: Dictionary) -> bool:
	var role := str(state.get("role", "gatherer"))
	match role:
		"boss_raider":
			if _nearest_boss(sim, sim.world.players[pid]) != "" and _raid_boss(sim, pid, state): return true
			if _market_buy(sim, pid, state): return true
			if _raid_boss(sim, pid, state): return true
		"hunter":
			if _hunt(sim, pid, state): return true
			if _market_buy(sim, pid, state): return true
		"trader":
			_market_observe(sim, pid, state)
			if _market_sell(sim, pid, state): return true
			if _market_arbitrage(sim, pid, state): return true
			if _market_buy(sim, pid, state): return true
		"shopper":
			_market_observe(sim, pid, state)
			if _market_buy(sim, pid, state): return true
			if _market_sell(sim, pid, state): return true
		"farmer":
			if _farm(sim, pid, state): return true
		"fisher":
			if _fish(sim, pid, state): return true
		"builder":
			if AiBrain._make_camp(sim, pid, state): return true
			if _build(sim, pid, state): return true
		"explorer":
			if _explore(sim, pid, state): return true
		"social_helper":
			if _socialize_population(sim, pid, state): return true
			if _support_nearby_player(sim, pid, state): return true
	return _role_goal(sim, pid, state)

static func _random01(state: Dictionary) -> float:
	var seed := int(state.get("rng_state", posmod(str(state.get("profile_id", "ai")).hash(), 2147483646) + 1))
	seed = int((seed * 48271) % 2147483647)
	if seed <= 0: seed = 1
	state["rng_state"] = seed
	return float(seed) / 2147483647.0

static func _nearest_boss(sim: Simulation, player: Dictionary) -> String:
	var best := ""
	var best_distance := 220.0
	var pos: Vector3 = player.get("pos", Vector3.ZERO)
	var map_id := int(player.get("map_id", 1))
	for cid in sim.world.creatures:
		var creature: Dictionary = sim.world.creatures[cid]
		if not bool(creature.get("alive", true)) or not bool(creature.get("boss", false) or creature.get("dungeon_boss", false)):
			continue
		if int(creature.get("map_id", map_id)) != map_id: continue
		var cpos: Vector3 = creature.get("pos", Vector3.ZERO)
		var distance := Vector2(cpos.x - pos.x, cpos.z - pos.z).length()
		if distance < best_distance:
			best_distance = distance
			best = str(cid)
	return best

static func _has_social_target(sim: Simulation, pid: String, state: Dictionary) -> bool:
	var player: Dictionary = sim.world.players[pid]
	var radius := lerpf(8.0, 28.0, float(_traits(state).get("perception", 50)) / 100.0)
	for other in sim.world.players:
		if str(other) == pid: continue
		var candidate: Dictionary = sim.world.players[other]
		if not bool(candidate.get("online", true)) or int(candidate.get("map_id", 1)) != int(player.get("map_id", 1)): continue
		var pos: Vector3 = candidate.get("pos", Vector3.ZERO)
		if Vector2(pos.x - player["pos"].x, pos.z - player["pos"].z).length() <= radius: return true
	return false

static func _seek_warmth(sim: Simulation, pid: String, state: Dictionary) -> bool:
	var player: Dictionary = sim.world.players[pid]
	var temperature := float(player.get("body_temp", 50.0))
	if temperature >= 23.0: return false
	var here: Vector3 = player.get("pos", Vector3.ZERO)
	var best := Vector3.INF
	var best_distance := 55.0
	for sid in sim.world.structures:
		var structure: Dictionary = sim.world.structures[sid]
		if str(structure.get("building_id", "")) not in ["campfire", "bonfire"]: continue
		if int(structure.get("map_id", 1)) != int(player.get("map_id", 1)): continue
		var pos: Vector3 = structure.get("pos", Vector3.ZERO)
		var distance := Vector2(pos.x - here.x, pos.z - here.z).length()
		if distance < best_distance:
			best_distance = distance
			best = pos
	if best != Vector3.INF:
		if best_distance > 6.0:
			AiBrain.set_dest(state, best, 4.0)
			return true
		AiBrain.clear_dest(state)
		return true
	if temperature < 14.0:
		return AiBrain._make_camp(sim, pid, state)
	return false

static func _socialize_population(sim: Simulation, pid: String, state: Dictionary) -> bool:
	var player: Dictionary = sim.world.players[pid]
	var traits := _traits(state)
	if float(traits.get("sociability", 50)) < 48.0 and float(traits.get("empathy", 50)) < 60.0:
		return false
	if sim.world.tick < int(state.get("next_socialize", 0)):
		return false
	var best_id := ""
	var best_score := -1e9
	var best_distance := 32.0
	for other in sim.world.players:
		if str(other) == pid: continue
		var candidate: Dictionary = sim.world.players[other]
		if not bool(candidate.get("online", true)) or float(candidate.get("hp", 0.0)) <= 0.0: continue
		if int(candidate.get("map_id", 1)) != int(player.get("map_id", 1)): continue
		var other_pos: Vector3 = candidate.get("pos", Vector3.ZERO)
		var distance := Vector2(other_pos.x - player["pos"].x, other_pos.z - player["pos"].z).length()
		if distance > best_distance: continue
		var is_population_ai := bool(candidate.get("ai_population", false))
		var old: Dictionary = state.get("memory", {}).get("relationships", {}).get(str(other), {})
		var last_interaction := int(old.get("last_interaction_tick", -999999))
		if sim.world.tick - last_interaction < 3600: continue
		var affinity := 0.0
		if is_population_ai:
			var other_state: Dictionary = sim.world.flags.get("ai_population", {}).get("agents", {}).get(str(other), {})
			affinity += 10.0 if str(other_state.get("role", "")) == str(state.get("role", "")) else 0.0
			affinity += float(other_state.get("traits", {}).get("teamwork", 50)) * 0.08
		else:
			affinity += 8.0
		affinity += float(traits.get("empathy", 50)) * 0.08
		affinity += float(traits.get("sociability", 50)) * 0.06
		affinity -= float(last_interaction + 999999) * 0.000001
		var score := affinity - distance * 0.45 + _random01(state) * 4.0
		if score > best_score:
			best_score = score
			best_id = str(other)
			best_distance = distance
	if best_id.is_empty():
		return false
	var target: Dictionary = sim.world.players[best_id]
	var target_pos: Vector3 = target.get("pos", Vector3.ZERO)
	if best_distance > 5.0:
		var offset := Vector3(2.0, 0.0, 1.5) if int(str(state.get("profile_id", "0")).hash()) % 2 == 0 else Vector3(-2.0, 0.0, -1.5)
		AiBrain.set_dest(state, target_pos + offset, 3.0)
		state["next_socialize"] = sim.world.tick + 160
		return true
	AiBrain.clear_dest(state)
	var memory: Dictionary = state.get("memory", {})
	var relationships: Dictionary = memory.get("relationships", {})
	var relation: Dictionary = relationships.get(best_id, {})
	relation["last_interaction_tick"] = sim.world.tick
	relation["trust"] = clampi(int(relation.get("trust", 50)) + 1, 0, 100)
	relation["name"] = str(target.get("name", "Player"))
	relationships[best_id] = relation
	memory["relationships"] = relationships
	state["memory"] = memory
	state["next_socialize"] = sim.world.tick + 3600 + int(_random01(state) * 7200.0)
	if float(traits.get("sociability", 50)) > 72.0 and _random01(state) < 0.28:
		var lines := ["Hey, how's your day going?", "Found anything useful around here?", "I'm working nearby. Need a hand?", "This area looks promising.", "Good to see another traveler."]
		_say(sim, pid, state, str(lines[int(_random01(state) * lines.size())]))
	return true

static func _traits(state: Dictionary) -> Dictionary:
	return state.get("traits", {})

static func _profile(state: Dictionary) -> Dictionary:
	return state.get("profile", {})

static func _role_goal(sim: Simulation, pid: String, state: Dictionary) -> bool:
	var goals: Array = _profile(state).get("focus_items", [])
	if goals.is_empty():
		return false
	var player: Dictionary = sim.world.players[pid]
	var traits := _traits(state)
	var chosen := ""
	var chosen_count := 1
	var best_score := -1e9
	var committed := str(state.get("goal_item", ""))
	var committed_until := int(state.get("goal_until", 0))
	for index in goals.size():
		var item_id := str(goals[index])
		if not sim.data.has_def("items", item_id):
			continue
		var wanted := 1
		if item_id in ["wood", "stone", "iron_ore", "copper_ore", "wheat", "carrot", "raw_meat"]:
			wanted = clampi(1 + int((int(traits.get("ambition", 50)) + int(traits.get("gathering_skill", 50)) + int(traits.get("intelligence", 50))) / 150), 1, 3)
		var owned := AiBrain._have(player, item_id)
		if owned >= wanted:
			continue
		var score := 40.0 - float(index) * 5.0
		score += float(traits.get("ambition", 50)) * 0.10
		score += float(traits.get("intelligence", 50)) * 0.08
		score += float(traits.get("resourcefulness", 50)) * 0.06
		score -= float(owned) * 18.0
		if item_id in _profile(state).get("desired_items", []):
			score += 8.0
		if committed == item_id and sim.world.tick < committed_until:
			score += 18.0
		if int(state.get("blocked", {}).get(item_id, 0)) > sim.world.tick:
			score -= 50.0
		score += _random01(state) * 4.0
		if score > best_score:
			best_score = score
			chosen = item_id
			chosen_count = wanted
	if chosen.is_empty():
		state["goal_item"] = ""
		return false
	state["goal_item"] = chosen
	state["goal_until"] = sim.world.tick + int(lerpf(180.0, 900.0, float(traits.get("patience", 50)) / 100.0))
	return _pursue(sim, pid, state, chosen, chosen_count)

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
			var craft_result := sim.submit(pid, {"type": Ids.CMD_CRAFT, "recipe_id": str(step.get("recipe", "")), "count": 1})
			if bool(craft_result.get("ok", false)):
				state["stats"]["crafts"] = int(state["stats"].get("crafts", 0)) + 1
				return true
			state["blocked"][str(step.get("recipe", ""))] = sim.world.tick + 1200
			return false
		"station":
			var here: Vector3 = player.get("pos", Vector3.ZERO)
			for offset in [Vector3(2.5, 0, 0), Vector3(-3.5, 0, 2), Vector3(0, 0, 4.5), Vector3(5, 0, -3)]:
				var station_result := sim.submit(pid, {"type": Ids.CMD_PLACE_STRUCTURE, "building_id": str(step.get("building", "")), "pos": here + offset, "yaw": 0.0})
				if bool(station_result.get("ok", false)):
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
	if str(state.get("role", "")) in ["trader", "shopper"]:
		items.append_array(MARKET_WATCHLIST)
	var unique_items := {}
	var learning := int(_traits(state).get("learning", 50))
	for item_value in items:
		var item_id := str(item_value)
		if unique_items.has(item_id): continue
		unique_items[item_id] = true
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
	var failure_key := "trade:%s:%s" % [str(shop.get("shop_id", "")), item_id]
	state["blocked"][failure_key] = sim.world.tick + 600
	return false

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
		if Currency.is_currency(item_id) or not sim.data.has_def("items", item_id):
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
	if shop.is_empty() or Currency.total(player["inv"]) < int(shop.get("price", 0)):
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
		if Currency.total(player["inv"]) < price:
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
	var candidate_items: Array = []
	candidate_items.append_array(MARKET_WATCHLIST)
	candidate_items.append_array(_profile(state).get("focus_items", []))
	candidate_items.append_array(_profile(state).get("desired_items", []))
	candidate_items.append_array(state.get("memory", {}).get("market", {}).keys())
	var seen_items := {}
	for item_value in candidate_items:
		var item_id := str(item_value)
		if seen_items.has(item_id): continue
		seen_items[item_id] = true
		var item_def := sim.data.get_def("items", item_id)
		if not str(item_def.get("slot", "")).is_empty() or bool(item_def.get("quest", false)) or item_id in _profile(state).get("desired_items", []):
			continue
		var low := _best_shop(sim, pid, item_id, "sells", true)
		var high := _best_shop(sim, pid, item_id, "buys", false)
		if low.is_empty() or high.is_empty():
			continue
		if str(low.get("shop_id", "")) == str(high.get("shop_id", "")):
			continue
		var gross_margin := int(high.price) - int(low.price)
		var low_pos: Vector3 = low.get("pos", Vector3.ZERO)
		var high_pos: Vector3 = high.get("pos", Vector3.ZERO)
		var route_distance := float(low.get("distance", 0.0)) + Vector2(high_pos.x - low_pos.x, high_pos.z - low_pos.z).length()
		var travel_cost := int(ceil(route_distance * 0.035))
		var risk_buffer := maxi(2, int(float(low.price) * (0.08 + float(_traits(state).get("caution", 50)) * 0.001)))
		var margin := gross_margin - travel_cost - risk_buffer
		if margin > best_margin and (InventoryOps.count(player["inv"], item_id) > 0 or Currency.total(player["inv"]) >= int(low.price) + risk_buffer):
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
	# Raiders form a temporary squad around the same boss instead of arriving as isolated attackers.
	var nearby_raiders := 1
	var population_agents: Dictionary = sim.world.flags.get("ai_population", {}).get("agents", {})
	for ally_id in population_agents:
		if str(ally_id) == pid or not sim.world.players.has(str(ally_id)):
			continue
		var ally_state: Dictionary = population_agents[ally_id]
		if str(ally_state.get("role", "")) not in ["boss_raider", "hunter"]:
			continue
		var ally: Dictionary = sim.world.players[str(ally_id)]
		if int(ally.get("map_id", 1)) != map_id or float(ally.get("hp", 0.0)) <= 0.0:
			continue
		var ally_pos: Vector3 = ally.get("pos", Vector3.ZERO)
		if Vector2(ally_pos.x - boss_pos.x, ally_pos.z - boss_pos.z).length() <= 48.0:
			nearby_raiders += 1
	var required_raiders := clampi(2 + int(float(boss.get("max_hp", 100.0)) / 420.0), 2, 4)
	var boss_wait_until := int(state.get("boss_wait_until", 0))
	var rally_angle := float(posmod(str(state.get("profile_id", "0")).hash(), 628)) / 100.0
	var rally_position := boss_pos + Vector3(cos(rally_angle), 0.0, sin(rally_angle)) * 5.0
	var wait_target := str(state.get("boss_wait_target", ""))
	var wait_done := str(state.get("boss_wait_done", ""))
	if nearby_raiders >= required_raiders:
		state["boss_wait_done"] = ""
		state["boss_wait_target"] = best_id
		state["boss_wait_until"] = 0
	elif wait_done != best_id:
		if wait_target != best_id:
			state["boss_wait_target"] = best_id
			state["boss_wait_until"] = sim.world.tick + int(lerpf(80.0, 220.0, float(traits.get("teamwork", 50)) / 100.0))
			boss_wait_until = int(state["boss_wait_until"])
		if sim.world.tick < boss_wait_until:
			if Vector2(player["pos"].x - rally_position.x, player["pos"].z - rally_position.z).length() > 2.2:
				AiBrain.set_dest(state, rally_position, 1.8)
			return true
		state["boss_wait_done"] = best_id
	state["boss_wait_until"] = 0
	var courage := float(traits.get("courage", 50))
	var risk := float(traits.get("risk_tolerance", 50))
	var survival := float(traits.get("survival_instinct", 50))
	var confidence := float(traits.get("confidence", 50))
	var stress := float(traits.get("stress_control", 50))
	var retreat_at := clampf(65.0 - courage * 0.20 - risk * 0.20 - confidence * 0.10 + survival * 0.12 + stress * 0.08, 18.0, 75.0)
	if float(player.get("hp", 100.0)) < retreat_at:
		var away: Vector3 = (player["pos"] - boss_pos).normalized()
		if away.length() < 0.1:
			away = Vector3.RIGHT
		AiBrain.set_dest(state, player["pos"] + away * 14.0, 2.0)
		return true
	var reach := float(EquipmentSystem.stats_of(sim, pid).reach)
	if Vector2(player["pos"].x - boss_pos.x, player["pos"].z - boss_pos.z).length() > reach + 0.3:
		var profile_hash: int = absi(str(state.get("profile_id", "")).hash())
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

static func _home_done(sim: Simulation, state: Dictionary) -> bool:
	var home := AiResident._home_pos(state)
	for bid in AiResident.HOME_PLAN:
		if int(state.get("home_fail_" + bid, 0)) > 6: continue
		if not AiResident._has_home_piece(sim, bid, home): return false
	return true

## Build the agent's own house plot in its colony (campfire, hut, bed, crop field) with the same program AI 3AGHI uses.
static func _colony_home(sim: Simulation, pid: String, state: Dictionary) -> bool:
	if (state.get("home", []) as Array).size() < 2:
		return false
	if not state["stats"].has("builds"):
		state["stats"]["builds"] = 0
	return AiResident._home_program(sim, pid, state)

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
	var angle := _random01(state) * TAU
	var distance := lerpf(18.0, radius, _random01(state))
	var target: Vector3 = player["pos"] + Vector3(cos(angle) * distance, 0.0, sin(angle) * distance)
	var known: Dictionary = state.get("memory", {}).get("known_places", {})
	var map_key := str(int(player.get("map_id", 1)))
	var last_target: Array = known.get(map_key, [])
	if last_target.size() >= 2:
		var previous := Vector3(float(last_target[0]), 0.0, float(last_target[1]))
		if Vector2(previous.x - target.x, previous.z - target.z).length() < 24.0:
			angle += PI * 0.65
			target = player["pos"] + Vector3(cos(angle) * distance, 0.0, sin(angle) * distance)
	if TerrainSampler.is_water(sim.world.world_seed, target.x, target.z):
		return false
	WorldGenerator.ensure_around(sim, target, 1)
	AiBrain.set_dest(state, target, 2.5)
	known[map_key] = [target.x, target.z, sim.world.tick]
	var memory: Dictionary = state.get("memory", {})
	memory["known_places"] = known
	state["memory"] = memory
	state["next_explore"] = sim.world.tick + int(lerpf(900.0, 2400.0, float(_traits(state).get("patience", 50)) / 100.0))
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
		old["name"] = str(candidate.get("name", "Player"))
		old["last_seen_tick"] = sim.world.tick
		old["trust"] = int(old.get("trust", 50))
		old["last_interaction_tick"] = int(old.get("last_interaction_tick", -999999))
		old["last_help_tick"] = int(old.get("last_help_tick", -999999))
		relationships[str(other)] = old
		var recently_seen := false
		if not observations.is_empty():
			var last_observation: Dictionary = observations[observations.size() - 1]
			recently_seen = str(last_observation.get("id", "")) == str(other) and sim.world.tick - int(last_observation.get("tick", 0)) < 200
		if not recently_seen:
			observations.append({"kind": "player_seen", "id": str(other), "tick": sim.world.tick})
	var memory_cap := clampi(int(traits.get("memory", 50)) / 3, 4, 32)
	while observations.size() > memory_cap:
		observations.pop_front()
	memory["relationships"] = relationships
	memory["observations"] = observations
	state["memory"] = memory

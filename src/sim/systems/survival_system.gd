# STATUS: DONE
# PHASE: 0
# DEPENDS: src/sim/sim_system.gd, src/sim/rules.gd
# SPEC: Hunger, thirst and health. Food and water drain over time; at zero the player takes
#   damage, when both are above 30 health regenerates. Death respawns the player at the spawn
#   point with half stats. Sends a private EVT_VITALS to each player once per second.
#   Phase 2 will add temperature, status effects and sleep through other systems.
class_name SurvivalSystem
extends SimSystem

const FOOD_DRAIN_PER_S := 0.11
const WATER_DRAIN_PER_S := 0.17
const REGEN_PER_S := 1.5
const STARVE_DAMAGE_PER_S := 1.2
const VITALS_EVERY_TICKS := 20
const BODY_TEMP_MIN := 0.0
const BODY_TEMP_MAX := 100.0
const COLD_DAMAGE_PER_S := 0.65
const HEAT_DAMAGE_PER_S := 0.45
const DEATH_BAGS_KEY := "death_bags"
const CAMPFIRE_WARMTH_RADIUS := 8.0

func setup(sim: Simulation) -> void:
	sim.register_command(Ids.CMD_RECOVER_DEATH_BAG, _cmd_recover_death_bag)

var _fires: Array = []
var _fires_for := -1

func tick(sim: Simulation, dt: float) -> void:
	var announce := sim.world.tick % VITALS_EVERY_TICKS == 0
	# Fire positions are looked up once per second (or when buildings are added/removed), not scanned per player per tick.
	if sim.world.tick % 20 == 0 or sim.world.structures.size() != _fires_for:
		_fires.clear()
		_fires_for = sim.world.structures.size()
		for sid in sim.world.structures:
			var fs: Dictionary = sim.world.structures[sid]
			if str(fs.get("building_id", fs.get("type", ""))) in ["campfire", "bonfire"]:
				_fires.append(fs.get("pos", Vector3.ZERO))
	for pid in sim.world.players:
		var p: Dictionary = sim.world.players[pid]
		var drain_scale := 0.6 if StatusEffectSystem.has(p, "well_fed") else 1.0
		SurvivalSystem.regen_stamina(p, dt, sim.world.tick)
		var food := maxf(0.0, float(p["food"]) - FOOD_DRAIN_PER_S * drain_scale * dt)
		var water := maxf(0.0, float(p["water"]) - WATER_DRAIN_PER_S * dt)
		var hp := float(p["hp"])
		if hp <= 0.0:                      # PvP / combat clamp health to exactly 0: that must be a death, not a regen tick
			_die(sim, p)
			continue
		# Lightweight temperature/wetness survival loop. Heat sources and shelter matter,
		# while rain and night make exposed travel more dangerous.
		var weather := str(sim.world.flags.get("weather", "clear"))
		var body_temp := float(p.get("body_temp", 50.0))
		var wetness := float(p.get("wetness", 0.0))
		var pos: Vector3 = p.get("pos", Vector3.ZERO)
		var near_fire := false
		for fire_pos in _fires:
			if Vector2(pos.x - fire_pos.x, pos.z - fire_pos.z).length() <= CAMPFIRE_WARMTH_RADIUS:
				near_fire = true
				break
		var ambient_target := 50.0
		var warmth := 0.0
		for slot in p.get("equip", {}):
			var iid := str(p["equip"].get(slot, ""))
			if iid.is_empty(): continue
			warmth += float(sim.data.get_def("items", iid).get("warmth", 0.0))
		ambient_target = clampf(ambient_target + warmth * 0.4, 0.0, 100.0)
		if TimeSystem.is_night(sim.world.hour): ambient_target -= 12.0
		if weather == "rain": ambient_target -= 8.0
		if weather == "storm": ambient_target -= 16.0
		if weather == "fog": ambient_target -= 4.0
		if near_fire: ambient_target += 30.0
		if weather in ["rain", "storm"] and not near_fire: wetness = minf(100.0, wetness + 2.0 * dt)
		else: wetness = maxf(0.0, wetness - (3.0 if near_fire else 0.35) * dt)
		ambient_target -= wetness * 0.12
		body_temp = move_toward(body_temp, clampf(ambient_target, 0.0, 100.0), 2.4 * dt)
		if body_temp < 12.0: hp -= COLD_DAMAGE_PER_S * (12.0 - body_temp) / 12.0 * dt
		elif body_temp > 92.0: hp -= HEAT_DAMAGE_PER_S * (body_temp - 92.0) / 8.0 * dt
		p["body_temp"] = body_temp
		p["wetness"] = wetness
		if food <= 0.0 or water <= 0.0:
			hp -= STARVE_DAMAGE_PER_S * dt
		elif food > 30.0 and water > 30.0:
			hp = minf(float(p.get("max_hp", Rules.PLAYER_MAX_HP)), hp + REGEN_PER_S * dt)
		if StatusEffectSystem.has(p, "regen"):
			hp = minf(float(p.get("max_hp", Rules.PLAYER_MAX_HP)), hp + Rules.REGEN_PER_S_EFFECT * dt)
		p["food"] = food
		p["water"] = water
		p["hp"] = hp
		if hp <= 0.0:
			_die(sim, p)
		elif announce:
			sim.emit_event({"type": Ids.EVT_VITALS, "player": pid, "hp": hp, "food": food, "water": water, "body_temp": body_temp, "wetness": wetness, "near_fire": near_fire, "stamina": float(p.get("stamina", 100.0)), "tired": bool(p.get("tired", false)), "to": pid})

func _die(sim: Simulation, p: Dictionary) -> void:
	var death: Dictionary = sim.data.get_def("progression", "death")
	var death_pos: Vector3 = p.get("pos", Vector3.ZERO)
	var death_map := int(p.get("map_id", 1))
	var coins := Currency.total(p["inv"])
	var lost := int(float(coins) * float(death.get("coin_loss_fraction", 0.1)))
	if lost > 0: Currency.pay(p["inv"], lost)
	var dropped := _take_death_inventory(sim, p["inv"], death)
	_drop_equipped_bow(sim, p, dropped)
	var bag_id := ""
	if not dropped.is_empty():
		bag_id = sim.world.new_id("bag")
		var bags: Dictionary = sim.world.flags.get(DEATH_BAGS_KEY, {})
		bags[bag_id] = {
			"id": bag_id, "owner": str(p.get("id", "")), "pos": death_pos,
			"map_id": death_map, "inv": dropped, "created_tick": sim.world.tick,
			"created_day": sim.world.day, "created_hour": sim.world.hour,
			"killer": _killer_of(sim, p)
		}
		sim.world.flags[DEATH_BAGS_KEY] = bags
		# Generic mirror_flags keeps the map marker synchronized and survives snapshots.
		sim.emit_event({"type": "world_state_changed", "mirror_flags": {DEATH_BAGS_KEY: bags.duplicate(true)}})
	p["last_death_tick"] = sim.world.tick               # AI players read this to notice they died (revenge, stats)
	p["hp"] = float(p.get("max_hp", Rules.PLAYER_MAX_HP)) * float(death.get("respawn_hp_fraction", 0.6))
	p["food"] = 50.0
	p["water"] = 50.0
	p["body_temp"] = 50.0
	p["wetness"] = 0.0
	p["pos"] = _respawn_point(sim, p)
	sim.emit_event({"type": Ids.EVT_PLAYER_DIED, "player": p["id"], "coins_lost": lost, "death_bag_id": bag_id, "death_pos": death_pos})
	sim.emit_event({"type": Ids.EVT_INVENTORY, "player": p["id"], "inv": p["inv"].duplicate(true), "hotbar": p.get("hotbar", []).duplicate(true), "to": p["id"]})
	sim.emit_event({"type": Ids.EVT_PLAYER_TELEPORT, "player": p["id"], "pos": p["pos"], "yaw": p["yaw"], "to": p["id"]})

## The player who landed the last blow within 10 s (PvP): he may open the bag at once.
func _killer_of(sim: Simulation, p: Dictionary) -> String:
	var k := str(p.get("last_attacker", ""))
	if k.is_empty() or not sim.world.players.has(k): return ""
	if sim.world.tick - int(p.get("last_attacked_tick", -999999)) > int(10.0 * Simulation.TICK_RATE): return ""
	return k

## A plain bow (`drops_on_death`) falls with its owner so anyone can take it from the bag; crossbows and guns stay equipped.
func _drop_equipped_bow(sim: Simulation, p: Dictionary, dropped: Dictionary) -> void:
	var equip: Dictionary = p.get("equip", {})
	var weapon_id := str(equip.get("weapon", ""))
	if weapon_id.is_empty() or not bool(sim.data.get_def("items", weapon_id).get("drops_on_death", false)): return
	equip.erase("weapon")
	p["equip"] = equip
	(p.get("dur", {}) as Dictionary).erase(weapon_id)
	dropped[weapon_id] = int(dropped.get(weapon_id, 0)) + 1
	ProgressionSystem.emit_equipment(sim, str(p.get("id", "")), p)

## Moves the configured fraction of each non-protected stack into the persistent world bag.
## Coins retain the existing separate coin-loss rule and are never also dropped.
func _take_death_inventory(sim: Simulation, inv: Dictionary, death: Dictionary) -> Dictionary:
	var fraction := clampf(float(death.get("drop_inventory_fraction", 1.0)), 0.0, 1.0)
	var protected: Array = death.get("protected_items", [])
	var categories: Array = death.get("protected_categories", [])
	var dropped: Dictionary = {}
	if fraction <= 0.0: return dropped
	for raw_id in inv.keys():
		var item_id := str(raw_id)
		if item_id == "coin" or item_id in protected: continue
		var idef := sim.data.get_def("items", item_id)
		if bool(idef.get("death_keep", false)) or str(idef.get("category", "")) in categories: continue   # crossbows, guns, vehicle kits, saddles...
		var count := int(inv.get(item_id, 0))
		var amount := mini(count, int(floor(float(count) * fraction)))
		if amount <= 0: continue
		dropped[item_id] = amount
		InventoryOps.remove(inv, item_id, amount)
	return dropped

func _cmd_recover_death_bag(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var bag_id := str(cmd.get("bag_id", ""))
	if bag_id.is_empty(): return Simulation.fail("missing_bag_id")
	var bags: Dictionary = sim.world.flags.get(DEATH_BAGS_KEY, {})
	if not bags.has(bag_id): return Simulation.fail("already_recovered")
	var bag: Dictionary = bags[bag_id]
	var open_to_all: bool = sim.world.tick >= int(bag.get("created_tick", 0)) + int(LootPileSystem.BAG_OPEN_S * Simulation.TICK_RATE)
	if str(bag.get("owner", "")) != pid and str(bag.get("killer", "")) != pid and not open_to_all: return Simulation.fail("not_owner")
	var player: Dictionary = sim.world.players[pid]
	if int(bag.get("map_id", 1)) != int(player.get("map_id", 1)): return Simulation.fail("wrong_map")
	var player_pos: Vector3 = player.get("pos", Vector3.ZERO)
	var bag_pos: Vector3 = bag.get("pos", Vector3.ZERO)
	if Vector2(player_pos.x - bag_pos.x, player_pos.z - bag_pos.z).length() > Rules.INTERACT_REACH + 1.0:
		return Simulation.fail("too_far")
	# Single simulation command: inventory transfer and marker deletion commit together.
	var contents: Dictionary = bag.get("inv", {}).duplicate(true)
	for item_id in contents: InventoryOps.add(player["inv"], str(item_id), int(contents[item_id]))
	bags.erase(bag_id)
	sim.world.flags[DEATH_BAGS_KEY] = bags
	sim.emit_event({"type": "world_state_changed", "mirror_flags": {DEATH_BAGS_KEY: bags.duplicate(true)}})
	sim.emit_event({"type": Ids.EVT_INVENTORY, "player": pid, "inv": player["inv"].duplicate(true), "hotbar": player.get("hotbar", []).duplicate(true), "to": pid})
	sim.emit_event({"type": "toast", "player": pid, "text": "toast.bag_recovered", "args": [], "to": pid})
	return Simulation.ok({"recovered": contents, "bag_id": bag_id})

## Respawn priority: bound sleeping bag/bed/sign → any owned respawn structure → world spawn.
func _respawn_point(sim: Simulation, p: Dictionary) -> Vector3:
	var bound := str(p.get("respawn_id", ""))
	if not bound.is_empty() and sim.world.structures.has(bound):
		var st0: Dictionary = sim.world.structures[bound]
		if str(st0.get("owner", "")) == str(p.get("id", "")):
			var pos0: Vector3 = st0.get("pos", Vector3.ZERO)
			return Vector3(pos0.x + 1.5, TerrainSampler.height_at(sim.world.world_seed, pos0.x + 1.5, pos0.z), pos0.z)
	# Prefer bed / sleeping_bag / home_sign over hearth
	var preferred := ["sleeping_bag", "bed", "home_sign", "hearth_cornerstone"]
	for prefer in preferred:
		for sid in sim.world.structures:
			var st: Dictionary = sim.world.structures[sid]
			if str(st.get("owner", "")) != str(p.get("id", "")): continue
			if str(st.get("building_id", "")) != prefer: continue
			if not bool(sim.data.get_def("buildings", prefer).get("respawn", false)): continue
			var pos: Vector3 = st.get("pos", Vector3.ZERO)
			return Vector3(pos.x + 1.5, TerrainSampler.height_at(sim.world.world_seed, pos.x + 1.5, pos.z), pos.z)
	for sid in sim.world.structures:
		var st2: Dictionary = sim.world.structures[sid]
		if str(st2.get("owner", "")) != str(p.get("id", "")): continue
		if bool(sim.data.get_def("buildings", str(st2.get("building_id", ""))).get("respawn", false)):
			var pos2: Vector3 = st2.get("pos", Vector3.ZERO)
			return Vector3(pos2.x + 1.5, TerrainSampler.height_at(sim.world.world_seed, pos2.x + 1.5, pos2.z), pos2.z)
	return sim.spawn_point()


static func spend_stamina(player: Dictionary, amount: float) -> bool:
	var s := float(player.get("stamina", Rules.STAMINA_MAX))
	if s < amount:
		return false
	player["stamina"] = maxf(0.0, s - amount)
	return true

static func regen_stamina(player: Dictionary, dt: float, tick: int = -1000) -> void:
	var s := float(player.get("stamina", Rules.STAMINA_MAX))
	if s >= Rules.STAMINA_MAX:
		player["tired"] = false
		return
	if tick - int(player.get("sprint_tick", -1000)) < 6:
		return          # still running: no recovery
	if bool(player.get("tired", false)) and s >= Rules.STAMINA_TIRED_RESUME:
		player["tired"] = false
	player["stamina"] = minf(Rules.STAMINA_MAX, s + Rules.STAMINA_REGEN_PER_S * dt)

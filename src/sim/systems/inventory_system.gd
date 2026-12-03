# STATUS: DONE
# PHASE: 1
# DEPENDS: sim/inventory_ops.gd, sim/simulation.gd, sim/terrain_sampler.gd
# SPEC: Authoritative item use, drop and hotbar assignment with private inventory updates.
# API: func setup(sim: Simulation) -> void
class_name InventorySystem
extends SimSystem

func setup(sim: Simulation) -> void:
	sim.register_command(Ids.CMD_USE_ITEM, _cmd_use_item)
	sim.register_command(Ids.CMD_DRINK_WATER, _cmd_drink_water)
	sim.register_command(Ids.CMD_DROP_ITEM, _cmd_drop_item)
	sim.register_command(Ids.CMD_MOVE_ITEM, _cmd_move_item)

const CANTEEN_SIP := 25.0

func _cmd_use_item(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var player: Dictionary = sim.world.players[pid]
	var item_id := str(cmd.get("item_id", ""))
	var def := sim.data.get_def("items", item_id)
	if def.is_empty(): return Simulation.fail("unknown_item")
	if InventoryOps.count(player["inv"], item_id) < 1: return Simulation.fail("missing_item")
	if not str(def.get("place_vessel", "")).is_empty(): return VesselSystem.deploy(sim, pid, item_id)
	if str(def.get("place_vehicle", "")) == "raft":
		InventoryOps.remove(player["inv"], item_id, 1)
		player["vehicle"] = "raft"
		_emit_inventory(sim, pid, player)
		sim.emit_event({"type": Ids.EVT_PLAYER_STATE, "player": pid, "fields": {"vehicle": "raft"}, "to": pid})
		sim.emit_event({"type": "toast", "player": pid, "text": "toast.raft", "args": [], "to": pid})
		return Simulation.ok()
	if not str(def.get("teaches", "")).is_empty():
		var building_id := str(def["teaches"])
		var known: Array = player.get("blueprints", [])
		if known.has(building_id): return Simulation.fail("already_known")
		InventoryOps.remove(player["inv"], item_id, 1)
		known.append(building_id)
		player["blueprints"] = known
		_emit_inventory(sim, pid, player)
		sim.emit_event({"type": Ids.EVT_PLAYER_STATE, "player": pid, "fields": {"blueprints": known.duplicate()}, "to": pid})
		sim.emit_event({"type": "toast", "player": pid, "text": "toast.design", "args": [], "to": pid})
		return Simulation.ok({"learned": building_id})
	if def.has("instrument"): return _play_instrument(sim, pid, player, item_id, def["instrument"])
	if str(def.get("use", "")) == "spyglass": return _use_spyglass(sim, pid, player)
	if str(def.get("use", "")) == "canteen": return _use_canteen(sim, pid, player, def)
	if str(def.get("use", "")) == "elixir":
		var stat := str(def.get("elixir_stat", ""))
		var cap := int(def.get("elixir_cap", 10))
		var absorbed: Dictionary = player.get("elixirs", {})
		if int(absorbed.get(stat, 0)) >= cap: return Simulation.fail("elixir_max")
		InventoryOps.remove(player["inv"], item_id, 1)
		absorbed[stat] = int(absorbed.get(stat, 0)) + 1
		player["elixirs"] = absorbed
		if stat == "vigor":
			player["max_hp"] = float(player.get("max_hp", Rules.PLAYER_MAX_HP)) + ProgressionSystem.ELIXIR_VIGOR_HP
			player["hp"] = float(player.get("hp", 1.0)) + ProgressionSystem.ELIXIR_VIGOR_HP
		_emit_inventory(sim, pid, player)
		sim.emit_event({"type": Ids.EVT_PLAYER_STATE, "player": pid, "fields": {"max_hp": player.get("max_hp", Rules.PLAYER_MAX_HP), "hp": player.get("hp", 1.0)}, "to": pid})
		sim.emit_event({"type": "toast", "player": pid, "text": "toast.elixir", "args": ["toast.stat_" + stat, int(absorbed[stat]), cap], "to": pid})
		return Simulation.ok({"stat": stat, "count": int(absorbed[stat])})
	if str(def.get("use", "")) == "dig_treasure":
		InventoryOps.remove(player["inv"], item_id, 1)
		var loot_roll := sim.rng.randf()
		var loot_id := "coin"
		var amt := 15
		if loot_roll > 0.85:
			loot_id = "crystal"; amt = 2
		elif loot_roll > 0.6:
			loot_id = "iron_ingot"; amt = 3
		elif loot_roll > 0.35:
			loot_id = "gold_ore"; amt = 4
		else:
			amt = 20 + int(sim.rng.randf() * 30)
		InventoryOps.add(player["inv"], loot_id, amt)
		_emit_inventory(sim, pid, player)
		sim.emit_event({"type": "toast", "player": pid, "text": "ui.treasure_found", "args": [], "to": pid})
		return Simulation.ok()
	if str(def.get("use", "")) == "recall_home": return _use_recall(sim, pid, player, item_id, def)
	var food := float(def.get("food", 0.0))
	var water := float(def.get("water", 0.0))
	var heal := float(def.get("heal", 0.0))
	if food <= 0.0 and water <= 0.0 and heal <= 0.0: return Simulation.fail("not_usable")
	InventoryOps.remove(player["inv"], item_id, 1)
	player["food"] = clampf(float(player.get("food", 0.0)) + food, 0.0, 100.0)
	player["water"] = clampf(float(player.get("water", 0.0)) + water, 0.0, 100.0)
	player["hp"] = clampf(float(player.get("hp", 0.0)) + heal, 0.0, float(player.get("max_hp", Rules.PLAYER_MAX_HP)))
	var effects: Dictionary = def.get("effects", {})
	for effect_id in effects: StatusEffectSystem.apply(sim, pid, str(effect_id), float(effects[effect_id]))
	_emit_inventory(sim, pid, player)
	sim.emit_event({"type": Ids.EVT_VITALS, "player": pid, "hp": player["hp"], "food": player["food"], "water": player["water"], "to": pid})
	return Simulation.ok()

func _cmd_drop_item(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var player: Dictionary = sim.world.players[pid]
	var item_id := str(cmd.get("item_id", ""))
	var amount := int(cmd.get("amount", 1))
	if not sim.data.has_def("items", item_id): return Simulation.fail("unknown_item")
	if amount < 1 or amount > 99: return Simulation.fail("bad_amount")
	if not InventoryOps.remove(player["inv"], item_id, amount): return Simulation.fail("missing_item")
	_emit_inventory(sim, pid, player)
	return Simulation.ok()

func _cmd_move_item(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var player: Dictionary = sim.world.players[pid]
	var item_id := str(cmd.get("item_id", ""))
	var raw_slot: Variant = cmd.get("slot", -1)
	if typeof(raw_slot) != TYPE_INT and typeof(raw_slot) != TYPE_FLOAT: return Simulation.fail("bad_slot")
	var slot := int(raw_slot)
	if not item_id.is_empty() and not sim.data.has_def("items", item_id): return Simulation.fail("unknown_item")
	if slot < 0 or slot >= 10: return Simulation.fail("bad_slot")
	if not item_id.is_empty() and InventoryOps.count(player["inv"], item_id) < 1: return Simulation.fail("missing_item")
	var hotbar: Array = player.get("hotbar", [])
	while hotbar.size() < 10: hotbar.append("")
	hotbar[slot] = item_id
	player["hotbar"] = hotbar
	_emit_inventory(sim, pid, player)
	return Simulation.ok()

func _emit_inventory(sim: Simulation, pid: String, player: Dictionary) -> void:
	sim.emit_event({"type": Ids.EVT_INVENTORY, "player": pid, "inv": player["inv"].duplicate(true), "hotbar": player.get("hotbar", []).duplicate(true), "to": pid})

## Biggest water-carrier (waterskin, flask ...) the player owns: its capacity in sips, 0 when none.
static func canteen_cap(sim: Simulation, player: Dictionary) -> int:
	var best := 0
	for item_id in player["inv"]:
		if int(player["inv"][item_id]) < 1: continue
		var d := sim.data.get_def("items", str(item_id))
		if str(d.get("use", "")) == "canteen": best = maxi(best, int(d.get("canteen_cap", 0)))
	return best

static func _facing_water(sim: Simulation, player: Dictionary) -> bool:
	var pos: Vector3 = player.get("pos", Vector3.ZERO)
	var forward := Basis(Vector3.UP, float(player.get("yaw", 0.0))) * Vector3(0.0, 0.0, -1.0)
	var probe := pos + forward * 1.5
	return TerrainSampler.is_water(sim.world.world_seed, probe.x, probe.z)

## Using the waterskin: at a lake / river / sea shore it is filled up, anywhere else it is drunk from (one sip).
func _use_canteen(sim: Simulation, pid: String, player: Dictionary, _def: Dictionary) -> Dictionary:
	var cap := canteen_cap(sim, player)
	var charges := clampi(int(player.get("canteen", 0)), 0, cap)
	if _facing_water(sim, player):
		if charges >= cap: return Simulation.fail("canteen_full")
		player["canteen"] = cap
		sim.emit_event({"type": Ids.EVT_PLAYER_STATE, "player": pid, "fields": {"canteen": cap, "canteen_cap": cap}, "to": pid})
		sim.emit_event({"type": "toast", "player": pid, "text": "toast.skin_filled", "args": [cap, cap], "to": pid})
		return Simulation.ok({"filled": cap})
	if charges <= 0: return Simulation.fail("canteen_empty")
	if float(player.get("water", 0.0)) >= 99.0: return Simulation.fail("not_thirsty")
	player["canteen"] = charges - 1
	player["water"] = clampf(float(player.get("water", 0.0)) + CANTEEN_SIP, 0.0, 100.0)
	sim.emit_event({"type": Ids.EVT_VITALS, "player": pid, "hp": player["hp"], "food": player["food"], "water": player["water"], "to": pid})
	sim.emit_event({"type": Ids.EVT_PLAYER_STATE, "player": pid, "fields": {"canteen": charges - 1, "canteen_cap": cap}, "to": pid})
	sim.emit_event({"type": "toast", "player": pid, "text": "toast.skin_drank", "args": [charges - 1, cap], "to": pid})
	return Simulation.ok({"left": charges - 1})

func _cmd_drink_water(sim: Simulation, pid: String, _cmd: Dictionary) -> Dictionary:
	var player: Dictionary = sim.world.players[pid]
	var pos: Vector3 = player.get("pos", Vector3.ZERO)
	var forward := Basis(Vector3.UP, float(player.get("yaw", 0.0))) * Vector3(0.0, 0.0, -1.0)
	var probe := pos + forward * 1.5
	if not TerrainSampler.is_water(sim.world.world_seed, probe.x, probe.z): return Simulation.fail("no_water")
	player["water"] = clampf(float(player.get("water", 0.0)) + 25.0, 0.0, 100.0)
	# Drinking at a shore also fills a flask: this is the only source of fresh_water (potion / stew / diving-potion ingredient).
	InventoryOps.add(player["inv"], "fresh_water", 1)
	# Every time you take water from a lake / river / sea the waterskin you carry is topped up too.
	var cap := canteen_cap(sim, player)
	if cap > 0 and int(player.get("canteen", 0)) < cap:
		player["canteen"] = cap
		sim.emit_event({"type": Ids.EVT_PLAYER_STATE, "player": pid, "fields": {"canteen": cap, "canteen_cap": cap}, "to": pid})
	_emit_inventory(sim, pid, player)
	sim.emit_event({"type": Ids.EVT_VITALS, "player": pid, "hp": player["hp"], "food": player["food"], "water": player["water"], "to": pid})
	return Simulation.ok()


## Why a recall may not start right now ("" = fine). War mode / arming / a fight in the last 15 s block it, so the
## stone is a convenience, not an escape button from PvP (that is what mounts are for).
static func recall_block(sim: Simulation, player: Dictionary) -> String:
	if bool(player.get("pvp", false)) or int(player.get("pvp_arm_tick", 0)) > 0: return "war_mode"
	if sim.world.tick - int(player.get("last_attacked_tick", -999999)) < int(15.0 * Simulation.TICK_RATE): return "in_combat"
	return ""

## Scroll: one use, instant. Home stone: reusable, a few seconds of channelling (cancelled by moving or being hurt) and a long cooldown.
func _use_recall(sim: Simulation, pid: String, player: Dictionary, item_id: String, def: Dictionary) -> Dictionary:
	var block := recall_block(sim, player)
	if not block.is_empty(): return Simulation.fail(block)
	if player.has("recall_cast"): return Simulation.fail("already_casting")
	var cool: Dictionary = player.get("recall_next_tick", {})
	if sim.world.tick < int(cool.get(item_id, 0)): return Simulation.fail("cooldown")
	var cast_s := float(def.get("cast_s", 0.0))
	if cast_s <= 0.0:
		InventoryOps.remove(player["inv"], item_id, 1)
		_finish_recall(sim, pid, player)
		return Simulation.ok()
	player["recall_cast"] = {"item": item_id, "until": sim.world.tick + int(cast_s * Simulation.TICK_RATE), "from": player.get("pos", Vector3.ZERO), "hp": float(player.get("hp", 0.0))}
	sim.emit_event({"type": "toast", "player": pid, "text": "toast.recall_started", "args": [int(cast_s)], "to": pid})
	return Simulation.ok({"casting": cast_s})

func _finish_recall(sim: Simulation, pid: String, player: Dictionary) -> void:
	var dest := _recall_point(sim, player)
	player["pos"] = dest
	player["last_move_tick"] = sim.world.tick
	_emit_inventory(sim, pid, player)
	sim.emit_event({"type": Ids.EVT_PLAYER_TELEPORT, "player": pid, "pos": dest, "yaw": player.get("yaw", 0.0), "to": pid})
	sim.emit_event({"type": "toast", "player": pid, "text": "toast.home", "args": [], "to": pid})

func tick(sim: Simulation, _dt: float) -> void:
	if sim.world.tick % 5 != 0: return
	for pid in sim.world.players:
		var player: Dictionary = sim.world.players[pid]
		if not player.has("recall_cast"): continue
		var cast: Dictionary = player["recall_cast"]
		var here: Vector3 = player.get("pos", Vector3.ZERO)
		var start: Vector3 = cast["from"]
		var hurt := float(player.get("hp", 0.0)) < float(cast["hp"]) - 0.01
		if Vector2(here.x - start.x, here.z - start.z).length() > 1.5 or hurt or not recall_block(sim, player).is_empty() or InventoryOps.count(player["inv"], str(cast["item"])) < 1:
			player.erase("recall_cast")
			sim.emit_event({"type": "toast", "player": str(pid), "text": "toast.recall_cancelled", "args": [], "to": str(pid)})
			continue
		if sim.world.tick < int(cast["until"]): continue
		player.erase("recall_cast")
		var item_id := str(cast["item"])
		var cool: Dictionary = player.get("recall_next_tick", {})
		cool[item_id] = sim.world.tick + int(float(sim.data.get_def("items", item_id).get("cooldown_s", 0.0)) * Simulation.TICK_RATE)
		player["recall_next_tick"] = cool
		_finish_recall(sim, str(pid), player)

func _recall_point(sim: Simulation, p: Dictionary) -> Vector3:
	var bound := str(p.get("respawn_id", ""))
	if not bound.is_empty() and sim.world.structures.has(bound):
		var st: Dictionary = sim.world.structures[bound]
		var pos: Vector3 = st.get("pos", Vector3.ZERO)
		return Vector3(pos.x + 1.5, TerrainSampler.height_at(sim.world.world_seed, pos.x + 1.5, pos.z), pos.z)
	for sid in sim.world.structures:
		var st2: Dictionary = sim.world.structures[sid]
		if str(st2.get("owner", "")) != str(p.get("id", "")): continue
		var bid := str(st2.get("building_id", ""))
		if bool(sim.data.get_def("buildings", bid).get("respawn", false)):
			var pos2: Vector3 = st2.get("pos", Vector3.ZERO)
			return Vector3(pos2.x + 1.5, TerrainSampler.height_at(sim.world.world_seed, pos2.x + 1.5, pos2.z), pos2.z)
	return sim.spawn_point()


## Play an instrument: everyone within `radius` (and the player) gets the buff, then a per-player cooldown applies.
func _play_instrument(sim: Simulation, pid: String, player: Dictionary, item_id: String, spec: Dictionary) -> Dictionary:
	var cool: Dictionary = player.get("instrument_next_tick", {})
	if sim.world.tick < int(cool.get(item_id, 0)): return Simulation.fail("cooling_down")
	cool[item_id] = sim.world.tick + int(float(spec.get("cooldown_s", 45.0)) * Simulation.TICK_RATE)
	player["instrument_next_tick"] = cool
	var here: Vector3 = player.get("pos", Vector3.ZERO)
	var radius := float(spec.get("radius", 25.0))
	var heard: Array = []
	for other in sim.world.players:
		var op: Dictionary = sim.world.players[other]
		var opos: Vector3 = op.get("pos", Vector3.ZERO)
		if str(other) != pid and Vector2(opos.x - here.x, opos.z - here.z).length() > radius: continue
		StatusEffectSystem.apply(sim, str(other), str(spec.get("effect", "regen")), float(spec.get("seconds", 30.0)))
		heard.append(str(other))
	sim.emit_event({"type": Ids.EVT_INSTRUMENT, "player": pid, "item": item_id, "sound": str(spec.get("sound", "flute")), "pos": here, "effect": str(spec.get("effect", "regen")), "heard": heard})
	return Simulation.ok({"heard": heard.size()})

const DIRS := ["n", "ne", "e", "se", "s", "sw", "w", "nw"]

## 8-way compass word for a world offset (north is -z).
static func compass_dir(dx: float, dz: float) -> String:
	var ang := fposmod(atan2(dx, -dz), TAU)           # 0 = north, clockwise
	return DIRS[int(roundf(ang / (TAU / 8.0))) % 8]

## Spyglass: reports the nearest landmark of the world and its bearing (private event).
func _use_spyglass(sim: Simulation, pid: String, player: Dictionary) -> Dictionary:
	var here: Vector3 = player.get("pos", Vector3.ZERO)
	var best := ""
	var best_d := INF
	var best_off := Vector2.ZERO
	for lm in WorldDef.shared().landmarks():
		var arr: Array = lm.get("pos", [])
		if arr.size() < 2: continue
		var off := Vector2(float(arr[0]) - here.x, float(arr[1]) - here.z)
		if off.length() < 12.0 or off.length() >= best_d: continue      # ignore the one you stand on
		best_d = off.length(); best = str(lm.get("id", "")); best_off = off
	if best.is_empty():
		sim.emit_event({"type": Ids.EVT_SPYGLASS, "player": pid, "landmark": "", "dist": 0, "dir": "", "to": pid})
		return Simulation.ok({"landmark": ""})
	var dir := compass_dir(best_off.x, best_off.y)
	sim.emit_event({"type": Ids.EVT_SPYGLASS, "player": pid, "landmark": best, "dist": int(best_d), "dir": dir, "to": pid})
	return Simulation.ok({"landmark": best, "dir": dir, "dist": int(best_d)})

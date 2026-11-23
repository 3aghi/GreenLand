# STATUS: DONE
# PHASE: 7
# DEPENDS: sim/systems/building_system.gd, data/crops.json, data/buildings.json ("crop_plots")
# SPEC: (1) Animal pens passively collect each species' product (wool/egg/milk/truffle/feather) from owned, tamed farm-role creatures nearby; mixed species give a harmony bonus.
#   (2) Crop fields: a "crop_field" structure has `crop_plots` plots. Interacting plants seeds from the
#   inventory into empty plots and harvests ripe ones (BuildingSystem._cmd_interact forwards here).
#   Growth uses crops.json grow_seconds, x1.5 faster in rain/storm. Plot state lives in structure["plots"]:
#   [{"seed": id, "planted": tick, "grow_ticks": int} or {}]. Clients get EVT_STRUCTURE_UPDATED.
# API: static func interact(sim, pid, structure) -> Dictionary ; static func stage_of(world_tick, plot) -> int (0 empty,1 sprout,2 growing,3 ripe)
class_name FarmingSystem
extends SimSystem

const FARM_INTERVAL_TICKS := 900  # ~15s at 60tps — clearer feedback
## What each farm animal yields into the owner's bag while it stays in its pen.
const HUNGRY_BELOW := 20.0
const PEN_PRODUCTS := {"woolpuff": "wool", "chicken": "egg", "cow": "milk", "pig": "truffle", "rabbit": "feather"}

func setup(sim: Simulation) -> void:
	sim.register_command(Ids.CMD_PLANT, _cmd_plant)

func tick(sim: Simulation, _dt: float) -> void:
	if sim.world.tick % Simulation.TICK_RATE != 0: return
	for sid in sim.world.structures:
		var pen: Dictionary = sim.world.structures[sid]
		if str(pen.get("building_id", "")) != "animal_pen": continue
		if sim.world.tick - int(pen.get("last_farm_tick", pen.get("born_tick", 0))) < FARM_INTERVAL_TICKS: continue
		var owner := str(pen.get("owner", ""))
		if not sim.world.players.has(owner): continue
		var center: Vector3 = pen.get("pos", Vector3.ZERO)
		var counts := {}   # product item -> number of producing animals inside the pen
		var species := {}  # distinct species in the pen (harmony)
		for cid in sim.world.creatures:
			var creature: Dictionary = sim.world.creatures[cid]
			if not bool(creature.get("alive", true)) or not bool(creature.get("tamed", false)): continue
			if str(creature.get("owner", "")) != owner or str(creature.get("role", "")) != "farm": continue
			if float(creature.get("pet_hunger", 100.0)) < HUNGRY_BELOW: continue   # hungry animals stop producing until fed
			var product := str(PEN_PRODUCTS.get(str(creature.get("type", "")), ""))
			if product.is_empty(): continue
			var pos: Vector3 = creature.get("pos", Vector3.ZERO)
			if Vector2(pos.x - center.x, pos.z - center.z).length() > 7.0: continue
			counts[product] = int(counts.get(product, 0)) + 1
			species[str(creature.get("type", ""))] = true
		if counts.is_empty(): continue
		# Harmony: every extra species in the same pen makes each animal 25% more productive (rounded up, max +100%).
		var harmony := 1.0 + minf(1.0, 0.25 * float(species.size() - 1))
		var player: Dictionary = sim.world.players[owner]
		var gained := {}
		for item_id in counts:
			var n := int(ceil(float(counts[item_id]) * harmony))
			InventoryOps.add(player["inv"], str(item_id), n)
			gained[str(item_id)] = n
		pen["last_farm_tick"] = sim.world.tick
		pen["harmony"] = species.size()
		sim.emit_event({"type": Ids.EVT_INVENTORY, "player": owner, "inv": player["inv"].duplicate(true), "hotbar": player.get("hotbar", []).duplicate(true), "gained": gained, "to": owner})
	# Growth is time based, but clients need to see stage changes: sync a "stage" field into plots.
	for sid in sim.world.structures:
		var field: Dictionary = sim.world.structures[sid]
		if str(field.get("building_id", "")) != "crop_field": continue
		var plots: Array = field.get("plots", [])
		var changed := false
		for i in plots.size():
			var plot: Dictionary = plots[i]
			if plot.is_empty(): continue
			var stage := stage_of(sim.world.tick, plot)
			if int(plot.get("stage", 0)) != stage:
				plot["stage"] = stage
				changed = true
		if changed: sim.emit_event({"type": Ids.EVT_STRUCTURE_UPDATED, "structure": field.duplicate(true)})

static func stage_of(world_tick: int, plot: Dictionary) -> int:
	if plot.is_empty(): return 0
	var grow := maxi(1, int(plot.get("grow_ticks", 1)))
	var done := world_tick - int(plot.get("planted", world_tick))
	if done >= grow: return 3
	if done * 2 >= grow: return 2
	return 1

static func _plots(sim: Simulation, structure: Dictionary) -> Array:
	var def := sim.data.get_def("buildings", str(structure.get("building_id", "")))
	var count := int(def.get("crop_plots", 0))
	var plots: Array = structure.get("plots", [])
	while plots.size() < count: plots.append({})
	structure["plots"] = plots
	return plots

const PUMP_RADIUS := 14.0
const PUMP_SPEEDUP := 1.4

## True when a water pump stands within PUMP_RADIUS of the field (irrigation speeds crops up).
static func irrigated(sim: Simulation, structure: Dictionary) -> bool:
	var spos: Vector3 = structure.get("pos", Vector3.ZERO)
	for sid in sim.world.structures:
		var other: Dictionary = sim.world.structures[sid]
		if str(other.get("building_id", "")) != "water_pump": continue
		if (other.get("pos", Vector3.ZERO) as Vector3).distance_to(spos) <= PUMP_RADIUS: return true
	return false

static func _grow_ticks(sim: Simulation, seed_def: Dictionary, structure: Dictionary = {}) -> int:
	var seconds := float(seed_def.get("grow_seconds", 90.0))
	var weather := str(sim.world.flags.get("weather", "clear"))
	if weather == "rain" or weather == "storm": seconds /= 1.5
	if not structure.is_empty() and irrigated(sim, structure): seconds /= PUMP_SPEEDUP
	return maxi(1, int(seconds * Simulation.TICK_RATE))

## Plant into empty plots (preferred_seed first) and harvest ripe plots. Returns ok if anything happened.
static func interact(sim: Simulation, pid: String, structure: Dictionary, preferred_seed: String = "") -> Dictionary:
	var player: Dictionary = sim.world.players[pid]
	var plots := _plots(sim, structure)
	var harvested := 0
	var planted := 0
	var gained: Dictionary = {}
	for i in plots.size():
		var plot: Dictionary = plots[i]
		if stage_of(sim.world.tick, plot) != 3: continue
		var seed_id := str(plot.get("seed", ""))
		var cdef := sim.data.get_def("crops", seed_id)
		var skill := int(player.get("skills", {}).get("gathering", 1))
		var amount := sim.rng.randi_range(int(cdef.get("yield_min", 1)), int(cdef.get("yield_max", 2))) + (1 if skill >= 5 else 0)
		var crop_id := str(cdef.get("crop", ""))
		InventoryOps.add(player["inv"], crop_id, amount)
		gained[crop_id] = int(gained.get(crop_id, 0)) + amount
		var seeds_back := sim.rng.randi_range(int(cdef.get("seed_min", 1)), int(cdef.get("seed_max", 2)))
		InventoryOps.add(player["inv"], seed_id, seeds_back)
		gained[seed_id] = int(gained.get(seed_id, 0)) + seeds_back
		var harvested_map: Dictionary = player.get("harvested", {})
		harvested_map[crop_id] = int(harvested_map.get(crop_id, 0)) + amount
		player["harvested"] = harvested_map
		var xp := int(cdef.get("xp", 5))
		player["xp"] = int(player.get("xp", 0)) + xp
		SkillSystem.add_xp(player, "gathering", xp)
		plots[i] = {}
		harvested += 1
	for i in plots.size():
		if not (plots[i] as Dictionary).is_empty(): continue
		var seed_id := preferred_seed
		if seed_id.is_empty() or InventoryOps.count(player["inv"], seed_id) < 1 or not sim.data.has_def("crops", seed_id):
			seed_id = ""
			for candidate in sim.data.table("crops"):
				if InventoryOps.count(player["inv"], str(candidate)) >= 1:
					seed_id = str(candidate)
					break
		if seed_id.is_empty(): break
		InventoryOps.remove(player["inv"], seed_id, 1)
		plots[i] = {"seed": seed_id, "stage": 1, "planted": sim.world.tick, "grow_ticks": _grow_ticks(sim, sim.data.get_def("crops", seed_id), structure)}
		planted += 1
	if harvested == 0 and planted == 0: return Simulation.fail("nothing_to_do")
	structure["plots"] = plots
	sim.emit_event({"type": Ids.EVT_STRUCTURE_UPDATED, "structure": structure.duplicate(true)})
	sim.emit_event({"type": Ids.EVT_INVENTORY, "player": pid, "inv": player["inv"].duplicate(true), "hotbar": player.get("hotbar", []).duplicate(true), "gained": gained, "to": pid})
	return Simulation.ok()

func _cmd_plant(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var sid := str(cmd.get("structure_id", ""))
	if not sim.world.structures.has(sid): return Simulation.fail("no_such_structure")
	var structure: Dictionary = sim.world.structures[sid]
	var def := sim.data.get_def("buildings", str(structure.get("building_id", "")))
	if int(def.get("crop_plots", 0)) <= 0: return Simulation.fail("not_a_field")
	var player: Dictionary = sim.world.players[pid]
	var ppos: Vector3 = player.get("pos", Vector3.ZERO)
	var spos: Vector3 = structure.get("pos", Vector3.ZERO)
	if Vector2(ppos.x - spos.x, ppos.z - spos.z).length() > Rules.INTERACT_REACH + 1.0: return Simulation.fail("too_far")
	return interact(sim, pid, structure, str(cmd.get("seed_id", "")))

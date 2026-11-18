# STATUS: DONE
# PHASE: 3
# DEPENDS: sim/seabed.gd, sim/systems/movement_system.gd, sim/systems/survival_system.gd
# SPEC: Swimming and diving. Command `dive {on}`: a player standing within ENTRY_REACH of water starts diving (p.diving = true); from then
#   MovementSystem lets him move through water in 3D between the seabed and the surface (SWIM_SPEED, no ground mount / boat). Stepping onto
#   land (or dying) ends the dive. Breath: while SUBMERGED (feet below SUBMERGE_Y) oxygen drains (slower with the "breath" status effect
#   of the air_bubble_potion); at the surface it refills fast; at 0 the diver drowns (hp drains; SurvivalSystem handles death/respawn).
#   Private EVT_OXYGEN {oxygen, submerged} + player_fields {oxygen}; public EVT_PLAYER_STATE {diving} so everybody draws a swimmer.
class_name DiveSystem
extends SimSystem

const ENTRY_REACH := 3.5
const SWIM_SPEED := 2.6                 # host limit; the client swims at CLIENT_SPEED
const CLIENT_SPEED := 2.0
const VERTICAL_SPEED := 1.8             # client ascent / descent
const SURFACE_Y := -1.0                 # feet height while floating on the surface (the swim pose needs >= 0.9 m of water)
const SUBMERGE_Y := -1.6                # feet below this = head under water
const FLOOR_CLEARANCE := 0.25
const OXY_MAX := 100.0
const OXY_DRAIN_PER_S := 2.2            # ~45 s of breath
const OXY_REFILL_PER_S := 35.0
const BREATH_DRAIN_MULT := 0.2          # "breath" effect (air_bubble_potion)
const DROWN_DPS := 6.0
const THINK_TICKS := 4

func setup(sim: Simulation) -> void:
	sim.register_command(Ids.CMD_DIVE, _cmd_dive)

static func is_diving(p: Dictionary) -> bool:
	return bool(p.get("diving", false))

static func submerged(p: Dictionary) -> bool:
	return is_diving(p) and (p.get("pos", Vector3.ZERO) as Vector3).y < SUBMERGE_Y

## Is there water at, or within ENTRY_REACH of, (x, z)?
static func water_nearby(world_seed: int, x: float, z: float) -> bool:
	if TerrainSampler.is_water(world_seed, x, z): return true
	for r in [1.5, ENTRY_REACH]:
		for k in 8:
			var a := TAU * float(k) / 8.0
			if TerrainSampler.is_water(world_seed, x + cos(a) * r, z + sin(a) * r): return true
	return false

## Where a diver ends up for a requested position: in water the height is held between the seabed and the surface;
## on land it is the terrain height (the caller then ends the dive).
static func clamp_target(world_seed: int, target: Vector3) -> Vector3:
	if not TerrainSampler.is_water(world_seed, target.x, target.z):
		return Vector3(target.x, TerrainSampler.height_at(world_seed, target.x, target.z), target.z)
	var floor_y := Seabed.height_at(world_seed, target.x, target.z) + FLOOR_CLEARANCE
	return Vector3(target.x, clampf(target.y, minf(floor_y, SURFACE_Y), SURFACE_Y), target.z)

func _cmd_dive(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var p: Dictionary = sim.world.players[pid]
	var on := bool(cmd.get("on", true))
	var pos: Vector3 = p["pos"]
	var seed := sim.world.world_seed
	if on:
		if is_diving(p): return Simulation.ok()
		if not str(p.get("mount_id", "")).is_empty(): return Simulation.fail("mounted")
		if not str(p.get("vehicle", "")).is_empty(): return Simulation.fail("on_vehicle")
		if not water_nearby(seed, pos.x, pos.z): return Simulation.fail("no_water")
		_set_diving(sim, pid, p, true)
		return Simulation.ok()
	if not is_diving(p): return Simulation.fail("not_diving")
	if TerrainSampler.is_water(seed, pos.x, pos.z): return Simulation.fail("in_water")     # swim to the shore first
	_set_diving(sim, pid, p, false)
	return Simulation.ok()

func _set_diving(sim: Simulation, pid: String, p: Dictionary, value: bool) -> void:
	p["diving"] = value
	if value:
		p["oxygen"] = float(p.get("oxygen", OXY_MAX))
	else:
		p["oxygen"] = OXY_MAX
	sim.emit_event({"type": Ids.EVT_PLAYER_STATE, "player": pid, "fields": {"diving": value}})
	sim.emit_event({"type": Ids.EVT_OXYGEN, "player": pid, "oxygen": float(p["oxygen"]), "submerged": false, "player_fields": {"oxygen": float(p["oxygen"]), "diving": value}, "to": pid})

## A rider on a water-going mount (dolphin, turtle, otter, serpent) enters the water with it.
static func start_dive(sim: Simulation, pid: String, p: Dictionary) -> void:
	p["diving"] = true
	p["oxygen"] = float(p.get("oxygen", OXY_MAX))
	sim.emit_event({"type": Ids.EVT_PLAYER_STATE, "player": pid, "fields": {"diving": true}})
	sim.emit_event({"type": Ids.EVT_OXYGEN, "player": pid, "oxygen": float(p["oxygen"]), "submerged": false, "player_fields": {"oxygen": float(p["oxygen"]), "diving": true}, "to": pid})

## Does the rider's mount give him air? (Any water-going mount carries its rider's breath.)
static func mount_gives_air(sim: Simulation, p: Dictionary) -> bool:
	var mid := str(p.get("mount_id", ""))
	if mid.is_empty() or not sim.world.creatures.has(mid): return false
	var def := sim.data.get_def("creatures", str((sim.world.creatures[mid] as Dictionary).get("type", "")))
	return CreatureMedium.swims(CreatureMedium.medium_of(def))

## Called by MovementSystem after an accepted move: reaching land ends the dive.
static func after_move(sim: Simulation, pid: String, p: Dictionary) -> void:
	if not is_diving(p): return
	var pos: Vector3 = p["pos"]
	if not TerrainSampler.is_water(sim.world.world_seed, pos.x, pos.z): _end_dive_static(sim, pid, p)

static func _end_dive_static(sim: Simulation, pid: String, p: Dictionary) -> void:
	p["diving"] = false
	p["oxygen"] = OXY_MAX
	sim.emit_event({"type": Ids.EVT_PLAYER_STATE, "player": pid, "fields": {"diving": false}})
	sim.emit_event({"type": Ids.EVT_OXYGEN, "player": pid, "oxygen": OXY_MAX, "submerged": false, "player_fields": {"oxygen": OXY_MAX, "diving": false}, "to": pid})

func tick(sim: Simulation, _dt: float) -> void:
	if sim.world.tick % THINK_TICKS != 0: return
	var dt := float(THINK_TICKS) * Simulation.TICK_DT
	for pid in sim.world.players:
		var p: Dictionary = sim.world.players[pid]
		if not is_diving(p):
			continue
		var pos: Vector3 = p["pos"]
		if not TerrainSampler.is_water(sim.world.world_seed, pos.x, pos.z):      # respawned / teleported out of the water
			_end_dive_static(sim, str(pid), p)
			continue
		var was_sub := bool(p.get("submerged", false))
		var sub := submerged(p)
		var oxy := float(p.get("oxygen", OXY_MAX))
		var before := oxy
		if sub and mount_gives_air(sim, p): sub = false
		if sub:
			var drain := OXY_DRAIN_PER_S * (BREATH_DRAIN_MULT if StatusEffectSystem.has(p, "breath") else 1.0)
			oxy = maxf(0.0, oxy - drain * dt)
		else:
			oxy = minf(OXY_MAX, oxy + OXY_REFILL_PER_S * dt)
		p["oxygen"] = oxy
		p["submerged"] = sub
		if oxy <= 0.0 and sub:
			p["hp"] = maxf(0.0, float(p.get("hp", 0.0)) - DROWN_DPS * dt)
			sim.emit_event({"type": Ids.EVT_VITALS, "player": str(pid), "hp": p["hp"], "food": p.get("food", 100.0), "water": p.get("water", 100.0), "to": str(pid)})
		if sub != was_sub or int(oxy / 2.5) != int(before / 2.5) or oxy <= 0.0:
			sim.emit_event({"type": Ids.EVT_OXYGEN, "player": str(pid), "oxygen": oxy, "submerged": sub, "player_fields": {"oxygen": oxy}, "to": str(pid)})

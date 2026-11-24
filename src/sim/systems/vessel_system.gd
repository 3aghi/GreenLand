# STATUS: DONE
# PHASE: 9
# DEPENDS: sim/vessel_deck.gd, sim/systems/building_system.gd, sim/systems/storage_system.gd, sim/terrain_sampler.gd
# SPEC: Boats, ships, the steam car and the airship (Utopia-style vehicles).
#   * Crafted "kit_*" items are set down with command vessel_deploy {item}; the vessel is a structure
#     (building "vessel_<kind>") with storage (`inv`, slots from the building def), a fuel tank and a deck.
#   * Interacting boards (driver) / leaves. While driving, MovementSystem calls validate_move / after_move:
#     ships stay on water, the car stays on land, the airship flies (cmd.fly_y). Fuel vessels burn a
#     fuel_canister taken from the vessel's own storage.
#   * Anything built or standing on the deck (house pieces, beds, chests, players) is attached and moves with it.
class_name VesselSystem
extends SimSystem

const DECK_PIECES_PER_SLOT := 6
const AIR_MIN := 3.0
const AIR_MAX := 40.0

func setup(sim: Simulation) -> void:
	sim.register_command(Ids.CMD_VESSEL_DEPLOY, _cmd_deploy)
	sim.register_command(Ids.CMD_VESSEL_PICKUP, _cmd_pickup)
	sim.register_command(Ids.CMD_VESSEL_FIRE, _cmd_fire)
	sim.register_command(Ids.CMD_VESSEL_REPAIR, _cmd_repair)

# ---------------------------------------------------------------- deploy / pickup
func _cmd_deploy(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	return deploy(sim, pid, str(cmd.get("item", "")))

## Also called by "use item" on a kit in the inventory.
static func deploy(sim: Simulation, pid: String, item_id: String) -> Dictionary:
	var item := sim.data.get_def("items", item_id)
	var building_id := str(item.get("place_vessel", ""))
	if building_id.is_empty(): return Simulation.fail("not_a_kit")
	var def := sim.data.get_def("buildings", building_id)
	var vd: Dictionary = def.get("vessel", {})
	var player: Dictionary = sim.world.players[pid]
	if InventoryOps.count(player["inv"], item_id) < 1: return Simulation.fail("missing_item")
	if not str(player.get("vessel_id", "")).is_empty(): return Simulation.fail("already_aboard")
	var ppos: Vector3 = player.get("pos", Vector3.ZERO)
	var yaw := float(player.get("yaw", 0.0))
	var radius := float(vd.get("radius", 2.0))
	var forward := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var pos := ppos + forward * (radius + 2.5)
	var seed_value: int = sim.world.world_seed
	var medium := str(vd.get("medium", "sea"))
	if medium == "sea":
		for off in [Vector3.ZERO, Vector3(radius, 0, 0), Vector3(-radius, 0, 0), Vector3(0, 0, radius), Vector3(0, 0, -radius)]:
			if not TerrainSampler.is_water(seed_value, pos.x + off.x, pos.z + off.z): return Simulation.fail("needs_water")
		pos.y = Rules.BOAT_WATER_Y
	else:
		if TerrainSampler.is_water(seed_value, pos.x, pos.z): return Simulation.fail("needs_land")
		if TerrainSampler.slope_at(seed_value, pos.x, pos.z) > 0.6: return Simulation.fail("slope")
		pos.y = TerrainSampler.height_at(seed_value, pos.x, pos.z)
	for sid in sim.world.structures:
		var other: Dictionary = sim.world.structures[sid]
		if not str(other.get("vessel", "")).is_empty(): continue
		var odef := sim.data.get_def("buildings", str(other.get("building_id", "")))
		var od: Dictionary = odef.get("vessel", {})
		var rr := radius + (float(od.get("radius", 0.0)) if not od.is_empty() else maxf(0.8, float(odef.get("size", 1.0)) * 0.5))
		if Vector2(pos.x - (other["pos"] as Vector3).x, pos.z - (other["pos"] as Vector3).z).length() < rr:
			return Simulation.fail("blocked")
	InventoryOps.remove(player["inv"], item_id, 1)
	var id := sim.world.new_id("s")
	var structure := {"id": id, "building_id": building_id, "type": building_id, "owner": pid, "pos": pos, "yaw": yaw, "hp": int(vd.get("hp", 200)),
		"born_tick": sim.world.tick, "last_produce_tick": sim.world.tick, "harvest": 0, "map_id": int(player.get("map_id", 1)),
		"inv": {}, "fuel": 0.0, "driver": ""}
	sim.world.structures[id] = structure
	sim.emit_event({"type": Ids.EVT_STRUCTURE_PLACED, "structure": structure.duplicate(true)})
	emit_inventory(sim, pid, player)
	return Simulation.ok({"structure_id": id})

func _cmd_pickup(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var sid := str(cmd.get("structure_id", ""))
	if not sim.world.structures.has(sid): return Simulation.fail("no_such_structure")
	var st: Dictionary = sim.world.structures[sid]
	if not VesselDeck.is_vessel(sim.data, st): return Simulation.fail("not_a_vessel")
	if str(st.get("owner", "")) != pid: return Simulation.fail("not_owner")
	var player: Dictionary = sim.world.players[pid]
	if _flat(player["pos"], st["pos"]) > Rules.INTERACT_REACH + float(VesselDeck.def_of(sim.data, st).get("radius", 2.0)): return Simulation.fail("too_far")
	if not str(st.get("driver", "")).is_empty(): return Simulation.fail("in_use")
	if not (st.get("inv", {}) as Dictionary).is_empty(): return Simulation.fail("not_empty")
	if not attached(sim, sid).is_empty(): return Simulation.fail("deck_not_empty")
	for other in sim.world.players:
		if str(sim.world.players[other].get("on_vessel", "")) == sid: return Simulation.fail("in_use")
	InventoryOps.add(player["inv"], str(VesselDeck.def_of(sim.data, st).get("kit", "")), 1)
	sim.world.structures.erase(sid)
	sim.emit_event({"type": Ids.EVT_STRUCTURE_REMOVED, "structure": sid, "pos": st["pos"]})
	emit_inventory(sim, pid, player)
	return Simulation.ok()

# ---------------------------------------------------------------- boarding
## Interact with a vessel: leave it when driving it, otherwise take the helm.
static func interact(sim: Simulation, pid: String, structure: Dictionary) -> Dictionary:
	var player: Dictionary = sim.world.players[pid]
	var sid := str(structure.get("id", ""))
	if str(player.get("vessel_id", "")) == sid: return leave(sim, pid)
	if not str(player.get("vessel_id", "")).is_empty(): return Simulation.fail("already_aboard")
	if str(player.get("on_vessel", "")) == sid and str(player.get("vehicle", "")) == "passenger": return leave_passenger(sim, pid, structure)
	if not str(player.get("mount_id", "")).is_empty(): return Simulation.fail("already_mounted")
	var vd := VesselDeck.def_of(sim.data, structure)
	if _flat(player["pos"], structure["pos"]) > Rules.INTERACT_REACH + float(vd.get("radius", 2.0)): return Simulation.fail("too_far")
	if not str(structure.get("driver", "")).is_empty():
		return board_passenger(sim, pid, structure, vd)
	var owner := str(structure.get("owner", ""))
	if not owner.is_empty() and owner != pid: return Simulation.fail("not_owner")
	structure["driver"] = pid
	player["vessel_id"] = sid
	player["on_vessel"] = sid
	player["vehicle"] = "vessel"
	var p: Vector3 = structure["pos"]
	player["pos"] = Vector3(p.x, VesselDeck.deck_y(structure), p.z)
	player["vessel_local"] = Vector3.ZERO
	sim.emit_event({"type": Ids.EVT_PLAYER_TELEPORT, "player": pid, "pos": player["pos"], "yaw": player["yaw"], "to": pid})
	sim.emit_event({"type": Ids.EVT_PLAYER_STATE, "player": pid, "fields": {"vehicle": "vessel", "vessel_id": sid}, "to": pid})
	return Simulation.ok({"boarded": sid})

const MAX_PASSENGERS := 3
const CANNON_RANGE := 45.0
const CANNON_COOLDOWN_TICKS := 60
const CANNON_DAMAGE := 38.0
const CANNON_SPLASH := 4.0
const CANNON_AMMO := "stone"

## The helmsman fires every deck cannon at the nearest hostile creature in a 120-degree arc ahead.
## Costs one CANNON_AMMO per cannon from the pilot's bag; hits the target and splashes neighbours.
func _cmd_fire(sim: Simulation, pid: String, _cmd: Dictionary) -> Dictionary:
	var player: Dictionary = sim.world.players[pid]
	var v := driven(sim, player)
	if v.is_empty(): return Simulation.fail("not_aboard")
	var cannons := int(VesselDeck.def_of(sim.data, v).get("cannons", 0))
	if cannons <= 0: return Simulation.fail("no_cannons")
	if sim.world.tick < int(v.get("cannon_next_tick", 0)): return Simulation.fail("cooldown")
	var vp: Vector3 = v["pos"]
	var fwd := Vector2(sin(float(v.get("yaw", 0.0))), cos(float(v.get("yaw", 0.0))))
	var map_id := int(player.get("map_id", 1))
	var best := ""
	var best_d := CANNON_RANGE
	for cid in sim.world.creatures:
		var c: Dictionary = sim.world.creatures[cid]
		if not bool(c.get("alive", true)) or bool(c.get("tamed", false)): continue
		if int(c.get("map_id", 1)) != map_id and int(c.get("map_id", 1)) != 0: continue
		var cp: Vector3 = c.get("pos", Vector3.ZERO)
		var off := Vector2(cp.x - vp.x, cp.z - vp.z)
		var d := off.length()
		if d > best_d or d < 0.5: continue
		if fwd.dot(off / d) < 0.5: continue
		best = str(cid)
		best_d = d
	if best.is_empty(): return Simulation.fail("no_target")
	var fired := mini(cannons, InventoryOps.count(player["inv"], CANNON_AMMO))
	if fired <= 0: return Simulation.fail("no_ammo")
	InventoryOps.remove(player["inv"], CANNON_AMMO, fired)
	v["cannon_next_tick"] = sim.world.tick + CANNON_COOLDOWN_TICKS
	var dmg := roundf(CANNON_DAMAGE * float(fired))
	CombatSystem.deal_damage(sim, pid, best, dmg, false, true)
	CombatSystem._splash(sim, pid, best, (sim.world.creatures[best] as Dictionary).get("pos", vp), CANNON_SPLASH, dmg * CombatSystem.SPLASH_SHARE)
	var hit_pos: Vector3 = (sim.world.creatures[best] as Dictionary).get("pos", vp)
	sim.emit_event({"type": Ids.EVT_CANNON_FIRED, "player": pid, "from": vp + Vector3(fwd.x * 2.0, 1.5, fwd.y * 2.0), "to": hit_pos, "fired": fired})
	return Simulation.ok({"fired": fired, "target": best})

## Patch the hull of the vessel the player is aboard: costs planks + rope, restores REPAIR_FRAC of max hull.
const REPAIR_FRAC := 0.3
static func repair_cost(max_hp: int) -> Dictionary:
	return {"plank": maxi(2, int(ceil(float(max_hp) / 110.0))), "rope": 1}

func _cmd_repair(sim: Simulation, pid: String, _cmd: Dictionary) -> Dictionary:
	var player: Dictionary = sim.world.players[pid]
	var sid := str(player.get("vessel_id", player.get("on_vessel", "")))
	if sid.is_empty() or not sim.world.structures.has(sid): return Simulation.fail("not_aboard")
	var st: Dictionary = sim.world.structures[sid]
	var max_hp := int(VesselDeck.def_of(sim.data, st).get("hp", 200))
	if int(st.get("hp", max_hp)) >= max_hp: return Simulation.fail("hull_intact")
	var cost := repair_cost(max_hp)
	for item in cost:
		if InventoryOps.count(player["inv"], str(item)) < int(cost[item]): return Simulation.fail("missing_item")
	for item in cost: InventoryOps.remove(player["inv"], str(item), int(cost[item]))
	st["hp"] = mini(max_hp, int(st.get("hp", max_hp)) + int(ceil(max_hp * REPAIR_FRAC)))
	sim.emit_event({"type": Ids.EVT_STRUCTURE_UPDATED, "structure": st.duplicate(true)})
	sim.emit_event({"type": Ids.EVT_VESSEL_HULL, "structure": sid, "hp": int(st["hp"]), "max_hp": max_hp, "cause": "repair"})
	emit_inventory(sim, pid, player)
	return Simulation.ok()

## Enemy fire on a hull. Emits the new hull state; at 0 hp the vessel sinks: crew is thrown clear,
## the owner salvages planks and rope (and half the time the kit itself).
static func damage_hull(sim: Simulation, sid: String, dmg: float, cause: String = "") -> void:
	if not sim.world.structures.has(sid): return
	var st: Dictionary = sim.world.structures[sid]
	var vd := VesselDeck.def_of(sim.data, st)
	var max_hp := int(vd.get("hp", 200))
	st["hp"] = maxi(0, int(st.get("hp", max_hp)) - int(roundf(dmg)))
	st["hull_hit_tick"] = sim.world.tick
	sim.emit_event({"type": Ids.EVT_STRUCTURE_UPDATED, "structure": st.duplicate(true)})
	sim.emit_event({"type": Ids.EVT_VESSEL_HULL, "structure": sid, "hp": int(st["hp"]), "max_hp": max_hp, "cause": cause})
	if int(st["hp"]) > 0: return
	for pid in sim.world.players:
		var pl: Dictionary = sim.world.players[pid]
		if str(pl.get("vessel_id", "")) == sid: leave(sim, str(pid))
		elif str(pl.get("on_vessel", "")) == sid and str(pl.get("vehicle", "")) == "passenger": leave_passenger(sim, str(pid), st)
	var owner := str(st.get("owner", ""))
	if sim.world.players.has(owner):
		var op: Dictionary = sim.world.players[owner]
		InventoryOps.add(op["inv"], "plank", maxi(2, int(max_hp / 80)))
		InventoryOps.add(op["inv"], "rope", maxi(1, int(max_hp / 160)))
		if sim.rng.randf() < 0.5: InventoryOps.add(op["inv"], str(vd.get("kit", "")), 1)
		emit_inventory(sim, owner, op)
	sim.world.structures.erase(sid)
	sim.emit_event({"type": Ids.EVT_STRUCTURE_REMOVED, "structure": sid, "pos": st["pos"]})

## Hulls knit back together slowly while no raider is near (called once a second by SeaRaidSystem).
static func mend_hulls(sim: Simulation, raiders_near: Dictionary) -> void:
	for sid in sim.world.structures:
		var st: Dictionary = sim.world.structures[sid]
		if not VesselDeck.is_vessel(sim.data, st): continue
		var vd := VesselDeck.def_of(sim.data, st)
		var max_hp := int(vd.get("hp", 200))
		if int(st.get("hp", max_hp)) >= max_hp or raiders_near.has(str(sid)): continue
		if sim.world.tick - int(st.get("hull_hit_tick", -100000)) < 15 * Simulation.TICK_RATE: continue
		st["hp"] = mini(max_hp, int(st.get("hp", max_hp)) + maxi(1, int(max_hp / 100)))

## Join a moving vessel's driver as a passenger (carried by after_move like deck crew).
static func board_passenger(sim: Simulation, pid: String, structure: Dictionary, vd: Dictionary) -> Dictionary:
	if not owner_allows_passengers(structure, pid, sim): return Simulation.fail("in_use")
	var sid := str(structure["id"])
	var seated := 0
	for other in sim.world.players:
		if str(sim.world.players[other].get("on_vessel", "")) == sid and str(sim.world.players[other].get("vehicle", "")) == "passenger": seated += 1
	if seated >= MAX_PASSENGERS: return Simulation.fail("vessel_full")
	var player: Dictionary = sim.world.players[pid]
	var r := float(vd.get("radius", 2.0)) * 0.4
	var local := Vector3(-r, 0.0, (float(seated) - 1.0) * r * 0.8)
	player["on_vessel"] = sid
	player["vehicle"] = "passenger"
	player["vessel_local"] = local
	var wp := VesselDeck.to_world(structure, local)
	wp.y = VesselDeck.deck_y(structure)
	player["pos"] = wp
	sim.emit_event({"type": Ids.EVT_PLAYER_TELEPORT, "player": pid, "pos": wp, "yaw": player["yaw"], "to": pid})
	sim.emit_event({"type": Ids.EVT_PLAYER_STATE, "player": pid, "fields": {"vehicle": "passenger", "on_vessel": sid}, "to": pid})
	return Simulation.ok({"passenger": sid})

static func owner_allows_passengers(_structure: Dictionary, _pid: String, _sim: Simulation) -> bool:
	return true

static func leave_passenger(sim: Simulation, pid: String, structure: Dictionary) -> Dictionary:
	var player: Dictionary = sim.world.players[pid]
	var vd := VesselDeck.def_of(sim.data, structure)
	var local := Vector3(-float(vd.get("radius", 2.0)) * 0.9, 0.0, 0.0)
	var wp := VesselDeck.to_world(structure, local)
	if str(vd.get("medium", "")) == "land":
		wp = Vector3(wp.x, TerrainSampler.height_at(sim.world.world_seed, wp.x, wp.z), wp.z)
		player["on_vessel"] = ""
	else:
		wp.y = VesselDeck.deck_y(structure)
		player["vessel_local"] = local
	player["vehicle"] = ""
	player["pos"] = wp
	sim.emit_event({"type": Ids.EVT_PLAYER_TELEPORT, "player": pid, "pos": wp, "yaw": player["yaw"], "to": pid})
	sim.emit_event({"type": Ids.EVT_PLAYER_STATE, "player": pid, "fields": {"vehicle": "", "on_vessel": str(player.get("on_vessel", ""))}, "to": pid})
	return Simulation.ok()

static func leave(sim: Simulation, pid: String) -> Dictionary:
	var player: Dictionary = sim.world.players[pid]
	var sid := str(player.get("vessel_id", ""))
	if sid.is_empty(): return Simulation.fail("not_aboard")
	if sim.world.structures.has(sid):
		var st: Dictionary = sim.world.structures[sid]
		st["driver"] = ""
		var vd := VesselDeck.def_of(sim.data, st)
		if str(vd.get("medium", "")) == "land":
			for other in sim.world.players:
				var op: Dictionary = sim.world.players[other]
				if str(op.get("on_vessel", "")) == sid and str(op.get("vehicle", "")) == "passenger": leave_passenger(sim, str(other), st)
		# Step off to the side of the helm so the player stands on the deck (or the ground for the car).
		var local := Vector3(float(vd.get("radius", 2.0)) * 0.5, 0.0, 0.0)
		var wp := VesselDeck.to_world(st, local)
		if str(vd.get("medium", "")) == "land":
			wp = Vector3(wp.x, TerrainSampler.height_at(sim.world.world_seed, wp.x, wp.z), wp.z)
			player["on_vessel"] = ""
		else:
			wp.y = VesselDeck.deck_y(st)
			player["vessel_local"] = local
		player["pos"] = wp
		sim.emit_event({"type": Ids.EVT_PLAYER_TELEPORT, "player": pid, "pos": wp, "yaw": player["yaw"], "to": pid})
	player["vessel_id"] = ""
	player["vehicle"] = ""
	sim.emit_event({"type": Ids.EVT_PLAYER_STATE, "player": pid, "fields": {"vehicle": "", "vessel_id": ""}, "to": pid})
	return Simulation.ok()

## The vessel a player is driving, or {}.
static func driven(sim: Simulation, player: Dictionary) -> Dictionary:
	var sid := str(player.get("vessel_id", ""))
	if sid.is_empty() or not sim.world.structures.has(sid): return {}
	return sim.world.structures[sid]

static func attached(sim: Simulation, vessel_id: String) -> Array:
	var out: Array = []
	for sid in sim.world.structures:
		if str(sim.world.structures[sid].get("vessel", "")) == vessel_id: out.append(sid)
	return out

# ---------------------------------------------------------------- driving (called by MovementSystem)
## {ok, error, pos, speed}: where the vessel may go for this move.
static func validate_move(sim: Simulation, vessel: Dictionary, target: Vector3, cmd: Dictionary) -> Dictionary:
	var vd := VesselDeck.def_of(sim.data, vessel)
	var seed_value: int = sim.world.world_seed
	var medium := str(vd.get("medium", "sea"))
	var out := {"ok": true, "error": "", "pos": target, "speed": float(vd.get("speed", 6.0))}
	if not str(vd.get("fuel_item", "")).is_empty() and not has_fuel(sim, vessel, vd):
		return {"ok": false, "error": "no_fuel", "pos": target, "speed": 0.0}
	match medium:
		"sea":
			var r := float(vd.get("radius", 2.0)) * 0.6
			for off in [Vector3.ZERO, Vector3(r, 0, 0), Vector3(-r, 0, 0), Vector3(0, 0, r), Vector3(0, 0, -r)]:
				if not TerrainSampler.is_water(seed_value, target.x + off.x, target.z + off.z):
					return {"ok": false, "error": "shallows", "pos": target, "speed": 0.0}
			out["pos"] = Vector3(target.x, Rules.BOAT_WATER_Y, target.z)
		"land":
			if TerrainSampler.is_water(seed_value, target.x, target.z): return {"ok": false, "error": "water", "pos": target, "speed": 0.0}
			if TerrainSampler.slope_at(seed_value, target.x, target.z) > 0.9: return {"ok": false, "error": "slope", "pos": target, "speed": 0.0}
			out["pos"] = Vector3(target.x, TerrainSampler.height_at(seed_value, target.x, target.z), target.z)
		"air":
			var ground := TerrainSampler.height_at(seed_value, target.x, target.z)
			var want := float(cmd.get("fly_y", ground + 8.0))
			out["pos"] = Vector3(target.x, clampf(want, maxf(ground, Rules.BOAT_WATER_Y) + AIR_MIN, maxf(ground, Rules.BOAT_WATER_Y) + AIR_MAX), target.z)
	return out

static func has_fuel(sim: Simulation, vessel: Dictionary, vd: Dictionary) -> bool:
	if float(vessel.get("fuel", 0.0)) > 0.0: return true
	return InventoryOps.count(vessel.get("inv", {}), str(vd.get("fuel_item", ""))) > 0

## After an accepted move: burn fuel, carry the deck cargo and the people on it.
static func after_move(sim: Simulation, pid: String, vessel: Dictionary, from: Vector3, to: Vector3, yaw: float) -> void:
	var vd := VesselDeck.def_of(sim.data, vessel)
	var fuel_item := str(vd.get("fuel_item", ""))
	if not fuel_item.is_empty():
		var burn := from.distance_to(to) / 100.0 * float(vd.get("fuel_per_100m", 0.5))
		var fuel := float(vessel.get("fuel", 0.0)) - burn
		if fuel <= 0.0 and InventoryOps.count(vessel.get("inv", {}), fuel_item) > 0:
			InventoryOps.remove(vessel["inv"], fuel_item, 1)
			fuel += float(vd.get("tank", 30.0))
			sim.emit_event({"type": Ids.EVT_STORAGE, "structure": str(vessel["id"]), "inv": (vessel["inv"] as Dictionary).duplicate(true), "to": pid})
		vessel["fuel"] = maxf(0.0, fuel)
		if int(vessel["fuel"]) != int(vessel["fuel"] + burn):
			sim.emit_event({"type": Ids.EVT_PLAYER_STATE, "player": pid, "fields": {"vessel_fuel": vessel["fuel"]}, "to": pid})
	vessel["pos"] = to
	vessel["yaw"] = yaw
	sim.emit_event({"type": Ids.EVT_STRUCTURE_MOVED, "structure": str(vessel["id"]), "pos": to, "yaw": yaw})
	for sid in attached(sim, str(vessel["id"])):
		var st: Dictionary = sim.world.structures[sid]
		var wp := VesselDeck.to_world(vessel, st.get("vessel_local", Vector3.ZERO))
		st["pos"] = wp
		st["yaw"] = float(st.get("vessel_yaw", 0.0)) + yaw
		sim.emit_event({"type": Ids.EVT_STRUCTURE_MOVED, "structure": sid, "pos": wp, "yaw": float(st["yaw"])})
	for other in sim.world.players:
		if str(other) == pid: continue
		var op: Dictionary = sim.world.players[other]
		if str(op.get("on_vessel", "")) != str(vessel["id"]): continue
		var np := VesselDeck.to_world(vessel, op.get("vessel_local", Vector3.ZERO))
		np.y = VesselDeck.deck_y(vessel)
		op["pos"] = np
		sim.emit_event({"type": Ids.EVT_PLAYER_TELEPORT, "player": str(other), "pos": np, "yaw": float(op.get("yaw", 0.0)), "to": str(other)})

## Max pieces that may be built on a vessel's deck.
static func deck_capacity(sim: Simulation, vessel: Dictionary) -> int:
	return int(VesselDeck.def_of(sim.data, vessel).get("deck_slots", 0)) * DECK_PIECES_PER_SLOT

static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

static func emit_inventory(sim: Simulation, pid: String, player: Dictionary) -> void:
	sim.emit_event({"type": Ids.EVT_INVENTORY, "player": pid, "inv": player["inv"].duplicate(true), "hotbar": player.get("hotbar", []).duplicate(true), "to": pid})

# STATUS: DONE
# PHASE: 3
# DEPENDS: sim/systems/vessel_system.gd, sim/systems/creature_ai_system.gd, sim/terrain_sampler.gd
# SPEC: Open-sea pirate raids. A captain sailing far from land is eventually hunted by a pirate ship that
#   shells the hull (see CreatureAISystem._ship_think). Raiders vanish when left behind; hulls mend slowly in peace.
class_name SeaRaidSystem
extends SimSystem

const CHECK_TICKS := 100             # every ~5 s at 20 Hz
const FIRST_RAID_S := 60.0           # sailing time in open water before the first raid is possible
const COOLDOWN_S := 150.0            # quiet time after a raid
const RAID_CHANCE := 0.4
const OPEN_SEA_M := 400.0            # distance from the nearest island's coast counted as "open sea"
const SPAWN_DIST := 55.0
const LOSE_DIST := 160.0
const CUTTER_LEVEL := 18

func tick(sim: Simulation, _dt: float) -> void:
	if sim.world.tick % CHECK_TICKS != 0: return
	var near: Dictionary = {}
	for cid in sim.world.creatures.keys():
		var c: Dictionary = sim.world.creatures[cid]
		if not bool(c.get("alive", true)) or str(c.get("raid_owner", "")).is_empty(): continue
		var owner := str(c.get("raid_owner", ""))
		var pl: Dictionary = sim.world.players.get(owner, {})
		var v := VesselSystem.driven(sim, pl) if not pl.is_empty() else {}
		var cp: Vector3 = c.get("pos", Vector3.ZERO)
		if v.is_empty() or Vector2(cp.x - v["pos"].x, cp.z - v["pos"].z).length() > LOSE_DIST:
			c["alive"] = false
			sim.emit_event({"type": Ids.EVT_CREATURE_DIED, "creature": str(cid), "killer": "", "drops": {}})
		else:
			near[str(v["id"])] = true
	VesselSystem.mend_hulls(sim, near)
	for pid in sim.world.players:
		var player: Dictionary = sim.world.players[pid]
		if not bool(player.get("online", true)): continue
		var v := VesselSystem.driven(sim, player)
		if v.is_empty() or str(VesselDeck.def_of(sim.data, v).get("medium", "")) != "sea":
			player.erase("open_sea_s")
			continue
		var vp: Vector3 = v["pos"]
		if not is_open_sea(sim, vp):
			player.erase("open_sea_s")
			continue
		player["open_sea_s"] = float(player.get("open_sea_s", 0.0)) + CHECK_TICKS * Simulation.TICK_DT
		if float(player["open_sea_s"]) < FIRST_RAID_S or near.has(str(v["id"])): continue
		if sim.world.tick < int(player.get("raid_next_tick", 0)): continue
		if sim.rng.randf() > RAID_CHANCE: continue
		if spawn_raider(sim, str(pid), v) != "":
			player["raid_next_tick"] = sim.world.tick + int(COOLDOWN_S * Simulation.TICK_RATE)

## True when no island coast lies within OPEN_SEA_M of the point.
static func is_open_sea(sim: Simulation, p: Vector3) -> bool:
	var sd: int = sim.world.world_seed
	for k in 8:
		var a := TAU * float(k) / 8.0
		for r in [OPEN_SEA_M * 0.5, OPEN_SEA_M]:
			if not TerrainSampler.is_water(sd, p.x + cos(a) * r, p.z + sin(a) * r): return false
	return TerrainSampler.is_water(sd, p.x, p.z)

## Put a pirate ship on the water SPAWN_DIST from the vessel. Returns the creature id or "".
static func spawn_raider(sim: Simulation, pid: String, vessel: Dictionary) -> String:
	var player: Dictionary = sim.world.players[pid]
	var type_id := "pirate_cutter" if int(player.get("level", 1)) >= CUTTER_LEVEL and sim.rng.randf() < 0.4 else "pirate_skiff"
	var def := sim.data.get_def("creatures", type_id)
	if def.is_empty(): return ""
	var vp: Vector3 = vessel["pos"]
	var base := sim.rng.randf() * TAU
	for k in 8:
		var a := base + TAU * float(k) / 8.0
		var x := vp.x + cos(a) * SPAWN_DIST
		var z := vp.z + sin(a) * SPAWN_DIST
		if not TerrainSampler.is_water(sim.world.world_seed, x, z): continue
		var id := sim.world.new_id("c")
		var hp := int(def.get("hp", 100))
		var creature := {"id": id, "type": type_id, "hp": hp, "max_hp": hp, "alive": true, "owner": "", "tamed": false,
			"map_id": int(player.get("map_id", 1)), "boss": false, "raid_owner": pid}
		creature["pos"] = CreatureMedium.place(creature, def, sim.world.world_seed, x, z)
		sim.world.creatures[id] = creature
		sim.emit_event({"type": Ids.EVT_CREATURE_SPAWNED, "creature": creature.duplicate(true)})
		return id
	return ""

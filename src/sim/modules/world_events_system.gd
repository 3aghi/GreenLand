# STATUS: DONE
# PHASE: 9
# DEPENDS: sim/simulation.gd (spawn_node, emit_event), data table "world_events" (data/modules/world_events.json)
# SPEC: Random world events near each online player (idea #2 of docs/team/IDEAS_ROADMAP.md): a traveling merchant that sells
#   the rare regional materials (second route of docs/team/OWNER_INTERCONNECTED_WORLD.md), meteor showers and treasure flares
#   (temporary resource nodes), and night raids (hostile packs). Every event has a map marker (flags["world_events"] is mirrored
#   to clients), expires on its own, and one player has at most one event at a time. Master switch: data/modules/world_events.json
#   -> "world_event_config".enabled.
class_name WorldEventsSystem
extends SimSystem

const CHECK_EVERY_TICKS := 20
const MIN_DIST := 55.0
const MAX_DIST := 95.0

func tick(sim: Simulation, _dt: float) -> void:
	if sim.world.tick % CHECK_EVERY_TICKS != 7: return
	var cfg: Dictionary = sim.data.get_def("world_event_config", "main")
	if not bool(cfg.get("enabled", true)): return
	var active: Dictionary = sim.world.flags.get("world_events", {})
	for eid in active.keys():
		if sim.world.tick >= int(active[eid].get("expires_tick", 0)): _end(sim, str(eid))
	active = sim.world.flags.get("world_events", {})
	for pid in sim.world.players:
		var player: Dictionary = sim.world.players[pid]
		if not bool(player.get("online", true)): continue
		if not player.has("event_next_tick"):
			player["event_next_tick"] = sim.world.tick + int(float(cfg.get("first_event_s", 420.0)) * Simulation.TICK_RATE)
			continue
		if sim.world.tick < int(player["event_next_tick"]) or _player_has_event(active, str(pid)): continue
		var event_id := _choose(sim, player)
		if event_id != "" and start(sim, str(pid), event_id):
			var gap := sim.rng.randf_range(float(cfg.get("min_gap_s", 360.0)), float(cfg.get("max_gap_s", 720.0)))
			player["event_next_tick"] = sim.world.tick + int(gap * Simulation.TICK_RATE)
		else:
			player["event_next_tick"] = sim.world.tick + 30 * Simulation.TICK_RATE

func _player_has_event(active: Dictionary, pid: String) -> bool:
	for eid in active:
		if str(active[eid].get("player", "")) == pid: return true
	return false

func _choose(sim: Simulation, player: Dictionary) -> String:
	var night := TimeSystem.is_night(sim.world.hour)
	var weights := {}
	for id in sim.data.table("world_events"):
		var def: Dictionary = sim.data.get_def("world_events", str(id))
		if bool(def.get("night_only", false)) and not night: continue
		if int(player.get("level", 1)) < int(def.get("min_level", 1)): continue
		weights[str(id)] = float(def.get("weight", 1.0))
	var total := 0.0
	for k in weights: total += float(weights[k])
	if total <= 0.0: return ""
	var roll := sim.rng.randf() * total
	for k in weights:
		roll -= float(weights[k])
		if roll <= 0.0: return str(k)
	return str(weights.keys()[0])

## Starts event `event_id` near player `pid`. Returns false if no spot was found.
func start(sim: Simulation, pid: String, event_id: String) -> bool:
	var def := sim.data.get_def("world_events", event_id)
	var player: Dictionary = sim.world.players.get(pid, {})
	if def.is_empty() or player.is_empty(): return false
	var ppos: Vector3 = player.get("pos", Vector3.ZERO)
	var spot := Vector3.INF
	for attempt in 12:
		var a := sim.rng.randf_range(0.0, TAU)
		var d := sim.rng.randf_range(MIN_DIST, MAX_DIST)
		var x := ppos.x + cos(a) * d
		var z := ppos.z + sin(a) * d
		if TerrainSampler.is_water(sim.world.world_seed, x, z) or TerrainSampler.slope_at(sim.world.world_seed, x, z) > 0.7: continue
		spot = Vector3(x, TerrainSampler.height_at(sim.world.world_seed, x, z), z)
		break
	if spot == Vector3.INF: return false
	var eid := sim.world.new_id("ev")
	var ev := {"id": eid, "type": event_id, "player": pid, "pos": spot, "expires_tick": sim.world.tick + int(float(def.get("duration_s", 600.0)) * Simulation.TICK_RATE), "nodes": [], "creatures": [], "npc": ""}
	match str(def.get("kind", "")):
		"merchant":
			var npc_id := "evt_" + eid
			var npcs: Dictionary = sim.world.flags.get("npcs", {})
			npcs[npc_id] = {"id": npc_id, "shop_id": str(def.get("shop", "wandering_trader")), "pos": spot, "event": true}
			sim.world.flags["npcs"] = npcs
			ev["npc"] = npc_id
		"nodes":
			for i in int(def.get("count", 1)):
				var a2 := sim.rng.randf_range(0.0, TAU)
				var r2 := sim.rng.randf_range(0.0, float(def.get("radius", 10.0)))
				var p := spot + Vector3(cos(a2) * r2, 0.0, sin(a2) * r2)
				if TerrainSampler.is_water(sim.world.world_seed, p.x, p.z): continue
				p.y = TerrainSampler.height_at(sim.world.world_seed, p.x, p.z)
				var nid := sim.spawn_node(str(def["node"]), p)
				if nid != "": (ev["nodes"] as Array).append(nid)
			if (ev["nodes"] as Array).is_empty(): return false
		"raid":
			var level := int(player.get("level", 1))
			for pack in def.get("packs", []):
				if level < int(pack.get("min_level", 1)): continue
				for i in int(pack.get("count", 1)):
					var cdef := sim.data.get_def("creatures", str(pack["type"]))
					if cdef.is_empty(): continue
					var a3 := sim.rng.randf_range(0.0, TAU)
					var p3 := spot + Vector3(cos(a3) * 4.0, 0.0, sin(a3) * 4.0)
					p3.y = TerrainSampler.height_at(sim.world.world_seed, p3.x, p3.z)
					var cid := sim.world.new_id("c")
					var hp := int(cdef.get("hp", 10))
					var creature := {"id": cid, "type": str(pack["type"]), "pos": p3, "hp": hp, "max_hp": hp, "alive": true, "owner": "", "tamed": false, "map_id": int(player.get("map_id", 1)), "event": eid}
					sim.world.creatures[cid] = creature
					sim.emit_event({"type": Ids.EVT_CREATURE_SPAWNED, "creature": creature.duplicate(true)})
					(ev["creatures"] as Array).append(cid)
			if (ev["creatures"] as Array).is_empty(): return false
		_:
			return false
	var active: Dictionary = sim.world.flags.get("world_events", {})
	active[eid] = ev
	sim.world.flags["world_events"] = active
	_publish(sim, pid, "start", ev)
	return true

func _end(sim: Simulation, eid: String) -> void:
	var active: Dictionary = sim.world.flags.get("world_events", {})
	var ev: Dictionary = active.get(eid, {})
	if ev.is_empty(): return
	for nid in ev.get("nodes", []):
		if sim.world.nodes.has(str(nid)):
			sim.world.nodes.erase(str(nid))
			sim.emit_event({"type": Ids.EVT_NODE_REMOVED, "node": str(nid)})
	for cid in ev.get("creatures", []):
		var c: Dictionary = sim.world.creatures.get(str(cid), {})
		if not c.is_empty() and bool(c.get("alive", true)):
			sim.world.creatures.erase(str(cid))
			sim.emit_event({"type": Ids.EVT_CREATURE_DIED, "creature": str(cid), "silent": true})
	if str(ev.get("npc", "")) != "":
		var npcs: Dictionary = sim.world.flags.get("npcs", {})
		npcs.erase(str(ev["npc"]))
	active.erase(eid)
	sim.world.flags["world_events"] = active
	_publish(sim, str(ev.get("player", "")), "end", ev)

## Tells every client: markers + NPC list (mirror_flags) and a toast for the player the event belongs to.
func _publish(sim: Simulation, pid: String, phase: String, ev: Dictionary) -> void:
	var markers := {}
	var active: Dictionary = sim.world.flags.get("world_events", {})
	for k in active: markers[k] = {"type": active[k]["type"], "pos": active[k]["pos"], "player": active[k]["player"]}
	sim.emit_event({"type": "world_event", "phase": phase, "event": str(ev.get("type", "")), "player": pid, "pos": ev.get("pos", Vector3.ZERO),
		"mirror_flags": {"world_events": markers, "npcs": (sim.world.flags.get("npcs", {}) as Dictionary).duplicate(true)}})

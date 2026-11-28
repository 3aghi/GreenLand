# STATUS: DONE
# PHASE: 9
# DEPENDS: sim/world_def.gd (habitats), sim/terrain_sampler.gd, sim/simulation.gd (spawn_node)
# SPEC: Ecology-first placement. Rare creatures (dragons, wyrms), their feed plants, prey, guards and ore are NOT
#   scattered by biome weights; they live in the authored habitats of data/world.json:
#     creature_nest / creature_range -> up to `spawn_cap` creatures around the site, leashed to it (`home`, `leash`),
#         refilled one at a time every `respawn_s` seconds after a death;
#     plant_patch / resource_site    -> resource nodes spread over the site (count from `density`, capped).
#   A (habitat, map) pair is activated once when a player of that map comes within ACTIVATE_M, so the same
#   world is identical in every realm/map and far-away habitats cost nothing.
class_name HabitatSystem
extends SimSystem

const ACTIVATE_M := 700.0
const MAX_NODES_PER_SITE := 40
const NODE_SPACING := 2.5
const CHECK_TICKS := 20

func tick(sim: Simulation, _dt: float) -> void:
	if sim.world.tick % CHECK_TICKS != 0: return
	var world := WorldDef.shared()
	var state: Dictionary = sim.world.flags.get("habitats", {})
	var habitats := all_habitats(sim)
	for pid in sim.world.players:
		var player: Dictionary = sim.world.players[pid]
		if not bool(player.get("online", true)): continue
		var ppos: Vector3 = player.get("pos", Vector3.ZERO)
		var mid := int(player.get("map_id", 1))
		for h in habitats:
			var key := "%s@%d" % [str(h["id"]), mid]
			if state.has(key): continue
			var hp := Vector2(float(h["pos"][0]), float(h["pos"][1]))
			if Vector2(ppos.x, ppos.z).distance_to(hp) > ACTIVATE_M + float(h["radius"]): continue
			state[key] = {"next": 0}
			sim.world.flags["habitats"] = state
			_populate(sim, h, mid)
	# Refill dead creatures of active habitats, one per respawn interval.
	for key in state:
		var parts := str(key).split("@")
		var h := world.find(habitats, parts[0])
		if h.is_empty() or not (str(h["kind"]) in ["creature_nest", "creature_range"]): continue
		var mid2 := int(parts[1])
		var alive := count_alive(sim, str(h["id"]), mid2)
		var cap := int(h.get("spawn_cap", 1))
		var st: Dictionary = state[key]
		if alive >= cap:
			st["next"] = 0
			continue
		if int(st.get("next", 0)) == 0:
			st["next"] = sim.world.tick + int(float(h.get("respawn_s", 600.0)) * Simulation.TICK_RATE)
		elif sim.world.tick >= int(st["next"]):
			_spawn_creature(sim, h, mid2, alive)
			st["next"] = 0

## Authored habitats of world.json plus the dynamic ones the world generator registers (e.g. a Summit Titan on a tall peak).
static func all_habitats(sim: Simulation) -> Array:
	var out: Array = WorldDef.shared().habitats().duplicate()
	for id in sim.world.flags.get("dyn_habitats", {}): out.append(sim.world.flags["dyn_habitats"][id])
	return out

static func count_alive(sim: Simulation, habitat_id: String, mid: int) -> int:
	var n := 0
	for cid in sim.world.creatures:
		var c: Dictionary = sim.world.creatures[cid]
		if str(c.get("habitat", "")) == habitat_id and int(c.get("map_id", 1)) == mid and bool(c.get("alive", true)): n += 1
	return n

static func node_count_for(h: Dictionary) -> int:
	var r := float(h["radius"])
	return clampi(int(round(float(h.get("density", 0.3)) * r * r / 60.0)), 1, MAX_NODES_PER_SITE)

static func _u(seed_value: int, a: int, b: int, salt: int) -> float:
	var v := sin(float(seed_value) * 0.001 + float(a * 127 + b * 311 + salt * 1597)) * 43758.5453
	return v - floor(v)

static func _spot(sim: Simulation, h: Dictionary, k: int, salt_base: int, radius_scale: float) -> Vector2:
	var centre := Vector2(float(h["pos"][0]), float(h["pos"][1]))
	var sd: int = sim.world.world_seed
	var hid := str(h["id"]).hash() & 0xFFFF
	for attempt in 6:
		var a := TAU * _u(sd, hid, k, salt_base + attempt * 2)
		var r := float(h["radius"]) * radius_scale * sqrt(_u(sd, hid, k, salt_base + attempt * 2 + 1))
		var p := centre + Vector2(cos(a), sin(a)) * r
		if TerrainSampler.is_water(sd, p.x, p.y): continue
		if TerrainSampler.slope_at(sd, p.x, p.y) > 0.8: continue
		return p
	return Vector2.INF

func _populate(sim: Simulation, h: Dictionary, mid: int) -> void:
	match str(h["kind"]):
		"plant_patch", "resource_site":
			var placed: Array = []
			var want := node_count_for(h)
			for k in want * 3:
				if placed.size() >= want: break
				var p := _spot(sim, h, k, 11, 1.0)
				if p == Vector2.INF: continue
				var clear := true
				for q in placed:
					if (q as Vector2).distance_to(p) < NODE_SPACING: clear = false
				if not clear: continue
				placed.append(p)
				var nid := sim.spawn_node(str(h["node"]), Vector3(p.x, TerrainSampler.height_at(sim.world.world_seed, p.x, p.y), p.y), mid)
				if not nid.is_empty(): sim.world.nodes[nid]["habitat"] = str(h["id"])
		"creature_nest", "creature_range":
			for k in int(h.get("spawn_cap", 1)): _spawn_creature(sim, h, mid, k)

func _spawn_creature(sim: Simulation, h: Dictionary, mid: int, k: int) -> void:
	var def := sim.data.get_def("creatures", str(h["creature"]))
	if def.is_empty(): return
	# Nest dwellers stay inside the arena; range creatures spread over the whole range.
	var p := _spot(sim, h, k + 100 + sim.world.tick % 7, 31, 0.6 if str(h["kind"]) == "creature_nest" else 1.0)
	if p == Vector2.INF: p = Vector2(float(h["pos"][0]), float(h["pos"][1]))
	var id := sim.world.new_id("c")
	var hp := int(def.get("hp", 10))
	var leash := float(h.get("roam_radius", float(h["radius"]) * 1.6))
	var creature := {"id": id, "type": str(h["creature"]), "pos": Vector3(p.x, TerrainSampler.height_at(sim.world.world_seed, p.x, p.y), p.y), "hp": hp, "max_hp": hp,
		"alive": true, "owner": "", "tamed": false, "map_id": mid, "boss": bool(def.get("boss", false)),
		"habitat": str(h["id"]), "home": Vector3(float(h["pos"][0]), 0.0, float(h["pos"][1])), "leash": leash}
	sim.world.creatures[id] = creature
	sim.emit_event({"type": Ids.EVT_CREATURE_SPAWNED, "creature": creature.duplicate(true)})

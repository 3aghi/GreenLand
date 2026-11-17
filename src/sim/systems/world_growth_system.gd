# STATUS: DONE
# PHASE: 7
# DEPENDS: sim/world_generator.gd
# SPEC: The world is huge (90+ km of walking), so resource nodes are generated lazily AND unloaded again:
#   * every 2 s each online player triggers WorldGenerator.ensure_around(radius 2 chunks) (flags.generated_chunks);
#   * every 10 s chunks that are far (> PRUNE_M) from every online player of their map and whose nodes are all
#     untouched (alive, full hp, not habitat/keep) are removed together with their generated flag and announced with
#     a global EVT_NODE_REMOVED. Generation is deterministic, so walking back recreates the identical nodes.
#   This keeps simulation memory, saves, snapshots and client views proportional to what is near players,
#   not to how much of the world has ever been explored.
class_name WorldGrowthSystem
extends SimSystem

const RADIUS_CHUNKS := 2
const CHUNK := 32.0
const PRUNE_EVERY_TICKS := Simulation.TICK_RATE * 10
const PRUNE_M := 260.0

func tick(sim: Simulation, _dt: float) -> void:
	if sim.world.tick % (Simulation.TICK_RATE * 2) == 0:
		for pid in sim.world.players:
			var p: Dictionary = sim.world.players[pid]
			if not bool(p.get("online", true)): continue
			WorldGenerator.ensure_around(sim, p.get("pos", Vector3.ZERO), RADIUS_CHUNKS)
	if sim.world.tick % PRUNE_EVERY_TICKS == 5: prune(sim)

static func _chunk_key(mid: int, cx: int, cz: int) -> String:
	return "m%d_generated_%d_%d" % [mid, cx, cz]

static func _near_any_player(sim: Simulation, mid: int, x: float, z: float, dist: float) -> bool:
	for pid in sim.world.players:
		var p: Dictionary = sim.world.players[pid]
		if not bool(p.get("online", true)) or int(p.get("map_id", 1)) != mid: continue
		var pos: Vector3 = p.get("pos", Vector3.ZERO)
		if Vector2(pos.x - x, pos.z - z).length() <= dist: return true
	return false

## Returns the number of nodes unloaded.
static func prune(sim: Simulation) -> int:
	var groups := {}   # chunk key -> {"ids": [], "ok": bool, "mid": int, "cx": int, "cz": int}
	for nid in sim.world.nodes:
		var n: Dictionary = sim.world.nodes[nid]
		var pos: Vector3 = n.get("pos", Vector3.ZERO)
		var mid := int(n.get("map_id", 1))
		var cx := floori(pos.x / CHUNK)
		var cz := floori(pos.z / CHUNK)
		var key := _chunk_key(mid, cx, cz)
		if not groups.has(key): groups[key] = {"ids": [], "ok": true, "mid": mid, "cx": cx, "cz": cz}
		var g: Dictionary = groups[key]
		(g["ids"] as Array).append(str(nid))
		var untouched := bool(n.get("alive", true)) and int(n.get("hp", 0)) >= int(n.get("max_hp", 0)) and not n.has("habitat") and not n.has("keep")
		if not untouched: g["ok"] = false
	var generated: Dictionary = sim.world.flags.get("generated_chunks", {})
	var removed := 0
	for key in groups:
		var g2: Dictionary = groups[key]
		if not bool(g2["ok"]): continue
		var cxm := (float(g2["cx"]) + 0.5) * CHUNK
		var czm := (float(g2["cz"]) + 0.5) * CHUNK
		if _near_any_player(sim, int(g2["mid"]), cxm, czm, PRUNE_M): continue
		for nid in g2["ids"]:
			sim.world.nodes.erase(nid)
			sim.emit_event({"type": Ids.EVT_NODE_REMOVED, "node": str(nid)})
			removed += 1
		generated.erase(key)
	# Generated flags of empty chunks (no nodes) far from everyone.
	for key in generated.keys():
		if groups.has(key): continue
		var parts := str(key).split("_")
		if parts.size() != 4: continue
		var mid2 := int(parts[0].substr(1))
		var ccx := (float(int(parts[2])) + 0.5) * CHUNK
		var ccz := (float(int(parts[3])) + 0.5) * CHUNK
		if not _near_any_player(sim, mid2, ccx, ccz, PRUNE_M): generated.erase(key)
	sim.world.flags["generated_chunks"] = generated
	return removed

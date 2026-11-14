# STATUS: DONE
# PHASE: 7
# DEPENDS: sim/world_generator.gd
# SPEC: The island is large, so resource nodes are generated lazily: every 2 s each online player
#   triggers WorldGenerator.ensure_around(radius 2 chunks). Already generated chunks are skipped via
#   world.flags.generated_chunks. New nodes reach clients through EVT_NODE_SPAWNED.
class_name WorldGrowthSystem
extends SimSystem

const RADIUS_CHUNKS := 2

func tick(sim: Simulation, _dt: float) -> void:
	if sim.world.tick % (Simulation.TICK_RATE * 2) != 0: return
	for pid in sim.world.players:
		var p: Dictionary = sim.world.players[pid]
		if not bool(p.get("online", true)): continue
		WorldGenerator.ensure_around(sim, p.get("pos", Vector3.ZERO), RADIUS_CHUNKS)

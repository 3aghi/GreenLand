# STATUS: DONE
# PHASE: 2
# DEPENDS: sim/simulation.gd
# SPEC: Places persistent, data-driven NPC service locations in world flags for server validation.
class_name NPCSystem
extends SimSystem

func setup(sim: Simulation) -> void:
	var npcs: Dictionary = sim.world.flags.get("npcs", {})
	if not npcs.has("harbor_trader"):
		var x := 53.0
		var z := 0.0
		npcs["harbor_trader"] = {"id": "harbor_trader", "shop_id": "harbor_trader", "pos": Vector3(x, TerrainSampler.height_at(sim.world.world_seed, x, z), z)}
		sim.world.flags["npcs"] = npcs

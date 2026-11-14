# STATUS: DONE
# PHASE: 3
# DEPENDS: sim/terrain_sampler.gd
# SPEC: Tracks per-player biome and landmark discoveries and grants first-discovery XP.
class_name ExplorationSystem
extends SimSystem

func tick(sim: Simulation, _dt: float) -> void:
	if sim.world.tick % Simulation.TICK_RATE != 0: return
	for pid in sim.world.players:
		var player: Dictionary = sim.world.players[pid]
		var pos: Vector3 = player.get("pos", Vector3.ZERO)
		var discoveries: Dictionary = player.get("discoveries", {})
		var biome := TerrainSampler.biome_at(sim.world.world_seed, pos.x, pos.z)
		if not discoveries.has("biome:" + biome):
			_register(sim, str(pid), player, discoveries, "biome:" + biome, 5)
		var npcs: Dictionary = sim.world.flags.get("npcs", {})
		for npc_id in npcs:
			var npc: Dictionary = npcs[npc_id]
			var npc_pos: Vector3 = npc.get("pos", Vector3.ZERO)
			if Vector2(pos.x - npc_pos.x, pos.z - npc_pos.z).length() <= 8.0 and not discoveries.has("landmark:" + str(npc_id)):
				_register(sim, str(pid), player, discoveries, "landmark:" + str(npc_id), 10)

func _register(sim: Simulation, pid: String, player: Dictionary, discoveries: Dictionary, key: String, xp: int) -> void:
	discoveries[key] = true
	player["discoveries"] = discoveries
	player["xp"] = int(player.get("xp", 0)) + xp
	SkillSystem.add_xp(player, "survival", xp)
	sim.emit_event({"type": Ids.EVT_DISCOVERED, "player": pid, "discovery": key, "xp": xp, "to": pid})

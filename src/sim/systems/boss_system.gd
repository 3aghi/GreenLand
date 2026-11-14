# STATUS: DONE
# PHASE: 8
# DEPENDS: creature data, spawn_system
# SPEC: Seeds a few world boss altars. Bosses are strong creatures with boss=true.
class_name BossSystem
extends SimSystem

const ALTARS := [Vector2(120, 80), Vector2(-140, -90), Vector2(60, -160)]

func setup(sim: Simulation) -> void:
	if bool(sim.world.flags.get("bosses_seeded", false)):
		return
	sim.world.flags["bosses_seeded"] = true
	var types := ["ancient_golem", "brown_bear", "rock_golem"]
	for i in ALTARS.size():
		var xz: Vector2 = ALTARS[i]
		var x := xz.x
		var z := xz.y
		var tries := 0
		while TerrainSampler.is_water(sim.world.world_seed, x, z) and tries < 15:
			x += 8.0
			tries += 1
		var pos := Vector3(x, TerrainSampler.height_at(sim.world.world_seed, x, z), z)
		var sid := sim.world.new_id("s")
		sim.world.structures[sid] = {
			"id": sid, "building_id": "boss_altar", "type": "boss_altar", "owner": "",
			"pos": pos, "yaw": 0.0, "hp": 999, "born_tick": sim.world.tick, "map_id": 1, "harvest": 0, "last_produce_tick": sim.world.tick
		}
		sim.emit_event({"type": Ids.EVT_STRUCTURE_PLACED, "structure": sim.world.structures[sid].duplicate(true)})
		# Spawn boss near altar
		var cid := sim.world.new_id("c")
		var ctype: String = types[i % types.size()]
		var def := sim.data.get_def("creatures", ctype)
		if def.is_empty():
			ctype = "brown_bear"
			def = sim.data.get_def("creatures", ctype)
		var hp := float(def.get("hp", 80.0)) * 4.0
		sim.world.creatures[cid] = {
			"id": cid, "type": ctype, "pos": pos + Vector3(3, 0, 2), "yaw": 0.0,
			"hp": hp, "max_hp": hp, "alive": true, "boss": true, "map_id": 1,
			"tamed": false, "owner": "", "born_tick": sim.world.tick
		}
		sim.emit_event({"type": Ids.EVT_CREATURE_SPAWNED, "creature": sim.world.creatures[cid].duplicate(true)})

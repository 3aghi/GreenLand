# STATUS: DONE
# PHASE: 7
# DEPENDS: data/abilities.json
# SPEC: Utopia-style magic. Client may send ability_id OR draw shape (lightning/circle/triangle/v).
class_name MagicSystem
extends SimSystem

const COOLDOWN_TICKS := 40
const DRAW_MAP := {"lightning": "draw_lightning", "circle": "draw_heal", "triangle": "draw_wall", "v": "draw_fly"}

func setup(sim: Simulation) -> void:
	sim.register_command(Ids.CMD_CAST, _cmd_cast)

func _cmd_cast(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var ability_id := str(cmd.get("ability_id", ""))
	var draw := str(cmd.get("draw", "")).to_lower()
	if ability_id.is_empty() and draw in DRAW_MAP:
		ability_id = DRAW_MAP[draw]
	if ability_id.is_empty():
		return Simulation.fail("no_ability")
	var def := sim.data.get_def("abilities", ability_id)
	if def.is_empty():
		return Simulation.fail("unknown_ability")
	var player: Dictionary = sim.world.players[pid]
	if int(player.get("level", 1)) < int(def.get("min_level", 1)):
		return Simulation.fail("level_locked")
	if sim.world.tick < int(player.get("magic_ready_tick", 0)):
		return Simulation.fail("cooldown")
	var cost_food := float(def.get("cost_food", 5.0))
	var cost_water := float(def.get("cost_water", 3.0))
	if float(player.get("food", 0.0)) < cost_food or float(player.get("water", 0.0)) < cost_water:
		return Simulation.fail("need_vitals")
	player["food"] = float(player["food"]) - cost_food
	player["water"] = float(player["water"]) - cost_water
	player["magic_ready_tick"] = sim.world.tick + int(def.get("cooldown_ticks", COOLDOWN_TICKS))
	var effect := str(def.get("effect", ""))
	var power := float(def.get("power", 20.0))
	var pos: Vector3 = player.get("pos", Vector3.ZERO)
	match effect:
		"heal":
			player["hp"] = minf(float(player.get("max_hp", 100.0)), float(player.get("hp", 0.0)) + power)
		"damage_aoe":
			var radius := float(def.get("radius", 6.0))
			for cid in sim.world.creatures:
				var c: Dictionary = sim.world.creatures[cid]
				if not bool(c.get("alive", true)): continue
				if bool(c.get("tamed", false)): continue
				if int(c.get("map_id", 1)) != int(player.get("map_id", 1)): continue
				var cpos: Vector3 = c.get("pos", Vector3.ZERO)
				if Vector2(pos.x - cpos.x, pos.z - cpos.z).length() <= radius:
					c["hp"] = maxf(0.0, float(c.get("hp", 1.0)) - power)
					sim.emit_event({"type": Ids.EVT_CREATURE_DAMAGED, "creature": cid, "hp": c["hp"], "damage": power, "crit": false})
					if float(c["hp"]) <= 0.0:
						c["alive"] = false
						sim.emit_event({"type": Ids.EVT_CREATURE_DIED, "creature": cid, "killer": pid})
		"barrier":
			player["barrier_ticks"] = sim.world.tick + int(float(def.get("duration_s", 12.0)) * Simulation.TICK_RATE)
			player["barrier_power"] = power
		"short_fly":
			player["fly_ticks"] = sim.world.tick + int(float(def.get("duration_s", 4.0)) * Simulation.TICK_RATE)
			var yaw := float(player.get("yaw", 0.0))
			var forward := Basis(Vector3.UP, yaw) * Vector3(0, 0, -1)
			var dest := pos + forward * power + Vector3(0, 4.0, 0)
			dest.y = maxf(dest.y, TerrainSampler.height_at(sim.world.world_seed, dest.x, dest.z) + 0.5)
			player["pos"] = dest
			sim.emit_event({"type": Ids.EVT_PLAYER_TELEPORT, "player": pid, "pos": dest, "yaw": yaw, "to": pid})
		_:
			pass
	sim.emit_event({"type": Ids.EVT_VITALS, "player": pid, "hp": player.get("hp", 0), "food": player.get("food", 0), "water": player.get("water", 0), "stamina": player.get("stamina", 100), "to": pid})
	sim.emit_event({"type": "toast", "player": pid, "text": "toast.cast", "args": ["ability." + ability_id], "to": pid})
	return Simulation.ok()

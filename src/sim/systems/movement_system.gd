# STATUS: DONE
# PHASE: 0
# DEPENDS: src/sim/sim_system.gd, src/sim/rules.gd, src/sim/terrain_sampler.gd, src/sim/systems/vehicle_system.gd
# SPEC: Command 'move' {pos: Vector3, yaw: float}. The client moves its own avatar immediately
#   (prediction) and reports the position; the server accepts it only if it is physically
#   reachable since the last accepted report (speed limit, mount speed and authoritative encumbrance). A rejected move sends the player a
#   private EVT_PLAYER_TELEPORT back to the last good position. Accepted positions are
#   broadcast as EVT_PLAYER_MOVED at 10 Hz. Phase 1 adds terrain/water checks via TerrainSampler.
class_name MovementSystem
extends SimSystem

var _last_sent: Dictionary = {}

func setup(sim: Simulation) -> void:
	sim.register_command(Ids.CMD_MOVE, _cmd_move)

func _cmd_move(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var p: Dictionary = sim.world.players[pid]
	var target = cmd.get("pos", null)
	if typeof(target) != TYPE_VECTOR3:
		return Simulation.fail("bad_pos")
	var target_pos: Vector3 = target
	var ticks := maxi(1, sim.world.tick - int(p["last_move_tick"]))
	var move_speed := Rules.MAX_MOVE_SPEED
	if StatusEffectSystem.has(p, "swift"): move_speed *= Rules.SWIFT_MULT
	var mount_id := str(p.get("mount_id", ""))
	var flying := false
	var swim_ride := false       # on a water-going mount (dolphin, turtle, otter, serpent) and heading into / through water
	var will_check_fly := not mount_id.is_empty() and sim.world.creatures.has(mount_id)
	if not mount_id.is_empty() and sim.world.creatures.has(mount_id):
		var mount: Dictionary = sim.world.creatures[mount_id]
		var mdef := sim.data.get_def("creatures", str(mount.get("type", "")))
		move_speed = float(mdef.get("speed", move_speed)) * 1.15
		# Flying mounts (dragons) — Utopia-style limited flight with stamina
		var mmed := CreatureMedium.medium_of(mdef)
		swim_ride = CreatureMedium.swims(mmed) and (DiveSystem.is_diving(p) or TerrainSampler.is_water(sim.world.world_seed, target_pos.x, target_pos.z))
		if swim_ride and CreatureMedium.lives_in_water_only(mmed) and not TerrainSampler.is_water(sim.world.world_seed, target_pos.x, target_pos.z):
			return Simulation.fail("mount_water_only")            # a dolphin cannot carry its rider onto the beach
		flying = (bool(p.get("mount_can_fly", false)) or bool(mdef.get("can_fly", false))) and not swim_ride
		if flying:
			var stam := float(mount.get("pet_stamina", 100.0))
			if stam <= 0.0:
				flying = false  # exhausted → grounded
			else:
				mount["pet_stamina"] = maxf(0.0, stam - 0.8 * float(ticks) * Simulation.TICK_DT)
				# allow modest height above terrain while flying
				var ground_y := TerrainSampler.height_at(sim.world.world_seed, target_pos.x, target_pos.z)
				var desired_y := float(cmd.get("fly_y", ground_y + 4.0))
				target_pos.y = clampf(desired_y, ground_y + 0.5, ground_y + 12.0)
		# A tired ground mount (see MountStamina) can only walk until it has recovered.
		if not flying and MountStamina.is_exhausted(mount):
			move_speed = float(mdef.get("speed", move_speed)) * MountStamina.EXHAUSTED_ALLOW
	var sailing := SeaTravelSystem.is_sailing(p)
	var vessel := VesselSystem.driven(sim, p)
	var driving := not vessel.is_empty()
	var drive_air := false
	if driving:
		var vcheck := VesselSystem.validate_move(sim, vessel, target_pos, cmd)
		if not bool(vcheck["ok"]):
			sim.emit_event({"type": Ids.EVT_PLAYER_TELEPORT, "player": pid, "pos": p["pos"], "yaw": p["yaw"], "to": pid})
			return Simulation.fail(str(vcheck["error"]))
		target_pos = vcheck["pos"]
		move_speed = float(vcheck["speed"])
		drive_air = str(VesselDeck.def_of(sim.data, vessel).get("medium", "")) == "air"
	elif sailing:
		move_speed = Rules.BOAT_SPEED
		if TerrainSampler.is_water(sim.world.world_seed, target_pos.x, target_pos.z):
			target_pos.y = Rules.BOAT_WATER_Y
		else:
			# Sailing into the shore: step out of the boat onto dry land.
			p["vehicle"] = ""
			target_pos.y = TerrainSampler.height_at(sim.world.world_seed, target_pos.x, target_pos.z)
			sim.emit_event({"type": Ids.EVT_PLAYER_STATE, "player": pid, "fields": {"vehicle": ""}, "to": pid})
	elif (DiveSystem.is_diving(p) and mount_id.is_empty()) or swim_ride:
		# Swimming / diving (DiveSystem): moves through water in 3D; stepping onto land ends the dive after the move is accepted.
		# A water mount carries its rider at the mount's own speed.
		if mount_id.is_empty(): move_speed = DiveSystem.SWIM_SPEED
		elif not DiveSystem.is_diving(p): DiveSystem.start_dive(sim, pid, p)
		target_pos = DiveSystem.clamp_target(sim.world.world_seed, target_pos)
	elif not flying:
		var deck := VesselDeck.vessel_at(sim.world.structures, sim.data, target_pos.x, target_pos.z, float(p["pos"].y))
		if not deck.is_empty():
			# Walking on a boat / airship deck: the vessel carries you, and water below does not matter.
			target_pos.y = VesselDeck.deck_y(deck)
			p["on_vessel"] = str(deck["id"])
			p["vessel_local"] = VesselDeck.to_local(deck, target_pos)
		else:
			if TerrainSampler.is_water(sim.world.world_seed, target_pos.x, target_pos.z):
				sim.emit_event({"type": Ids.EVT_PLAYER_TELEPORT, "player": pid, "pos": p["pos"], "yaw": p["yaw"], "to": pid})
				return Simulation.fail("water")
			target_pos.y = TerrainSampler.height_at(sim.world.world_seed, target_pos.x, target_pos.z)
			p["on_vessel"] = ""
	# Carry weight is authoritative on the host as well as in client prediction.
	move_speed *= Encumbrance.speed_mult(sim.data, p)
	# Buildings and walls are solid on the host too (a client may not walk through them); someone already
	# standing inside one (old save, spawn) may still walk out.
	var map_id := int(p.get("map_id", 1))
	var cur_xz: Vector3 = p["pos"]
	if not flying and not drive_air and mount_id.is_empty() \
			and (LandmarkColliders.blocked(target_pos.x, target_pos.z) or SolidObstacles.blocked(sim.world.structures, sim.world.nodes, target_pos.x, target_pos.z, map_id)) \
			and not (LandmarkColliders.blocked(cur_xz.x, cur_xz.z) or SolidObstacles.blocked(sim.world.structures, sim.world.nodes, cur_xz.x, cur_xz.z, map_id)):
		sim.emit_event({"type": Ids.EVT_PLAYER_TELEPORT, "player": pid, "pos": p["pos"], "yaw": p["yaw"], "to": pid})
		return Simulation.fail("blocked")
	var on_foot := mount_id.is_empty() and not flying and not driving and not sailing and not drive_air \
			and not DiveSystem.is_diving(p) and not swim_ride
	if on_foot and bool(p.get("tired", false)) and sim.world.tick - int(p.get("tired_tick", 0)) > Rules.TIRED_GRACE_TICKS:
		move_speed = minf(move_speed, Rules.SPRINT_DETECT_SPEED)   # exhausted: walking pace only
	var allowed := move_speed * float(ticks) * Simulation.TICK_DT + Rules.MOVE_SLACK
	var cur: Vector3 = p["pos"]
	var dist := cur.distance_to(target_pos) if not flying else Vector2(cur.x - target_pos.x, cur.z - target_pos.z).length()
	if dist > allowed:
		sim.emit_event({"type": Ids.EVT_PLAYER_TELEPORT, "player": pid, "pos": cur, "yaw": p["yaw"], "to": pid})
		return Simulation.fail("too_fast")
	if on_foot:
		_sprint_cost(sim, pid, p, dist, ticks)
	p["pos"] = target_pos
	if driving:
		p["yaw"] = float(cmd.get("yaw", p["yaw"]))
		VesselSystem.after_move(sim, pid, vessel, cur, target_pos, float(p["yaw"]))
	if bool(p.get("climbing", false)):
		p["climbing"] = false
		p.erase("climb_node")
	if not mount_id.is_empty() and sim.world.creatures.has(mount_id):
		var ridden: Dictionary = sim.world.creatures[mount_id]
		ridden["pos"] = target_pos
		sim.emit_event({"type": Ids.EVT_CREATURE_MOVED, "creature": mount_id, "pos": target_pos})
		if flying:
			ridden["ride_last_tick"] = sim.world.tick   # in the air: flight stamina (above) applies, not ground regeneration
		else:
			var ride_def := sim.data.get_def("creatures", str(ridden.get("type", "")))
			var ride_dist := Vector2(cur.x - target_pos.x, cur.z - target_pos.z).length()
			if MountStamina.record_ride(ridden, float(ride_def.get("speed", 0.0)), ride_dist, ticks, sim.world.tick):
				MountStamina.emit(sim, pid, mount_id, ridden)
	DiveSystem.after_move(sim, pid, p)
	p["yaw"] = float(cmd.get("yaw", p["yaw"]))
	p["last_move_tick"] = sim.world.tick
	p["last_input_seq"] = int(cmd.get("_seq", p.get("last_input_seq", 0)))
	return Simulation.ok()

func tick(sim: Simulation, _dt: float) -> void:
	if sim.world.tick % 2 != 0:
		return
	for pid in sim.world.players:
		var p: Dictionary = sim.world.players[pid]
		var pos: Vector3 = p["pos"]
		if not _last_sent.has(pid) or _last_sent[pid] != pos:
			_last_sent[pid] = pos
			sim.emit_event({"type": Ids.EVT_PLAYER_MOVED, "player": pid, "pos": pos, "yaw": p["yaw"], "ack_seq": int(p.get("last_input_seq", 0))})


## Running on foot costs stamina; at zero you are "tired" and can only walk until it recovers (SurvivalSystem.regen_stamina).
func _sprint_cost(sim: Simulation, pid: String, p: Dictionary, dist: float, ticks: int) -> void:
	var secs := float(ticks) * Simulation.TICK_DT
	if secs <= 0.0 or dist / secs <= Rules.SPRINT_DETECT_SPEED:
		return
	p["sprint_tick"] = sim.world.tick
	var s := maxf(0.0, float(p.get("stamina", Rules.STAMINA_MAX)) - Rules.STAMINA_SPRINT_DRAIN_PER_S * minf(secs, 1.0))
	p["stamina"] = s
	if s <= 0.0 and not bool(p.get("tired", false)):
		p["tired"] = true
		p["tired_tick"] = sim.world.tick
		sim.emit_event({"type": Ids.EVT_VITALS, "player": pid, "hp": p["hp"], "food": p["food"], "water": p["water"],
			"stamina": 0.0, "tired": true, "to": pid})
		sim.emit_event({"type": "toast", "player": pid, "text": "toast.tired", "args": [], "to": pid})

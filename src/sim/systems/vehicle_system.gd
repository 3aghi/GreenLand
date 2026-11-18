# STATUS: DONE
# PHASE: 3
# DEPENDS: sim/systems/taming_system.gd, sim/terrain_sampler.gd
# SPEC: Mount owned rideable creatures with a saddle and dismount safely.
class_name VehicleSystem
extends SimSystem

func setup(sim: Simulation) -> void:
	sim.register_command(Ids.CMD_MOUNT, _cmd_mount)
	sim.register_command(Ids.CMD_DISMOUNT, _cmd_dismount)

func _cmd_mount(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var cid := str(cmd.get("creature_id", ""))
	if not sim.world.creatures.has(cid): return Simulation.fail("no_such_creature")
	var creature: Dictionary = sim.world.creatures[cid]
	var def := sim.data.get_def("creatures", str(creature.get("type", "")))
	if not bool(def.get("rideable", false)) or not bool(creature.get("tamed", false)) or not bool(creature.get("alive", true)): return Simulation.fail("not_rideable")
	if str(creature.get("owner", "")) != pid: return Simulation.fail("not_owner")
	var player: Dictionary = sim.world.players[pid]
	var player_pos: Vector3 = player.get("pos", Vector3.ZERO)
	var creature_pos: Vector3 = creature.get("pos", Vector3.ZERO)
	if Vector2(player_pos.x - creature_pos.x, player_pos.z - creature_pos.z).length() > Rules.INTERACT_REACH: return Simulation.fail("too_far")
	if InventoryOps.count(sim.world.players[pid]["inv"], "saddle") < 1: return Simulation.fail("need_saddle")
	if not str(player.get("mount_id", "")).is_empty(): return Simulation.fail("already_mounted")
	if DiveSystem.is_diving(player) and not CreatureMedium.swims(CreatureMedium.medium_of(def)): return Simulation.fail("diving")
	if MountKnockoff.remount_blocked(sim, player): return Simulation.fail("mount_startled")   # just shot out of the saddle
	player["mount_id"] = cid
	creature["mounted_by"] = pid
	# Flying mounts (dragons) — Utopia Origin style
	var can_fly := bool(def.get("can_fly", false)) or str(creature.get("type", "")) in ["ember_drake", "glacial_wyrm", "cinder_hawk"]
	player["mount_can_fly"] = can_fly
	if not creature.has("pet_stamina"):
		creature["pet_stamina"] = 100.0
	# Public (no "to"): other players must see the rider on the saddle too (client MountRider).
	sim.emit_event({"type": Ids.EVT_MOUNTED, "player": pid, "creature": cid, "can_fly": can_fly})
	MountStamina.emit(sim, pid, cid, creature)   # the rider's HUD / speed starts from the mount's real condition
	return Simulation.ok()

func _cmd_dismount(sim: Simulation, pid: String, _cmd: Dictionary) -> Dictionary:
	var player: Dictionary = sim.world.players[pid]
	var cid := str(player.get("mount_id", ""))
	if cid.is_empty(): return Simulation.fail("not_mounted")
	if sim.world.creatures.has(cid): sim.world.creatures[cid].erase("mounted_by")
	player["mount_id"] = ""
	sim.emit_event({"type": Ids.EVT_DISMOUNTED, "player": pid, "creature": cid,
		"player_fields": {"mount_stamina": MountStamina.MAX, "mount_exhausted": false}})
	return Simulation.ok()

## Resting mounts (nobody galloping them) recover stamina; a mounted one tells its rider.
func _regen_resting_mounts(sim: Simulation) -> void:
	var seconds := float(MountStamina.IDLE_TICKS) * Simulation.TICK_DT
	for cid in sim.world.creatures:
		var creature: Dictionary = sim.world.creatures[cid]
		if not creature.has("pet_stamina") or not bool(creature.get("alive", true)):
			continue
		if not MountStamina.rest_tick(creature, sim.world.tick, seconds):
			continue
		var rider := str(creature.get("mounted_by", ""))
		if not rider.is_empty() and sim.world.players.has(rider):
			MountStamina.emit(sim, rider, str(cid), creature)

## Board a placeable raft (item use sets player.vehicle = raft).
func tick(sim: Simulation, _dt: float) -> void:
	if sim.world.tick % MountStamina.IDLE_TICKS == 0:
		_regen_resting_mounts(sim)
	for pid in sim.world.players:
		var p: Dictionary = sim.world.players[pid]
		if str(p.get("vehicle", "")) != "raft":
			continue
		# Slight speed boost on water
		var pos: Vector3 = p.get("pos", Vector3.ZERO)
		if TerrainSampler.is_water(sim.world.world_seed, pos.x, pos.z):
			p["on_raft"] = true
		else:
			p["on_raft"] = false

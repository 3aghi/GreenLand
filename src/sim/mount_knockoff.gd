# STATUS: DONE
# PHASE: 3
# DEPENDS: sim/rules.gd, sim/systems/equipment_system.gd, sim/terrain_sampler.gd
# SPEC: A rider flying on a bird or dragon can be shot (bow / crossbow) or hooked (sickle in the tool slot) out of the saddle.
#   PvpSystem asks `unseating_reach` before its range check and calls `unseat` after a landed hit. Unseating dismounts the
#   rider, drops him to the ground (host position = landing spot, so the next move report is legal), deals fall damage
#   (never lethal on its own: the hit itself can still kill), and blocks re-mounting for a few seconds.
#   Client: EVT_RIDER_UNSEATED (public) drives the tumbling fall animation (PlayerView.play_fall) and the mount's flinch.
# EVENT: Ids.EVT_RIDER_UNSEATED {player, creature, attacker, height, damage, from: Vector3, to: Vector3}
class_name MountKnockoff
extends RefCounted

const AIRBORNE_MIN := 1.5          # m above the ground for a rider to count as "in the air"
const RANGED_REACH := 20.0         # bow / crossbow range against an airborne rider
const SICKLE_REACH := 7.0          # a sickle hooks the rider out of the saddle (short, but it works on low flyers)
const SAFE_FALL_M := 2.0
const FALL_DAMAGE_PER_M := 3.5
const FALL_MAX_FRACTION := 0.5     # of max hp: a fall alone never takes more than half
const REMOUNT_BLOCK_S := 4.0
const GRAVITY := 9.8               # the client animates the fall with the same constant

## Height of a player above the terrain (m).
static func height_above_ground(sim: Simulation, pos: Vector3) -> float:
	return pos.y - TerrainSampler.height_at(sim.world.world_seed, pos.x, pos.z)

## The target sits on a flying mount and is clearly in the air.
static func is_airborne_rider(sim: Simulation, target: Dictionary) -> bool:
	var mount_id := str(target.get("mount_id", ""))
	if mount_id.is_empty() or not sim.world.creatures.has(mount_id): return false
	var mdef := sim.data.get_def("creatures", str((sim.world.creatures[mount_id] as Dictionary).get("type", "")))
	var flies := bool(target.get("mount_can_fly", false)) or bool(mdef.get("can_fly", false))
	if not flies: return false
	return height_above_ground(sim, target.get("pos", Vector3.ZERO)) >= AIRBORNE_MIN

## Range at which this attacker can pull `target` out of the saddle; 0 = cannot (not airborne / wrong weapon).
static func unseating_reach(sim: Simulation, attacker_id: String, target: Dictionary) -> float:
	if not is_airborne_rider(sim, target): return 0.0
	var attacker: Dictionary = sim.world.players.get(attacker_id, {})
	var equip: Dictionary = attacker.get("equip", {})
	var reach := 0.0
	var weapon := sim.data.get_def("items", str(equip.get("weapon", "")))
	if bool(weapon.get("ranged", false)): reach = RANGED_REACH
	var tool := sim.data.get_def("items", str(equip.get("tool", "")))
	if str(tool.get("tool", "")) == "sickle": reach = maxf(reach, SICKLE_REACH)
	return reach

static func fall_damage(height: float) -> float:
	return maxf(0.0, height - SAFE_FALL_M) * FALL_DAMAGE_PER_M

static func remount_blocked(sim: Simulation, player: Dictionary) -> bool:
	return sim.world.tick < int(player.get("mount_block_until", 0))

## Throw the rider out of the saddle. Call after the hit damage was applied. Returns the event dictionary (empty if nothing happened).
static func unseat(sim: Simulation, attacker_id: String, target_id: String) -> Dictionary:
	var target: Dictionary = sim.world.players.get(target_id, {})
	var mount_id := str(target.get("mount_id", ""))
	if target.is_empty() or mount_id.is_empty() or not sim.world.creatures.has(mount_id): return {}
	var from: Vector3 = target.get("pos", Vector3.ZERO)
	var ground := TerrainSampler.height_at(sim.world.world_seed, from.x, from.z)
	var height := maxf(from.y - ground, 0.0)
	var land := Vector3(from.x, ground, from.z)
	var mount: Dictionary = sim.world.creatures[mount_id]
	mount.erase("mounted_by")
	target["mount_id"] = ""
	target["mount_can_fly"] = false
	target["mount_block_until"] = sim.world.tick + int(REMOUNT_BLOCK_S * Simulation.TICK_RATE)
	sim.emit_event({"type": Ids.EVT_DISMOUNTED, "player": target_id, "creature": mount_id,
		"player_fields": {"mount_stamina": MountStamina.MAX, "mount_exhausted": false}})
	# The host position is the landing spot: the rider's next (grounded) move report is then a short, legal step.
	target["pos"] = land
	mount["pos"] = land
	sim.emit_event({"type": Ids.EVT_CREATURE_MOVED, "creature": mount_id, "pos": land})
	sim.emit_event({"type": Ids.EVT_PLAYER_TELEPORT, "player": target_id, "pos": land, "yaw": float(target.get("yaw", 0.0)), "to": target_id})
	var hp := float(target.get("hp", 0.0))
	var damage := 0.0
	if hp > 0.0:
		var cap := float(target.get("max_hp", Rules.PLAYER_MAX_HP)) * FALL_MAX_FRACTION
		damage = roundf(minf(fall_damage(height), cap))
		damage = minf(damage, maxf(hp - 1.0, 0.0))      # a fall alone never kills
		target["hp"] = hp - damage
		sim.emit_event({"type": Ids.EVT_VITALS, "player": target_id, "hp": target["hp"], "food": target.get("food", 100.0), "water": target.get("water", 100.0), "to": target_id})
	var ev := {"type": Ids.EVT_RIDER_UNSEATED, "player": target_id, "creature": mount_id, "attacker": attacker_id,
		"height": height, "damage": damage, "from": from, "to": land}
	sim.emit_event(ev)
	return ev

## Fall time (s) for a drop of `height` metres; used by the client animation and tests.
static func fall_time(height: float) -> float:
	return sqrt(2.0 * maxf(height, 0.0) / GRAVITY)

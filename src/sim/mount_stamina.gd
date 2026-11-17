# STATUS: DONE
# PHASE: 3
# DEPENDS: sim/rules.gd, sim/simulation.gd
# SPEC: Authoritative stamina for RIDDEN GROUND mounts. Galloping (average speed clearly above the mount's data speed)
#   drains creature.pet_stamina; trotting regenerates slowly and standing still regenerates fast. At 0 the mount is
#   `exhausted` and may only walk until it has recovered RECOVER_AT (hysteresis, so it cannot flicker at the limit).
#   Flying mounts keep their own flight drain in MovementSystem and never go through record_ride().
# SPEED MODEL (client and host share the constants): trot = data speed * TROT_MULT, gallop = data speed * GALLOP_MULT,
#   exhausted = data speed * EXHAUSTED_MULT. The host measures the AVERAGE speed over WINDOW_TICKS of reports, not the
#   speed of single reports, because reports arrive at 15 Hz against a 20 Hz tick and single-report speeds jitter by +-50%.
# EVENT: "mount_stamina" {player, creature, stamina, exhausted, to} + "player_fields" {mount_stamina, mount_exhausted}
#   so GameClient mirrors it into the rider's player dictionary without any edit of game_client.gd.
class_name MountStamina
extends RefCounted

const EVT := "mount_stamina"
const MAX := 100.0
const TROT_MULT := 0.95            # what PlayerController rides at by default (unchanged from before this module)
const GALLOP_MULT := 1.12          # sprint toggle while mounted; stays under the host allowance of 1.15x
const EXHAUSTED_MULT := 0.6        # an exhausted mount only walks
const EXHAUSTED_ALLOW := 0.8       # host speed allowance for an exhausted mount (EXHAUSTED_MULT plus lag margin)
const GALLOP_THRESHOLD := 1.03     # average speed above data speed * this counts as galloping (trot 0.95 / gallop 1.12)
const GALLOP_DRAIN_PER_S := 14.0   # about 7 s of galloping from full
const TROT_REGEN_PER_S := 3.0
const REST_REGEN_PER_S := 12.0
const RECOVER_AT := 25.0
const WINDOW_TICKS := 20           # 1 s averaging window
const IDLE_TICKS := 10             # no ride report for this long = resting

## Base ground speed (m/s) of a mount, capped like the client always did.
static func cruise_speed(def_speed: float) -> float:
	return clampf(def_speed, 0.0, Rules.MAX_MOVE_SPEED)

## Speed the rider's client should move at (m/s). Pure, used by PlayerController and tests.
static func client_speed(def_speed: float, want_gallop: bool, exhausted: bool, can_fly: bool = false) -> float:
	var cruise := cruise_speed(def_speed)
	if exhausted and not can_fly:
		return cruise * EXHAUSTED_MULT
	if want_gallop and not can_fly:
		return cruise * GALLOP_MULT
	return cruise * TROT_MULT

## True while a ridden ground mount is too tired to do anything but walk.
static func is_exhausted(mount: Dictionary) -> bool:
	return bool(mount.get("exhausted", false))

## Feed one accepted move report of a ridden ground mount. Returns true when the mirrored state changed
## (the caller then emits the event). `dist` = horizontal metres since the previous report, `ticks` = server ticks since then.
static func record_ride(mount: Dictionary, def_speed: float, dist: float, ticks: int, now_tick: int) -> bool:
	var acc_dist := float(mount.get("_ride_dist", 0.0)) + maxf(dist, 0.0)
	var acc_ticks := int(mount.get("_ride_ticks", 0)) + maxi(ticks, 1)
	mount["ride_last_tick"] = now_tick
	if acc_ticks < WINDOW_TICKS:
		mount["_ride_dist"] = acc_dist
		mount["_ride_ticks"] = acc_ticks
		return false
	var seconds := float(acc_ticks) * Simulation.TICK_DT
	var avg_speed := acc_dist / seconds
	mount["_ride_dist"] = 0.0
	mount["_ride_ticks"] = 0
	var galloping := avg_speed > cruise_speed(def_speed) * GALLOP_THRESHOLD
	return _apply(mount, seconds, galloping, avg_speed > 0.05)

## Resting regeneration for a mount that has not been ridden for IDLE_TICKS (standing rider or nobody on it).
## Call at most every IDLE_TICKS ticks; returns true when the mirrored state changed.
static func rest_tick(mount: Dictionary, now_tick: int, seconds: float) -> bool:
	if now_tick - int(mount.get("ride_last_tick", -1000000)) < IDLE_TICKS:
		return false
	mount["_ride_dist"] = 0.0
	mount["_ride_ticks"] = 0
	if float(mount.get("pet_stamina", MAX)) >= MAX and not is_exhausted(mount):
		return false
	return _apply(mount, seconds, false, false)

static func _apply(mount: Dictionary, seconds: float, galloping: bool, moving: bool) -> bool:
	var before := float(mount.get("pet_stamina", MAX))
	var stamina := before
	if galloping:
		stamina -= GALLOP_DRAIN_PER_S * seconds
	elif moving:
		stamina += TROT_REGEN_PER_S * seconds
	else:
		stamina += REST_REGEN_PER_S * seconds
	stamina = clampf(stamina, 0.0, MAX)
	var was_exhausted := is_exhausted(mount)
	var exhausted := was_exhausted
	if stamina <= 0.0:
		exhausted = true
	elif was_exhausted and stamina >= RECOVER_AT:
		exhausted = false
	mount["pet_stamina"] = stamina
	mount["exhausted"] = exhausted
	return exhausted != was_exhausted or absf(stamina - before) >= 0.5

## Tell the rider (privately) how tired the mount is; GameClient merges player_fields into the rider's mirror.
static func emit(sim: Simulation, pid: String, cid: String, mount: Dictionary) -> void:
	var stamina := float(mount.get("pet_stamina", MAX))
	var exhausted := is_exhausted(mount)
	sim.emit_event({"type": EVT, "player": pid, "creature": cid, "stamina": stamina, "exhausted": exhausted,
		"player_fields": {"mount_stamina": stamina, "mount_exhausted": exhausted}, "to": pid})

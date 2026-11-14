# STATUS: DONE
# PHASE: 0
# DEPENDS: src/sim/sim_system.gd
# SPEC: Advances the world clock. 24 game hours = DAY_LENGTH_SECONDS real seconds. Emits
#   EVT_TIME every 5 s of simulation time (clients interpolate between them) and
#   EVT_NIGHT_CHANGED when night starts or ends.
class_name TimeSystem
extends SimSystem

const DAY_LENGTH_SECONDS := 1200.0
const NIGHT_START := 19.0
const NIGHT_END := 5.5
const BROADCAST_EVERY_TICKS := 100

static func is_night(hour: float) -> bool:
	return hour >= NIGHT_START or hour < NIGHT_END

func tick(sim: Simulation, dt: float) -> void:
	var w := sim.world
	var was_night := is_night(w.hour)
	w.hour += dt * 24.0 / DAY_LENGTH_SECONDS
	if w.hour >= 24.0:
		w.hour -= 24.0
		w.day += 1
	var now_night := is_night(w.hour)
	if now_night != was_night:
		sim.emit_event({"type": Ids.EVT_NIGHT_CHANGED, "night": now_night})
	if w.tick % BROADCAST_EVERY_TICKS == 0:
		sim.emit_event({"type": Ids.EVT_TIME, "day": w.day, "hour": w.hour})

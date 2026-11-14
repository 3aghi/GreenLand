# STATUS: DONE
# PHASE: 2
# DEPENDS: sim/simulation.gd
# SPEC: Host-authoritative island weather cycle with periodic public weather events.
class_name WeatherSystem
extends SimSystem

const CHANGE_INTERVAL_TICKS := 3600
const WEATHER_TYPES := ["clear", "clear", "rain", "storm", "fog"]

func setup(sim: Simulation) -> void:
	if not sim.world.flags.has("weather"):
		sim.world.flags["weather"] = "clear"
		sim.world.flags["weather_next_tick"] = sim.world.tick + CHANGE_INTERVAL_TICKS

func tick(sim: Simulation, _dt: float) -> void:
	if sim.world.tick < int(sim.world.flags.get("weather_next_tick", CHANGE_INTERVAL_TICKS)): return
	var current := str(sim.world.flags.get("weather", "clear"))
	var next := current
	for attempt in 4:
		next = WEATHER_TYPES[sim.rng.randi_range(0, WEATHER_TYPES.size() - 1)]
		if next != current: break
	sim.world.flags["weather"] = next
	sim.world.flags["weather_next_tick"] = sim.world.tick + CHANGE_INTERVAL_TICKS
	var temperature := 20.0
	if TimeSystem.is_night(sim.world.hour): temperature -= 7.0
	if next == "storm": temperature -= 3.0
	sim.emit_event({"type": Ids.EVT_WEATHER, "weather": next, "temperature": temperature})

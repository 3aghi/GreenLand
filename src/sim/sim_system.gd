# STATUS: DONE
# PHASE: 0
# DEPENDS: src/sim/simulation.gd
# SPEC: Base class of every gameplay system. A system registers command handlers in setup() and
#   does periodic work in tick(). Systems must not keep a reference to the Simulation (it is
#   always passed in) and must keep all persistent state inside sim.world, never in the system.
#   Command handler signature: func(sim: Simulation, player_id: String, cmd: Dictionary) -> Dictionary
#   returning Simulation.ok() or Simulation.fail("error_code").
class_name SimSystem
extends RefCounted

## Called once when the system is added to a Simulation.
func setup(_sim: Simulation) -> void:
	pass

## Called once per fixed simulation tick (Simulation.TICK_RATE per second).
func tick(_sim: Simulation, _dt: float) -> void:
	pass

# STATUS: DONE
# Example module system. Copy this file, rename it and put your own system in src/sim/modules/.
# It is auto-registered by Simulation._load_module_systems(). Delete if unwanted.
extends SimSystem

func setup(_sim: Simulation) -> void:
	pass

func tick(_sim: Simulation, _dt: float) -> void:
	pass

# STATUS: DONE
# PHASE: 8
# SPEC: Soft tutorial toasts for new players (Utopia Xiaxia-style tips).
class_name TutorialSystem
extends SimSystem

const TIPS := [
	"Gather wood and stone. Craft a Wooden Club and tools.",
	"Build a Campfire before night — monsters fear fire.",
	"Climb a tree at night if a bear chases you.",
	"Sleeping Bag sets your respawn. Interact to bind it.",
	"Feed stunned animals, then use a Collar to capture them.",
	"Map Portals near spawn travel between Map 1–10.",
	"Draw magic: lightning, heal circle, wall, sky leap.",
	"Wear a Fur Coat when nights get cold.",
]

func tick(sim: Simulation, _dt: float) -> void:
	if sim.world.tick % (Simulation.TICK_RATE * 45) != 0:
		return
	for pid in sim.world.players:
		var p: Dictionary = sim.world.players[pid]
		if int(p.get("level", 1)) > 8:
			continue
		var step := int(p.get("tutorial_step", 0))
		if step >= TIPS.size():
			continue
		# Space tips by playtime ticks
		var born := int(p.get("born_tick", 0))
		if sim.world.tick - born < step * Simulation.TICK_RATE * 50:
			continue
		p["tutorial_step"] = step + 1
		sim.emit_event({"type": "toast", "player": pid, "text": "toast.tip_%d" % step, "args": [], "to": pid})

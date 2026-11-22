# STATUS: DONE
# PHASE: 2
# DEPENDS: sim/simulation.gd
# SPEC: Timed player effects stored as remaining simulation ticks and replicated privately.
# API: static func apply(sim, pid, effect_id, seconds); static func has(player, effect_id)
class_name StatusEffectSystem
extends SimSystem

func tick(sim: Simulation, _dt: float) -> void:
	for pid in sim.world.players:
		var player: Dictionary = sim.world.players[pid]
		var effects: Dictionary = player.get("effects", {})
		var changed := false
		for effect_id in effects.keys():
			effects[effect_id] = int(effects[effect_id]) - 1
			if int(effects[effect_id]) <= 0:
				effects.erase(effect_id)
				changed = true
		if changed:
			player["effects"] = effects
			sim.emit_event({"type": Ids.EVT_STATUS_EFFECT, "player": str(pid), "effects": effects.duplicate(true), "to": str(pid)})

static func apply(sim: Simulation, pid: String, effect_id: String, seconds: float) -> void:
	if not sim.world.players.has(pid) or effect_id.is_empty(): return
	var player: Dictionary = sim.world.players[pid]
	var effects: Dictionary = player.get("effects", {})
	effects[effect_id] = maxi(1, int(seconds * Simulation.TICK_RATE))
	player["effects"] = effects
	sim.emit_event({"type": Ids.EVT_STATUS_EFFECT, "player": pid, "effects": effects.duplicate(true), "to": pid})

static func has(player: Dictionary, effect_id: String) -> bool:
	return int(player.get("effects", {}).get(effect_id, 0)) > 0

## A curse (Chimera claws) halves the armour worn until it runs out.
static func armor_after_curse(player: Dictionary, armor: float) -> float:
	return armor * 0.5 if has(player, "cursed") else armor

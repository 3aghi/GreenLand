# STATUS: DONE
# PHASE: 0
# DEPENDS: src/sim/simulation.gd
# SPEC: Rolls a loot table from data/loot_tables.json using the simulation's seeded RNG.
#   Table format: {"entries": [{"item": id, "min": n, "max": n, "chance": 0..1}]}.
#   Returns {item_id: count}. Rarity-scaled or conditional drops are added here later.
class_name LootRoller
extends RefCounted

static func roll(sim: Simulation, table_id: String) -> Dictionary:
	var out := {}
	var loot_table := sim.data.get_def("loot_tables", table_id)
	var entries: Array = loot_table.get("entries", [])
	for e in entries:
		var chance := float(e.get("chance", 1.0))
		if sim.rng.randf() > chance:
			continue
		var lo := int(e.get("min", 1))
		var hi := int(e.get("max", lo))
		var n := sim.rng.randi_range(lo, maxi(lo, hi))
		if n > 0:
			var id := str(e.get("item", ""))
			if id != "":
				out[id] = int(out.get(id, 0)) + n
	return out

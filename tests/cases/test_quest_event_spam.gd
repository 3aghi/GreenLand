# STATUS: DONE
# PHASE: 9
# DEPENDS: sim/systems/quest_system.gd
# SPEC: Found by the year soak: quest_updated was re-emitted for every unfinished quest every second (25M events in 255 days).
#   Now it only fires when a quest's progress or completion changes.
extends RefCounted

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "data loads")
	var sim := Simulation.new(data)
	sim.add_player("q", "Q")
	for i in 60: sim.step()
	sim.drain_events()
	var count := 0
	for i in 200:   # 10 seconds of idling
		sim.step()
	for ev in sim.drain_events():
		if str(ev.get("type", "")) == Ids.EVT_QUEST_UPDATED: count += 1
	t.eq(count, 0, "idle player gets no quest_updated spam")
	InventoryOps.add(sim.world.players["q"]["inv"], "wood", 5)
	sim.world.players["q"]["gathered"] = {"wood": 50}
	for i in 60: sim.step()
	var after := 0
	for ev in sim.drain_events():
		if str(ev.get("type", "")) == Ids.EVT_QUEST_UPDATED: after += 1
	t.check(after >= 1, "a real progress change still emits quest_updated")

extends RefCounted
## World events: start/expire, markers mirrored, merchant NPC + shop, nodes cleaned up, raids spawn hostile packs, one event per player.

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "game data loads")
	var sim := Simulation.new(data)
	sim.add_player("e", "Eventer")
	sim.step()
	var me: Dictionary = sim.world.players["e"]
	me["pos"] = Vector3(0, TerrainSampler.height_at(sim.world.world_seed, 0, 0), 0)
	var sys: WorldEventsSystem = null
	for s in sim._systems: if s is WorldEventsSystem: sys = s
	t.check(sys != null, "system is registered")
	if sys == null: return
	sim.drain_events()
	t.check(sys.start(sim, "e", "traveling_merchant"), "merchant event starts")
	var active: Dictionary = sim.world.flags.get("world_events", {})
	t.eq(active.size(), 1, "one active event")
	var evs := sim.drain_events()
	var announced := false
	for ev in evs: if str(ev.get("type", "")) == "world_event" and ev.has("mirror_flags") and (ev["mirror_flags"]["world_events"] as Dictionary).size() == 1: announced = true
	t.check(announced, "start is announced with a map marker")
	var npc_found := false
	for nid in sim.world.flags["npcs"]: if str(nid).begins_with("evt_"): npc_found = true
	t.check(npc_found, "merchant NPC exists")
	# the shop sells signature materials
	var sells: Dictionary = data.get_def("shops", "wandering_trader").get("sells", {})
	t.check(sells.has("ember_crystal") and sells.has("sky_ore"), "merchant sells regional materials")
	# meteors and flares create nodes; they vanish at the end
	t.check(sys.start(sim, "e", "meteor_shower"), "meteor shower starts")
	var nodes_before := sim.world.nodes.size()
	for eid in (sim.world.flags["world_events"] as Dictionary).keys(): sim.world.flags["world_events"][eid]["expires_tick"] = 0
	for i in WorldEventsSystem.CHECK_EVERY_TICKS * 2: sim.step()
	t.eq((sim.world.flags.get("world_events", {}) as Dictionary).size(), 0, "events expire")
	t.check(sim.world.nodes.size() < nodes_before, "event nodes are removed")
	for nid in sim.world.flags["npcs"]: t.check(not str(nid).begins_with("evt_"), "merchant NPC leaves with the event")
	# raid spawns hostiles
	me["level"] = 12
	var before := sim.world.creatures.size()
	t.check(sys.start(sim, "e", "night_raid"), "raid starts")
	t.check(sim.world.creatures.size() >= before + 3, "raid spawns a pack")
	# scheduler: first event is scheduled, then fires, never two at once
	for eid in (sim.world.flags["world_events"] as Dictionary).keys(): sim.world.flags["world_events"][eid]["expires_tick"] = 0
	for i in 40: sim.step()
	me.erase("event_next_tick")
	for i in 40: sim.step()
	t.check(me.has("event_next_tick"), "player gets a schedule")
	me["event_next_tick"] = 0
	for i in 60: sim.step()
	t.check((sim.world.flags.get("world_events", {}) as Dictionary).size() <= 1, "at most one event per player")

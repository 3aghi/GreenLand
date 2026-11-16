extends RefCounted
## Multi-room dungeon (hollow_crypt): sealed doors, encounters, one-time rewards, boss hall, exit structure.

func _sim(data: GameData) -> Simulation:
	var sim := Simulation.new(data)
	sim.add_player("d", "Delver")
	return sim

func _kill_room(sim: Simulation, did: String, room: int) -> void:
	for n in 8:
		var cid := DungeonSystem.creature_id(did, room, n)
		if sim.world.creatures.has(cid):
			sim.world.creatures[cid]["alive"] = false
			sim.world.creatures[cid]["hp"] = 0.0

func _structures_of(sim: Simulation, building_id: String, did: String) -> Array:
	var out := []
	for sid in sim.world.structures:
		var st: Dictionary = sim.world.structures[sid]
		if str(st.get("building_id", "")) == building_id and str(st.get("dungeon_id", "")) == did: out.append(st)
	return out

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "game data loads")
	var did := "hollow_crypt"
	var sim := _sim(data)
	var me: Dictionary = sim.world.players["d"]

	# World setup: entrance marker, one door per encounter room, one exit.
	t.eq(_structures_of(sim, "dungeon_entrance", did).size(), 1, "hollow crypt has one entrance")
	t.eq(_structures_of(sim, "dungeon_door", did).size(), 2, "one sealed door per encounter room")
	t.eq(_structures_of(sim, "dungeon_exit", did).size(), 1, "one way out")
	t.eq(_structures_of(sim, "dungeon_exit", "starter_ruins").size(), 1, "classic dungeons get an exit too (players were stuck inside)")
	DungeonSystem.ensure_world(sim)
	t.eq(_structures_of(sim, "dungeon_door", did).size(), 2, "ensure_world is idempotent")
	for b in ["dungeon_door", "dungeon_exit"]:
		t.check(not data.get_def("buildings", b).is_empty(), "%s has a building definition" % b)
		t.check(Localization.tr_key(str(data.get_def("buildings", b).get("name_key", ""))) != "", "%s has a name" % b)

	# Enter: room 0 guardians appear, boss does not yet.
	me["pos"] = sim.world.flags["dungeons"][did]["entrance"]
	t.check(bool(sim.submit("d", {"type": Ids.CMD_DUNGEON_ENTER}).get("ok", false)), "enter hollow crypt")
	t.eq(str(me["dungeon"]), did, "player is inside")
	t.eq(int(me["dungeon_room"]), 0, "starts in room 0")
	t.check(sim.world.creatures.has(DungeonSystem.creature_id(did, 0, 0)), "room 0 guardian spawned")
	t.check(sim.world.creatures.has(DungeonSystem.creature_id(did, 0, 1)), "room 0 has two guardians")
	t.check(not sim.world.creatures.has(DungeonSystem.creature_id(did, 1, 0)), "room 1 is not populated yet")
	t.check(not sim.world.creatures.has("boss_" + did), "the boss waits behind the doors")

	# Sealed door: cannot advance while guardians live, nothing is paid.
	var coins_before := int(me["inv"].get("coin", 0))
	var sealed := sim.submit("d", {"type": Ids.CMD_DUNGEON_ADVANCE})
	t.check(not bool(sealed.get("ok", true)), "door stays sealed while guardians are alive")
	t.eq(int(me["dungeon_room"]), 0, "still in room 0")
	t.eq(int(me["inv"].get("coin", 0)), coins_before, "no reward for a sealed door")

	# One guardian down is not enough.
	sim.world.creatures[DungeonSystem.creature_id(did, 0, 0)]["alive"] = false
	sim.world.creatures[DungeonSystem.creature_id(did, 0, 0)]["hp"] = 0.0
	t.check(not DungeonSystem.room_cleared(sim, did, 0), "half-cleared room is not cleared")

	# Clear room 0 -> door opens through the structure interaction path too.
	_kill_room(sim, did, 0)
	t.check(DungeonSystem.room_cleared(sim, did, 0), "all guardians dead = room cleared")
	var door: Dictionary = (_structures_of(sim, "dungeon_door", did)[0] as Dictionary)
	me["pos"] = door["pos"]
	var opened := sim.submit("d", {"type": Ids.CMD_INTERACT, "structure_id": str(door["id"])})
	t.check(bool(opened.get("ok", false)), "interacting with the door opens it once cleared")
	t.eq(int(me["dungeon_room"]), 1, "moved to room 1")
	t.eq(int(me["inv"].get("coin", 0)), coins_before + 10, "room 0 reward paid")
	t.check(sim.world.creatures.has(DungeonSystem.creature_id(did, 1, 2)), "room 1 spawned its three guardians")
	var room1_x := float((me["pos"] as Vector3).x)
	t.check(absf(room1_x - DungeonSystem.room_center(did, 1).x) < 0.01, "player stands in room 1")

	# Room 1 -> boss hall; the reward is paid only once.
	_kill_room(sim, did, 1)
	t.check(bool(sim.submit("d", {"type": Ids.CMD_DUNGEON_ADVANCE}).get("ok", false)), "advance into the boss hall")
	t.eq(int(me["dungeon_room"]), 2, "in the boss hall")
	t.check(sim.world.creatures.has("boss_" + did), "boss spawns in the boss hall")
	t.eq(str(sim.world.creatures["boss_" + did].get("dungeon", "")), did, "boss knows its dungeon")
	t.eq(int(me["inv"].get("bone", 0)), 4, "room 1 reward paid (bone)")
	t.check(not bool(sim.submit("d", {"type": Ids.CMD_DUNGEON_ADVANCE}).get("ok", true)), "no door after the boss hall")

	# Killing the boss marks THIS dungeon cleared (not starter_ruins) and the exit pays the loot once.
	t.check(not bool(sim.world.flags["dungeons"][did]["cleared"]), "not cleared before the boss dies")
	CombatSystem.deal_damage(sim, "d", "boss_" + did, 99999.0, false, false)
	t.check(bool(sim.world.flags["dungeons"][did]["cleared"]), "boss kill clears its own dungeon")
	t.check(not bool(sim.world.flags["dungeons"]["starter_ruins"]["cleared"]), "boss kill does not clear starter_ruins")
	var exit_st: Dictionary = (_structures_of(sim, "dungeon_exit", did)[0] as Dictionary)
	me["pos"] = exit_st["pos"]
	var coins_pre_exit := int(me["inv"].get("coin", 0))
	t.check(bool(sim.submit("d", {"type": Ids.CMD_INTERACT, "structure_id": str(exit_st["id"])}).get("ok", false)), "exit structure leads out")
	t.eq(str(me["dungeon"]), "", "player is outside again")
	t.check(int(me["inv"].get("coin", 0)) >= coins_pre_exit + 60, "boss loot paid on exit")
	t.check(int(me["inv"].get("iron_ingot", 0)) >= 3, "boss loot includes iron ingots")

	# Second visit: encounter rooms stay cleared and rewards are not minted again.
	var coins_after := int(me["inv"].get("coin", 0))
	me["pos"] = sim.world.flags["dungeons"][did]["entrance"]
	sim.submit("d", {"type": Ids.CMD_DUNGEON_ENTER})
	t.check(DungeonSystem.room_cleared(sim, did, 0), "room 0 stays cleared on a second visit")
	t.check(bool(sim.submit("d", {"type": Ids.CMD_DUNGEON_ADVANCE}).get("ok", false)), "cleared door opens at once")
	t.eq(int(me["inv"].get("coin", 0)), coins_after, "room reward is not paid twice")

	# Old saves: a world that has the dungeons bag but no props gets doors/exits added on load.
	var old := _sim(data)
	var bag: Dictionary = old.world.flags["dungeons"]
	(bag[did] as Dictionary).erase("props")
	for sid in old.world.structures.keys():
		var st: Dictionary = old.world.structures[sid]
		if str(st.get("building_id", "")) in ["dungeon_door", "dungeon_exit"]: old.world.structures.erase(sid)
	DungeonSystem.ensure_world(old)
	t.eq(_structures_of(old, "dungeon_door", did).size(), 2, "old worlds regain their doors")
	t.check(_structures_of(old, "dungeon_exit", did).size() >= 1, "old worlds regain their exits")

	# Client models for the new structures exist (an unknown id would render as an invisible node).
	for b in ["dungeon_door", "dungeon_exit"]:
		var model := PlaceholderFactory.make("structure", b)
		t.check(model != null and model.get_child_count() >= 2, "%s has a placeholder model" % b)
		if model != null: model.free()

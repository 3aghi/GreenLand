extends RefCounted
## HUD room banner: server announces dungeon room state; banner text is derived purely from it.

func run(t: TestCtx) -> void:
	t.check(not bool(DungeonBannerUI.read({})["shown"]), "hidden outside dungeons")
	var r := DungeonBannerUI.read({"dungeon": "hollow_crypt", "dungeon_room": 0, "dungeon_room_total": 3, "dungeon_room_cleared": false}, false)
	t.eq(str(r["text"]), "Room 1 / 3 · 🔒 Guardians alive", "locked first room")
	t.check(bool(r["locked"]), "locked flag")
	r = DungeonBannerUI.read({"dungeon": "hollow_crypt", "dungeon_room": 1, "dungeon_room_total": 3, "dungeon_room_cleared": true}, false)
	t.eq(str(r["text"]), "Room 2 / 3 · ✔ Door open", "cleared middle room")
	r = DungeonBannerUI.read({"dungeon": "hollow_crypt", "dungeon_room": 2, "dungeon_room_total": 3, "dungeon_room_cleared": false}, false)
	t.eq(str(r["text"]), "Boss hall · 🔒 Guardians alive", "boss hall")
	t.check(DungeonBannerUI.read({"dungeon": "x", "dungeon_room": 0, "dungeon_room_total": 1}, true)["text"].begins_with("تالار باس"), "Persian boss hall")

	# Server side: entering/advancing/leaving emits state for the banner.
	var data := GameData.new()
	t.check(data.load_all(), "game data loads")
	var sim := Simulation.new(data)
	sim.add_player("d", "Delver")
	var me: Dictionary = sim.world.players["d"]
	var states: Array = []
	var e: Vector2 = DungeonSystem.DUNGEONS["hollow_crypt"]["entrance"]
	me["pos"] = Vector3(e.x, TerrainSampler.height_at(sim.world.world_seed, e.x, e.y), e.y)
	var enter := sim.submit("d", {"type": Ids.CMD_DUNGEON_ENTER})
	t.check(bool(enter.get("ok", false)), "enter hollow crypt: %s" % str(enter))
	for n in 30: _step(sim, states)
	t.check(states.size() >= 1, "state announced on entering")
	var last: Dictionary = states[states.size() - 1]
	t.eq(str(last["dungeon"]), "hollow_crypt", "banner dungeon id")
	t.eq(int(last["dungeon_room"]), 0, "room 0")
	t.check(int(last["dungeon_room_total"]) >= 3, "total rooms incl. boss hall (%d)" % int(last["dungeon_room_total"]))
	t.check(not bool(last["dungeon_room_cleared"]), "guardians alive at first")
	# Kill the guardians of room 0 -> cleared state is announced.
	for n in 8:
		var c: Dictionary = sim.world.creatures.get(DungeonSystem.creature_id("hollow_crypt", 0, n), {})
		if not c.is_empty(): c["alive"] = false; c["hp"] = 0.0
	for n in 30: _step(sim, states)
	t.check(bool(states[states.size() - 1]["dungeon_room_cleared"]), "cleared state announced after the guardians fall")
	sim.submit("d", {"type": Ids.CMD_DUNGEON_ADVANCE})
	for n in 30: _step(sim, states)
	t.eq(int(states[states.size() - 1]["dungeon_room"]), 1, "advance announces room 2")
	sim.submit("d", {"type": Ids.CMD_DUNGEON_EXIT})
	for n in 30: _step(sim, states)
	t.eq(str(states[states.size() - 1]["dungeon"]), "", "leaving clears the banner state")

func _step(sim: Simulation, states: Array) -> void:
	sim.step()
	for ev in sim.drain_events():
		if str(ev.get("type", "")) == Ids.EVT_PLAYER_STATE and (ev.get("fields", {}) as Dictionary).has("dungeon"): states.append(ev["fields"])

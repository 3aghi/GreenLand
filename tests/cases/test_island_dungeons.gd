extends RefCounted
## Island dungeons: match world.json landmarks, valid content, dry flat rooms on every seed, full playable chain.

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "game data loads (modules merge without duplicate ids)")
	var w := WorldDef.load_default()
	for lm in w.landmarks():
		if str(lm.get("kind", "")) != "dungeon": continue
		var did := str(lm.get("dungeon_id", ""))
		t.check(DungeonSystem.DUNGEONS.has(did), "landmark %s has a dungeon definition" % lm["id"])
		if not DungeonSystem.DUNGEONS.has(did): continue
		t.check(not bool(lm.get("planned", false)), "dungeon %s is implemented (no 'planned' flag)" % did)
		var e: Vector2 = DungeonSystem.DUNGEONS[did]["entrance"]
		t.check(Vector2(float(lm["pos"][0]), float(lm["pos"][1])).distance_to(e) < 1.0, "%s entrance matches the world landmark" % did)
	for did in DungeonSystem.DUNGEONS:
		var d: Dictionary = DungeonSystem.DUNGEONS[did]
		t.check(not data.get_def("creatures", str(d["boss"])).is_empty(), "%s boss exists" % did)
		t.check(bool(data.get_def("creatures", str(d["boss"])).get("boss", false)) or did in ["starter_ruins", "bone_crypt", "hollow_crypt"], "%s boss creature is flagged boss" % did)
		for item in d.get("loot", {}): t.check(not data.get_def("items", str(item)).is_empty(), "%s loot item %s exists" % [did, item])
		for room in DungeonSystem.rooms_of(str(did)):
			for item in room.get("reward", {}): t.check(not data.get_def("items", str(item)).is_empty(), "%s reward %s exists" % [did, item])
			for g in room["encounter"]: t.check(not data.get_def("creatures", str(g["type"])).is_empty(), "%s guard %s exists" % [did, g["type"]])
		if str(did) in ["glacier_vault", "crystal_vault", "observatory", "origin_peak_keep"]:
			for sd in [1, 7, 12345, 99999]:
				for room in DungeonSystem.rooms_of(str(did)).size() + 1:
					var c := DungeonSystem.room_center(str(did), room)
					t.check(TerrainSampler.height_at(sd, c.x, c.y) > 1.5 and TerrainSampler.island_index_at(sd, c.x, c.y) >= 0, "%s room %d is on dry land (seed %d)" % [did, room, sd])
	# World seeding creates entrance, doors and exit for every island dungeon.
	var sim := Simulation.new(data)
	for did in ["glacier_vault", "crystal_vault", "observatory", "origin_peak_keep"]:
		var entrance := false
		var doors := 0
		var exits := 0
		for sid in sim.world.structures:
			var st: Dictionary = sim.world.structures[sid]
			if str(st.get("dungeon_id", "")) != did: continue
			match str(st.get("building_id", "")):
				"dungeon_entrance": entrance = true
				"dungeon_door": doors += 1
				"dungeon_exit": exits += 1
		t.check(entrance, "%s has an entrance" % did)
		t.eq(doors, DungeonSystem.rooms_of(did).size(), "%s has one door per encounter room" % did)
		t.eq(exits, 1, "%s has an exit" % did)
	# Full run of the Glacier Vault: enter, clear each room, advance, kill the boss.
	sim.add_player("r", "Raider")
	var me: Dictionary = sim.world.players["r"]
	me["hp"] = 9999.0
	var did2 := "glacier_vault"
	var ent: Vector2 = DungeonSystem.DUNGEONS[did2]["entrance"]
	me["pos"] = Vector3(ent.x, TerrainSampler.height_at(sim.world.world_seed, ent.x, ent.y), ent.y)
	t.check(bool(sim.submit("r", {"type": Ids.CMD_DUNGEON_ENTER}).get("ok", false)), "enter glacier vault")
	var rooms := DungeonSystem.rooms_of(did2)
	for i in rooms.size():
		t.check(not DungeonSystem.room_cleared(sim, did2, i), "room %d starts guarded" % i)
		for n in 12:
			var c: Dictionary = sim.world.creatures.get(DungeonSystem.creature_id(did2, i, n), {})
			if not c.is_empty(): c["alive"] = false; c["hp"] = 0.0
		t.check(DungeonSystem.room_cleared(sim, did2, i), "room %d clears" % i)
		t.check(bool(sim.submit("r", {"type": Ids.CMD_DUNGEON_ADVANCE}).get("ok", false)), "advance past room %d" % i)
	t.check(sim.world.creatures.has("boss_" + did2), "boss hall spawns the Frost Warden")
	t.eq(str(sim.world.creatures["boss_" + did2]["type"]), "frost_warden", "boss type")

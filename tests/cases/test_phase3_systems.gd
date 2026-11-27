extends RefCounted
## Phase 3 fishing, mounting, enchanting, exploration and dungeon entry.

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "content loads for phase 3")
	var fishing_sim := Simulation.new(data)
	fishing_sim.add_player("angler", "Angler")
	var angler: Dictionary = fishing_sim.world.players["angler"]
	angler["inv"]["fishing_rod"] = 1
	angler["pos"] = shore_pos(fishing_sim.world.world_seed)
	angler["yaw"] = 0.0
	var cast := fishing_sim.submit("angler", {"type": Ids.CMD_FISH_CAST})
	t.check(bool(cast.get("ok", false)), "fishing cast works beside water")
	for i in 40: fishing_sim.step()
	var reel := fishing_sim.submit("angler", {"type": Ids.CMD_FISH_REEL})
	t.check(bool(reel.get("ok", false)), "reeling inside bite window succeeds")
	t.eq(int(angler["inv"].get("reef_fish", 0)) + int(angler["inv"].get("deep_fish", 0)), 1, "fishing grants a biome/time fish")

	var mount_sim := Simulation.new(data)
	mount_sim.add_player("rider", "Rider")
	var rider: Dictionary = mount_sim.world.players["rider"]
	rider["inv"]["saddle"] = 1
	var rider_pos: Vector3 = rider["pos"]
	mount_sim.world.creatures["stag"] = {"id": "stag", "type": "sky_stag", "pos": rider_pos + Vector3(1, 0, 0), "hp": 60, "alive": true, "tamed": true, "owner": "rider"}
	var mounted := mount_sim.submit("rider", {"type": Ids.CMD_MOUNT, "creature_id": "stag"})
	t.check(bool(mounted.get("ok", false)), "owner mounts rideable pet with saddle")
	var next_pos := rider_pos + Vector3(0.5, 0, 0)
	next_pos.y = TerrainSampler.height_at(mount_sim.world.world_seed, next_pos.x, next_pos.z)
	var moved := mount_sim.submit("rider", {"type": Ids.CMD_MOVE, "pos": next_pos, "yaw": 0.0})
	t.check(bool(moved.get("ok", false)), "mounted movement uses mount speed")
	t.eq(mount_sim.world.creatures["stag"]["pos"], next_pos, "mount follows authoritative player movement")
	var dismounted := mount_sim.submit("rider", {"type": Ids.CMD_DISMOUNT})
	t.check(bool(dismounted.get("ok", false)), "rider can dismount")

	var enchant_sim := Simulation.new(data)
	enchant_sim.add_player("smith", "Smith")
	var smith: Dictionary = enchant_sim.world.players["smith"]
	smith["inv"]["wooden_spear"] = 1
	smith["inv"]["enchant_stone"] = 1
	enchant_sim.submit("smith", {"type": Ids.CMD_EQUIP, "item_id": "wooden_spear", "slot": "weapon"})
	var no_table := enchant_sim.submit("smith", {"type": Ids.CMD_ENCHANT, "item_slot": "weapon", "stone_id": "enchant_stone"})
	t.eq(str(no_table.get("error", "")), "need_rune_table", "enchanting needs a rune table")
	smith["blueprints"] = ["rune_table"]
	smith["inv"]["stone"] = 10; smith["inv"]["crystal"] = 2; smith["inv"]["plank"] = 4
	enchant_sim.submit("smith", {"type": Ids.CMD_PLACE_STRUCTURE, "building_id": "rune_table", "pos": smith["pos"] + Vector3(2, 0, 0), "yaw": 0.0})
	var enchanted := enchant_sim.submit("smith", {"type": Ids.CMD_ENCHANT, "item_slot": "weapon", "stone_id": "enchant_stone"})
	t.check(bool(enchanted.get("ok", false)), "enchant stone applies an affix")
	t.check(float(EquipmentSystem.stats_of(enchant_sim, "smith").damage) >= 12.0, "weapon affix increases damage")

	var dungeon_sim := Simulation.new(data)
	dungeon_sim.add_player("delver", "Delver")
	var delver: Dictionary = dungeon_sim.world.players["delver"]
	delver["pos"] = dungeon_sim.world.flags["starter_ruins"]["entrance"]
	var entered := dungeon_sim.submit("delver", {"type": Ids.CMD_DUNGEON_ENTER})
	t.check(bool(entered.get("ok", false)), "starter ruins entrance works")
	t.check(dungeon_sim.world.creatures.has("boss_starter_ruins"), "ruins spawns its guardian")
	var exited := dungeon_sim.submit("delver", {"type": Ids.CMD_DUNGEON_EXIT})
	t.check(bool(exited.get("ok", false)), "dungeon exit returns player to spawn")

static func shore_pos(seed_value: int) -> Vector3:
	var z := 0.0
	while z > -900.0 and not TerrainSampler.is_water(seed_value, 40.0, z): z -= 1.0
	return Vector3(40.0, 0.0, z + 2.0)

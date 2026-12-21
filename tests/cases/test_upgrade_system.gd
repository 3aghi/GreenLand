extends RefCounted
## Anvil tempering + the enchant-follows-the-item fix.

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "content loads")
	var sim := Simulation.new(data)
	sim.add_player("a", "Smith")
	var p: Dictionary = sim.world.players["a"]
	p["level"] = 30
	p["inv"] = {"wooden_spear": 1, "stone_spear": 1, "coin": 5000, "iron_ingot": 20, "steel_ingot": 20, "gold_ingot": 20, "mythril_ingot": 20, "plank": 4}
	sim.submit("a", {"type": Ids.CMD_EQUIP, "item_id": "wooden_spear", "slot": "weapon"})
	var base := float(EquipmentSystem.stats_of(sim, "a").damage)
	t.eq(str(sim.submit("a", {"type": Ids.CMD_UPGRADE_ITEM, "slot": "weapon"}).get("error", "")), "need_anvil", "tempering needs an anvil")
	p["inv"]["iron_ingot"] = 20
	var placed := sim.submit("a", {"type": Ids.CMD_PLACE_STRUCTURE, "building_id": "anvil", "pos": p["pos"] + Vector3(2, 0, 0), "yaw": 0.0})
	t.check(bool(placed.get("ok", false)), "anvil placed: %s" % str(placed))
	t.eq(str(sim.submit("a", {"type": Ids.CMD_UPGRADE_ITEM, "slot": "head"}).get("error", "")), "empty_slot", "empty slot refused")
	var r := sim.submit("a", {"type": Ids.CMD_UPGRADE_ITEM, "slot": "weapon"})
	t.check(bool(r.get("ok", false)) and bool(r.get("success", false)) and int(r.get("level", 0)) == 1, "level 1 always succeeds")
	var up1 := float(EquipmentSystem.stats_of(sim, "a").damage)
	t.check(up1 > base, "tempering raises damage (%.2f -> %.2f)" % [base, up1])
	t.eq(AnvilUI.rows(p)[0]["level"], 1, "panel row shows the level")
	for i in 20: sim.submit("a", {"type": Ids.CMD_UPGRADE_ITEM, "slot": "weapon"})
	t.check(UpgradeSystem.level_of(p, "wooden_spear") <= UpgradeSystem.MAX_LEVEL, "level is capped")
	# levels belong to the item: swapping away and back keeps them; the other item starts at 0
	var lvl := UpgradeSystem.level_of(p, "wooden_spear")
	sim.submit("a", {"type": Ids.CMD_EQUIP, "item_id": "stone_spear", "slot": "weapon"})
	t.eq(UpgradeSystem.level_of(p, "stone_spear"), 0, "a fresh item is untempered")
	sim.submit("a", {"type": Ids.CMD_EQUIP, "item_id": "wooden_spear", "slot": "weapon"})
	t.eq(UpgradeSystem.level_of(p, "wooden_spear"), lvl, "tempering survives a swap")
	# an enchant is lost with the item it was applied to
	p["affixes"] = {"weapon": {"id": "fire", "power": 1.0}}
	var with_affix := float(EquipmentSystem.stats_of(sim, "a").damage)
	sim.submit("a", {"type": Ids.CMD_UNEQUIP, "slot": "weapon"})
	t.check(not (p.get("affixes", {}) as Dictionary).has("weapon"), "unequip drops the affix")
	t.check(float(EquipmentSystem.stats_of(sim, "a").damage) <= 2.0 + 0.001, "no phantom affix damage with an empty hand")
	t.check(with_affix > 2.0, "affix counted while equipped")
	# a max-level item cannot be tempered again
	p["upgrades"] = {"wooden_spear": UpgradeSystem.MAX_LEVEL}
	sim.submit("a", {"type": Ids.CMD_EQUIP, "item_id": "wooden_spear", "slot": "weapon"})
	t.eq(str(sim.submit("a", {"type": Ids.CMD_UPGRADE_ITEM, "slot": "weapon"}).get("error", "")), "max_level", "max level refused")

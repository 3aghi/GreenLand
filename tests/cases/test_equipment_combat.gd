extends RefCounted
## Equipment, creature damage, death and timed effects.

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "content loads for combat test")
	var sim := Simulation.new(data)
	sim.add_player("fighter", "Fighter")
	var player: Dictionary = sim.world.players["fighter"]
	player["inv"]["wooden_spear"] = 1
	var equipped := sim.submit("fighter", {"type": Ids.CMD_EQUIP, "item_id": "wooden_spear", "slot": "weapon"})
	t.check(bool(equipped.get("ok", false)), "weapon equips in matching slot")
	t.eq(str(player["equip"]["weapon"]), "wooden_spear", "equipment slot is set")
	var stats := EquipmentSystem.stats_of(sim, "fighter")
	t.eq(float(stats.damage), 9.0, "weapon damage includes base damage")
	var player_pos: Vector3 = player["pos"]
	var creature := {"id": "c_test", "type": "shadow_wolf", "pos": Vector3(1.5, player_pos.y, 0.0), "hp": 18.0, "max_hp": 18.0, "alive": true}
	sim.world.creatures["c_test"] = creature
	var first := sim.submit("fighter", {"type": Ids.CMD_ATTACK, "target_id": "c_test"})
	t.check(bool(first.get("ok", false)), "first attack succeeds")
	for i in 22: sim.step()
	var second := sim.submit("fighter", {"type": Ids.CMD_ATTACK, "target_id": "c_test"})
	t.check(bool(second.get("ok", false)), "attack succeeds after cooldown")
	t.check(not bool(creature["alive"]), "creature dies when health reaches zero")
	StatusEffectSystem.apply(sim, "fighter", "well_fed", 0.1)
	t.check(StatusEffectSystem.has(player, "well_fed"), "timed effect applies")
	for i in 2: sim.step()
	t.check(not StatusEffectSystem.has(player, "well_fed"), "timed effect expires")

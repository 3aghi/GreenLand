extends RefCounted
## Offline progress must survive a save/load cycle without losing typed world data.

func run(t: TestCtx) -> void:
	const SLOT := "test_offline_save_roundtrip"
	SaveSystem.delete_slot(SLOT)

	var world := WorldState.new()
	world.world_seed = 8675309
	world.tick = 2468
	world.day = 7
	world.hour = 19.5
	world.next_id = 42
	world.players["local"] = {
		"id": "local",
		"name": "Offline Adventurer",
		"pos": Vector3(12.5, 3.0, -44.25),
		"level": 17,
		"xp": 928,
		"inv": {"wood": 31, "stone": 12, "coin": 240},
		"skills": {"survival": 90, "combat": 45},
		"equip": {"weapon": "iron_sword"}
	}
	world.flags["generated_chunks"] = {"m1_generated_0_0": true}
	world.flags["maps_seeded"] = true
	var snapshot := world.to_dict().duplicate(true)

	var saved := SaveSystem.save_world(SLOT, snapshot)
	t.check(saved, "offline world snapshot writes to a local save slot")
	var loaded := SaveSystem.load_world(SLOT)
	t.check(not loaded.is_empty(), "saved snapshot can be loaded without a network")
	if not loaded.is_empty():
		var restored := WorldState.from_dict(loaded)
		t.eq(restored.world_seed, world.world_seed, "world seed survives save/load")
		t.eq(restored.tick, world.tick, "simulation tick survives save/load")
		t.eq(restored.day, world.day, "world day survives save/load")
		t.eq(restored.hour, world.hour, "world clock survives save/load")
		t.eq(restored.next_id, world.next_id, "entity ID sequence survives save/load")
		t.check(restored.players["local"]["pos"].is_equal_approx(Vector3(12.5, 3.0, -44.25)), "player position and Vector3 type survive save/load")
		t.eq(restored.players["local"]["inv"], world.players["local"]["inv"], "inventory and currencies survive save/load")
		t.eq(restored.players["local"]["skills"], world.players["local"]["skills"], "player progression survives save/load")
		t.eq(restored.players["local"]["equip"], world.players["local"]["equip"], "equipped items survive save/load")
		t.eq(restored.flags, world.flags, "world generation and feature flags survive save/load")
		t.eq(restored.to_dict(), snapshot, "complete world snapshot round-trips without data loss")

	SaveSystem.delete_slot(SLOT)
	t.check(not SaveSystem.has_slot(SLOT), "test save slot is removed after the round-trip")

extends RefCounted
## Offline persistence integration: write a real save slot, stop the session, reload it,
## and start a fresh SINGLE_PLAYER session from the persisted snapshot.

func run(t: TestCtx) -> void:
	var old_slot := Game.current_slot
	var slot := "quill_offline_roundtrip"
	Game.stop()
	SaveSystem.delete_slot(slot)
	Game.current_slot = slot

	Game.start_single_player("Quill Save Test")
	_pump_offline(12)
	t.eq(Game.mode, Game.Mode.SINGLE_PLAYER, "test session is offline single-player")
	t.check(Game.host != null and Game.client != null, "offline host and loopback client exist")
	if Game.host != null and Game.client != null:
		t.check(Game.host.transport is LoopbackTransport and Game.client.transport is LoopbackTransport,
			"offline single-player uses only the in-process loopback transport (no network dependency)")
	if Game.host == null or Game.client == null:
		Game.stop()
		Game.current_slot = old_slot
		return

	var sim: Simulation = Game.host.sim
	var pid := Game.client.player_id
	t.check(not pid.is_empty() and sim.world.players.has(pid), "offline player joined before save")
	if pid.is_empty() or not sim.world.players.has(pid):
		Game.stop()
		Game.current_slot = old_slot
		return

	sim.world.world_seed = 424242
	var player: Dictionary = sim.world.players[pid]
	player["online"] = false
	player["pos"] = Vector3(56012.5, 18.25, -8011.75)
	player["yaw"] = 1.125
	player["inv"] = {"wood": 17, "dragon_grass": 3}
	player["equip"] = {"tool": "stone_axe"}
	player["xp"] = 987
	var node_id := sim.spawn_node("oak_tree", Vector3(56016.0, 18.0, -8012.0))
	sim.world.flags["quill_offline_checkpoint"] = {"visited": true, "region": "far_island"}
	var expected_tick := sim.world.tick
	var expected_pos: Vector3 = player["pos"]

	t.check(SaveSystem.save_world(slot, sim.snapshot()), "SaveSystem writes an offline world slot")
	t.check(SaveSystem.has_slot(slot), "saved slot exists on disk")
	Game.stop()

	var restored := SaveSystem.load_world(slot)
	t.check(not restored.is_empty(), "saved snapshot reloads from disk")
	t.eq(int(restored.get("world_seed", 0)), 424242, "world seed survives disk round trip")
	t.eq(int(restored.get("tick", -1)), expected_tick, "simulation tick survives disk round trip")
	t.check(restored.get("nodes", {}).has(node_id), "spawned resource node survives disk round trip")
	var restored_players: Dictionary = restored.get("players", {})
	t.check(restored_players.has(pid), "original offline player survives disk round trip")
	if restored_players.has(pid):
		var saved_player: Dictionary = restored_players[pid]
		t.eq(saved_player.get("pos"), expected_pos, "Vector3 player position survives disk round trip")
		t.eq(int(saved_player.get("xp", 0)), 987, "player progression survives disk round trip")
		t.eq(saved_player.get("inv", {}).get("wood", 0), 17, "inventory survives disk round trip")
		t.eq(saved_player.get("equip", {}).get("tool", ""), "stone_axe", "equipment survives disk round trip")
	t.check(bool(restored.get("flags", {}).get("quill_offline_checkpoint", {}).get("visited", false)), "world flags survive disk round trip")

	# Start a fresh offline host from the actual disk-loaded snapshot, not an in-memory duplicate.
	Game.start_single_player("Quill Reload Test", restored)
	_pump_offline(12)
	t.eq(Game.mode, Game.Mode.SINGLE_PLAYER, "reloaded session remains offline single-player")
	t.check(Game.host != null and Game.host.sim.world.players.has(pid), "fresh offline session contains the saved player")
	if Game.host != null and Game.host.sim.world.players.has(pid):
		var live_saved: Dictionary = Game.host.sim.world.players[pid]
		t.eq(live_saved.get("pos"), expected_pos, "fresh session restores the far-world position")
		t.eq(live_saved.get("inv", {}).get("wood", 0), 17, "fresh session restores inventory")
		t.check(Game.host.sim.world.nodes.has(node_id), "fresh session restores the world resource node")
	Game.stop()
	SaveSystem.delete_slot(slot)
	Game.current_slot = old_slot

func _pump_offline(frames: int) -> void:
	for i in frames:
		if Game.host != null:
			Game.host.update(Simulation.TICK_DT)
		if Game.client != null:
			Game.client.transport.poll()

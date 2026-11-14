extends RefCounted
## Snapshot delta, spatial event filtering and chat moderation/rate-limit contracts.

func run(t: TestCtx) -> void:
	var previous := {"tick": 10, "hour": 8.0, "players": {"p1": {"pos": Vector3.ZERO, "hp": 100}}, "nodes": {"n1": {"hp": 3}}, "flags": {"weather": "clear"}}
	var current := {"tick": 11, "hour": 8.1, "players": {"p1": {"pos": Vector3(1, 0, 0), "hp": 95}, "p2": {"pos": Vector3(3, 0, 0)}}, "nodes": {}, "flags": {"weather": "rain"}}
	var encoded := SnapshotCodec.encode_delta(previous, current)
	var restored := SnapshotCodec.apply_delta(previous, encoded)
	t.eq(restored.tick, 11, "snapshot scalar delta applies")
	t.eq(restored.players["p1"].hp, 95, "snapshot entity update applies")
	t.check(restored.players.has("p2"), "snapshot entity addition applies")
	t.check(not restored.nodes.has("n1"), "snapshot entity deletion applies")
	var prediction := ClientPrediction.new()
	prediction.record(1, Vector3(1, 0, 0))
	prediction.record(2, Vector3(0, 0, 1))
	var corrected := prediction.reconcile(Vector3(5, 0, 0), 1)
	t.eq(corrected, Vector3(5, 0, 1), "prediction replays unacknowledged input")
	t.check(prediction.has_sequence(2), "unacknowledged input remains buffered")

	var data := GameData.new()
	t.check(data.load_all(), "content loads for network tests")
	var sim := Simulation.new(data)
	sim.add_player("near", "Near")
	sim.add_player("far", "Far")
	sim.world.players["far"]["pos"] = Vector3(200, 0, 0)
	var interest := InterestManager.new()
	var events := [{"type": Ids.EVT_PLAYER_MOVED, "player": "near", "pos": Vector3.ZERO}, {"type": Ids.EVT_PLAYER_MOVED, "player": "far", "pos": Vector3(200, 0, 0)}, {"type": Ids.EVT_CHAT, "player": "far", "text": "hello"}]
	var filtered := interest.filter_events(sim, "near", events)
	t.eq(filtered.size(), 2, "interest filter keeps nearby and global events")

	var chat := sim.submit("near", {"type": Ids.CMD_CHAT, "text": "Hello Green Land"})
	t.check(bool(chat.get("ok", false)), "valid chat message is accepted")
	var rate_limited := sim.submit("near", {"type": Ids.CMD_CHAT, "text": "Second message"})
	t.eq(str(rate_limited.get("error", "")), "chat_rate_limited", "chat is rate limited")

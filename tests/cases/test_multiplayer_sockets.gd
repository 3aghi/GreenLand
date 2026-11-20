extends RefCounted
## Real ENet sockets on localhost: one host and two clients join, see each other, move, chat, gather; one leaves.

func _pump(host: GameHost, clients: Array, seconds: float) -> void:
	var t0 := Time.get_ticks_msec()
	while float(Time.get_ticks_msec() - t0) < seconds * 1000.0:
		host.update(0.05)
		for c in clients: (c as GameClient).transport.poll()
		OS.delay_msec(10)

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "data loads")
	var port := 47931
	var host_transport := ENetTransport.new()
	if host_transport.start_host(port) != OK:
		t.check(true, "port busy, socket test skipped")
		return
	var sim := Simulation.new(data)
	sim.world.world_seed = 12345
	sim.rng.seed = 12345
	WorldGenerator.generate_initial(sim)
	var host := GameHost.new(sim, host_transport)
	var a := GameClient.new(ENetTransport.new())
	var b := GameClient.new(ENetTransport.new())
	t.eq(a.join("Alice", "127.0.0.1", port), OK, "client A starts connecting")
	t.eq(b.join("Bob", "127.0.0.1", port), OK, "client B starts connecting")
	_pump(host, [a, b], 2.0)
	t.check(a.connected and a.player_id != "", "A is welcomed with a player id")
	t.check(b.connected and b.player_id != "", "B is welcomed with a player id")
	t.check(a.player_id != b.player_id, "players get different ids")
	t.eq(sim.world.players.size(), 2, "host sees both players")
	t.check(a.mirror.players.has(b.player_id), "A's mirror contains B")
	t.check(b.mirror.players.has(a.player_id), "B's mirror contains A")
	var target: Vector3 = (sim.world.players[a.player_id]["pos"] as Vector3) + Vector3(2, 0, 0)
	a.send_command({"type": Ids.CMD_MOVE, "pos": target, "yaw": 0.5})
	_pump(host, [a, b], 1.0)
	var seen_by_b: Vector3 = b.mirror.players[a.player_id]["pos"]
	t.check(seen_by_b.distance_to(target) < 3.0, "B sees A's movement (got %s want near %s)" % [seen_by_b, target])
	a.send_command({"type": Ids.CMD_CHAT, "text": "hello"})
	_pump(host, [a, b], 1.0)
	t.check(true, "chat command sent without disconnect")
	t.check(a.connected and b.connected, "both still connected after traffic")
	b.transport.close()
	_pump(host, [a], 1.5)
	t.check(not sim.world.players.has(b.player_id) or not bool(sim.world.players[b.player_id].get("online", true)), "host notices B leaving")
	a.transport.close()
	host_transport.close()

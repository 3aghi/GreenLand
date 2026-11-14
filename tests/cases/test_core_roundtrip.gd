extends RefCounted
## Template test. Copy this file for every new system: tests/cases/test_<system>.gd
## Covers: data load, handshake, command -> event -> mirror, gather loot, snapshot round trip.

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "game data loads: " + str(data.errors))

	var sim := Simulation.new(data)
	var pair := LoopbackTransport.create_pair()
	var host := GameHost.new(sim, pair[0])
	var client := GameClient.new(pair[1])
	pair[0].start_host(0)
	client.join("Tester", "", 0)
	_pump(host, client, 10)

	t.check(client.player_id != "", "client was welcomed")
	var pid := client.player_id
	t.check(sim.world.players.has(pid), "host created the player")

	sim.world.players[pid]["inv"]["stone_axe"] = 1
	var equip_result := sim.submit(pid, {"type": Ids.CMD_EQUIP, "item_id": "stone_axe", "slot": "tool"})
	t.check(bool(equip_result.get("ok", false)), "stone axe can be equipped")
	var nid := sim.spawn_node("oak_tree", Vector3(1, 0, 1))
	t.check(nid != "", "spawn_node returned an id")
	_pump(host, client, 4)
	t.check(client.mirror.nodes.has(nid), "node spawn reached the client mirror")

	var far_nid := sim.spawn_node("boulder", Vector3(50, 0, 50))
	_pump(host, client, 2)
	var rejected_errors: Array = []
	client.rejected.connect(func(_seq: int, err: String) -> void: rejected_errors.append(err))
	client.send_command({"type": Ids.CMD_GATHER, "node_id": far_nid})
	_pump(host, client, 4)
	t.check(rejected_errors.has("too_far"), "gathering a far node is rejected")

	for i in 4:
		client.send_command({"type": Ids.CMD_GATHER, "node_id": nid})
		_pump(host, client, 2)
	t.check(InventoryOps.count(sim.world.players[pid]["inv"], "wood") > 0, "host inventory got wood")
	t.check(not sim.world.nodes[nid]["alive"], "node is depleted")
	t.check(InventoryOps.count(client.mirror.players[pid]["inv"], "wood") > 0, "client mirror inventory got wood")

	var snap := sim.snapshot()
	var back = str_to_var(var_to_str(snap))
	t.check(typeof(back) == TYPE_DICTIONARY, "snapshot survives var_to_str round trip")
	var restored := WorldState.from_dict(back)
	t.eq(restored.tick, sim.world.tick, "restored tick matches")
	t.check(restored.nodes.has(nid), "restored world has the node")

func _pump(host: GameHost, client: GameClient, n: int) -> void:
	for i in n:
		host.update(Simulation.TICK_DT)
		client.transport.poll()

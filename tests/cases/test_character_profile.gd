extends RefCounted

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "character profile test data loads")
	var sim := Simulation.new(data)
	var pair := LoopbackTransport.create_pair()
	var host := GameHost.new(sim, pair[0])
	var client := GameClient.new(pair[1])
	pair[0].start_host(0)
	client.join("Ava", "", 0, "", "female", "desert_explorer")
	for i in 8:
		host.update(Simulation.TICK_DT)
		client.transport.poll()
	var pid := client.player_id
	t.check(pid != "", "female character handshake completes")
	t.eq(str(sim.world.players[pid].get("gender", "")), "female", "server stores selected gender")
	t.eq(str(client.mirror.players[pid].get("outfit", "")), "desert_explorer", "selected outfit reaches client snapshot")

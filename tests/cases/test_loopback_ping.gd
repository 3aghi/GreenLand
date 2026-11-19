# STATUS: DONE
extends RefCounted
## Offline (loopback) ping must show real loopback latency, not frame time + simulation cost.

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "game data loads")
	var sim := Simulation.new(data)
	var pair := LoopbackTransport.create_pair()
	var host := GameHost.new(sim, pair[0])
	var client := GameClient.new(pair[1])
	pair[0].start_host(0)
	client.join("Pinger", "", 0)
	for i in 10: NetPump.frame(host, client, 0.05)
	t.check(client.connected, "client connected")
	# make every simulation step artificially slow: the old pipeline folded this into the ping
	var worst := 0.0
	var samples := 0
	for i in 6:
		client._ping_timer = 2.0                                  # force a ping this frame
		var t0 := Time.get_ticks_msec()
		client.net_stats.ping_ms = -1.0
		NetPump.frame(host, client, 0.05)
		OS.delay_msec(120)                                        # a "slow frame" after the exchange
		if client.net_stats.ping_ms >= 0.0:
			samples += 1
			worst = maxf(worst, client.net_stats.ping_ms)
	t.eq(samples, 6, "a ping answer arrives within the same frame every time")
	t.check(worst < 100.0, "loopback ping is real loopback latency (%s ms)" % str(worst))

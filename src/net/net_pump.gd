# STATUS: DONE
# PHASE: 4
# DEPENDS: src/net/game_host.gd, src/net/game_client.gd, src/net/loopback_transport.gd
# SPEC: One frame of host+client message pumping. For an in-process (loopback) pair the client's ping is answered
#   in the SAME frame, before the heavy simulation step, so the measured RTT is the real loopback latency (~0 ms)
#   and not "one frame + sim.advance cost" (which showed up as a bogus 500 ms ping on slow devices / headless renders).
class_name NetPump
extends RefCounted

static func frame(host: GameHost, client: GameClient, delta: float) -> void:
	if client != null:
		client.update_net_stats(delta)               # may send a ping
		if host != null and client.transport is LoopbackTransport:
			host.transport.poll()                    # host sees the ping now ...
			client.transport.poll()                  # ... and the client gets the pong in this same frame
	if host != null:
		host.update(delta)
	if client != null:
		client.transport.poll()

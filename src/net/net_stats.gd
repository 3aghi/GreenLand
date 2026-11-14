# STATUS: DONE
# PHASE: 4
# DEPENDS:
# SPEC: Tracks RTT, packet/byte counts, rejection count and approximate loss for the HUD.
class_name NetStats
extends RefCounted

var ping_ms := -1.0
var bytes_sent := 0
var bytes_received := 0
var packets_sent := 0
var packets_received := 0
var packets_rejected := 0
var _ping_started: Dictionary = {}

func record_sent(byte_count: int) -> void:
	bytes_sent += maxi(0, byte_count)
	packets_sent += 1

func record_received(byte_count: int) -> void:
	bytes_received += maxi(0, byte_count)
	packets_received += 1

func record_rejected() -> void:
	packets_rejected += 1

func begin_ping(timestamp: int) -> void:
	_ping_started[timestamp] = Time.get_ticks_msec()

func finish_ping(timestamp: int) -> void:
	if not _ping_started.has(timestamp): return
	ping_ms = float(Time.get_ticks_msec() - int(_ping_started[timestamp]))
	_ping_started.erase(timestamp)

func packet_loss_percent() -> float:
	if packets_sent <= 0: return 0.0
	return clampf(float(packets_rejected) / float(packets_sent) * 100.0, 0.0, 100.0)

func reset_counters() -> void:
	bytes_sent = 0
	bytes_received = 0
	packets_sent = 0
	packets_received = 0
	packets_rejected = 0

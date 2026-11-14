# STATUS: DONE
# PHASE: 4
# DEPENDS: client/player_controller.gd
# SPEC: Sequence-based local movement reconciliation with replay of unacknowledged deltas.
class_name ClientPrediction
extends RefCounted

var pending: Array[Dictionary] = []
var max_pending := 120

func record(seq: int, delta: Vector3) -> void:
	pending.append({"seq": seq, "delta": delta})
	while pending.size() > max_pending: pending.pop_front()

func reconcile(authoritative: Vector3, acknowledged_seq: int) -> Vector3:
	var remaining: Array[Dictionary] = []
	var predicted := authoritative
	for input in pending:
		if int(input.seq) <= acknowledged_seq: continue
		remaining.append(input)
		predicted += input.delta
	pending = remaining
	return predicted

func has_sequence(seq: int) -> bool:
	for input in pending:
		if int(input.seq) == seq: return true
	return false

func reject(seq: int) -> void:
	for i in range(pending.size() - 1, -1, -1):
		if int(pending[i].seq) == seq: pending.remove_at(i)

func reset() -> void:
	pending.clear()

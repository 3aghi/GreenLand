# STATUS: DONE
# PHASE: 0
# DEPENDS:
# SPEC: The complete authoritative game state as plain data (Dictionaries, ints, floats, Vector3,
#   Strings). No Nodes, no signals, no references to anything outside this file. All ids are
#   Strings such as "n_12" or "p_2". to_dict()/from_dict() produce and consume snapshots that
#   survive var_to_str, var_to_bytes and network transfer unchanged.
class_name WorldState
extends RefCounted

const FORMAT_VERSION := 1

var world_seed: int = 0
var tick: int = 0
var day: int = 1
var hour: float = 8.0
var next_id: int = 1
var players: Dictionary = {}     # player_id -> player dict (see Simulation.add_player)
var nodes: Dictionary = {}       # node_id -> resource node dict (see Simulation.spawn_node)
var creatures: Dictionary = {}   # creature_id -> dict (phase 2)
var structures: Dictionary = {}  # structure_id -> dict (phase 1)
var flags: Dictionary = {}       # misc world flags, per-feature keys

func new_id(prefix: String) -> String:
	var id := "%s_%d" % [prefix, next_id]
	next_id += 1
	return id

func to_dict() -> Dictionary:
	return {
		"version": FORMAT_VERSION,
		"world_seed": world_seed,
		"tick": tick,
		"day": day,
		"hour": hour,
		"next_id": next_id,
		"players": players,
		"nodes": nodes,
		"creatures": creatures,
		"structures": structures,
		"flags": flags,
	}

static func from_dict(d: Dictionary) -> WorldState:
	var w := WorldState.new()
	w.world_seed = int(d.get("world_seed", 0))
	w.tick = int(d.get("tick", 0))
	w.day = int(d.get("day", 1))
	w.hour = float(d.get("hour", 8.0))
	w.next_id = int(d.get("next_id", 1))
	w.players = d.get("players", {})
	w.nodes = d.get("nodes", {})
	w.creatures = d.get("creatures", {})
	w.structures = d.get("structures", {})
	w.flags = d.get("flags", {})
	return w

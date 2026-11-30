# STATUS: DONE
# PHASE: 1
# DEPENDS: sim/rules.gd, net/game_client.gd
# SPEC: Picks the best interactable target (node, creature, structure, water) in front of the local
#   player using the same reach constants as the server (Rules). Publishes
#   EventBus.target_changed so the action button shows the right icon and label.
# API:
#   var client: GameClient ; var terrain_height: Callable   # (x, z) -> float, optional, enables water targets
#   var current: Dictionary                                 # last published target, {} when none
#   static func pick(mirror: WorldState, pid: String, data: GameData = null, terrain_fn: Callable = Callable()) -> Dictionary
# TARGET DICT: {"kind": "node"|"creature"|"structure"|"water", "id": String, "type": String,
#   "action": "gather"|"attack"|"interact"|"drink", "name_key": String, "dist": float}
#   The id is "" for water. UI maps action -> icon (ui.gather, ui.attack, ...). The finder never sends commands.
# NOTES: Distances are flat (X/Z), like the server. A target must be roughly in front of the player;
#   closer and more centred targets win. EventBus.target_changed is emitted only when the choice changes.
class_name InteractionFinder
extends Node

const THINK_INTERVAL := 0.1
const WATER_PROBE := 1.5

var client: GameClient = null
var terrain_height: Callable = Callable()
var current: Dictionary = {}

var _timer: float = 0.0

func _process(delta: float) -> void:
	if client == null or not client.connected:
		return
	_timer += delta
	if _timer < THINK_INTERVAL:
		return
	_timer = 0.0
	var game := get_node_or_null("/root/Game")
	var game_data: GameData = null
	if game != null:
		game_data = game.data
	var found := pick(client.mirror, client.player_id, game_data, terrain_height)
	if not _same(found, current):
		current = found
		var bus := get_node_or_null("/root/EventBus")
		if bus != null:
			bus.target_changed.emit(current)

static func _same(a: Dictionary, b: Dictionary) -> bool:
	return str(a.get("kind", "")) == str(b.get("kind", "")) and str(a.get("id", "")) == str(b.get("id", ""))

static func pick(mirror: WorldState, pid: String, data: GameData = null, terrain_fn: Callable = Callable()) -> Dictionary:
	var me: Dictionary = mirror.players.get(pid, {})
	if me.is_empty():
		return {}
	var pos: Vector3 = me["pos"]
	var yaw: float = float(me.get("yaw", 0.0))
	var fwd3 := Basis(Vector3.UP, yaw) * Vector3(0, 0, -1)
	var fwd := Vector2(fwd3.x, fwd3.z)
	var best: Dictionary = {}
	var best_score := INF

	for nid in mirror.nodes:
		var n: Dictionary = mirror.nodes[nid]
		if not bool(n.get("alive", true)):
			continue
		var npos3: Vector3 = n["pos"]
		if npos3.y < -0.5 and absf(npos3.y - pos.y) > Rules.GATHER_REACH_V: continue      # seabed node out of vertical reach
		var s := _score(pos, fwd, npos3, Rules.GATHER_REACH)
		if s < best_score:
			best_score = s
			best = _entry("node", str(nid), str(n.get("type", "")), "gather", "resource_nodes", data, pos, n["pos"] as Vector3)

	for cid in mirror.creatures:
		var c: Dictionary = mirror.creatures[cid]
		if not bool(c.get("alive", true)):
			continue
		var s2 := _score(pos, fwd, c["pos"] as Vector3, Rules.ATTACK_REACH)
		if s2 < best_score:
			best_score = s2
			var act := "attack"
			if bool(c.get("stunned", false)) and not bool(c.get("tamed", false)) and bool(data.get_def("creatures", str(c.get("type", ""))).get("tameable", false)): act = "feed"
			best = _entry("creature", str(cid), str(c.get("type", "")), act, "creatures", data, pos, c["pos"] as Vector3)

	if bool(me.get("pvp", false)):
		for other_id in mirror.players:
			if str(other_id) == pid: continue
			var other: Dictionary = mirror.players[other_id]
			if not bool(other.get("pvp", false)) or not bool(other.get("online", true)): continue
			var sp := _score(pos, fwd, other["pos"] as Vector3, Rules.ATTACK_REACH)
			if sp < best_score:
				best_score = sp
				best = {"kind": "player", "id": str(other_id), "type": "player", "action": "attack_player", "name_key": "", "dist": Vector2((other["pos"] as Vector3).x - pos.x, (other["pos"] as Vector3).z - pos.z).length()}

	for kind_key in ["loot_piles", "death_bags"]:
		var holders: Dictionary = mirror.flags.get(kind_key, {})
		for lid in holders:
			var lp: Dictionary = holders[lid]
			if int(lp.get("map_id", 1)) != int(me.get("map_id", 1)): continue
			var sl := _score(pos, fwd, lp["pos"] as Vector3, Rules.INTERACT_REACH)
			if sl < best_score:
				best_score = sl
				best = {"kind": "loot", "id": str(lid), "type": "bag" if kind_key == "death_bags" else "pile", "action": "loot",
					"name_key": "ui.death_bag" if kind_key == "death_bags" else "ui.loot_pile", "dist": Vector2((lp["pos"] as Vector3).x - pos.x, (lp["pos"] as Vector3).z - pos.z).length()}

	for sid in mirror.structures:
		var st: Dictionary = mirror.structures[sid]
		var s3 := _score(pos, fwd, st["pos"] as Vector3, Rules.INTERACT_REACH + float(VesselDeck.def_of(data, st).get("radius", 0.0)))
		if s3 < best_score:
			best_score = s3
			best = _entry("structure", str(sid), str(st.get("type", "")), "interact", "buildings", data, pos, st["pos"] as Vector3)

	if best.is_empty() and terrain_fn.is_valid():
		var probe := pos + fwd3 * WATER_PROBE
		if float(terrain_fn.call(probe.x, probe.z)) < Rules.WATER_LEVEL:
			best = {"kind": "water", "id": "", "type": "water", "action": "drink", "name_key": "ui.water", "dist": WATER_PROBE}
	return best

## Lower is better; INF when out of reach or behind the player.
static func _score(pos: Vector3, fwd: Vector2, target: Vector3, reach: float) -> float:
	var delta := Vector2(target.x - pos.x, target.z - pos.z)
	var dist := delta.length()
	if dist > reach:
		return INF
	if dist < 0.0001:
		return 0.0
	var facing := fwd.dot(delta / dist)
	if facing < -0.2 and dist > 1.2:
		return INF
	return dist + (1.0 - facing) * 2.0

static func _entry(kind: String, id: String, type_id: String, action: String, table: String, data: GameData, pos: Vector3, tpos: Vector3) -> Dictionary:
	var name_key := ""
	if data != null:
		name_key = str(data.get_def(table, type_id).get("name_key", ""))
	return {
		"kind": kind, "id": id, "type": type_id, "action": action,
		"name_key": name_key,
		"dist": Vector2(tpos.x - pos.x, tpos.z - pos.z).length(),
	}

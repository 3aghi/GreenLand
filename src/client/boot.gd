# STATUS: DONE
# PHASE: 0
# DEPENDS: src/core/game.gd
# SPEC: Phase-0 smoke test scene. Starts a single-player session, spawns three resource nodes,
#   gathers them automatically through the real Command -> Simulation -> Event -> mirror pipeline
#   and shows "SELF-TEST PASSED" on screen. If a phone shows that line, the foundation works
#   on-device. Once AppFlow (src/client/app_flow.gd) exists, scenes/main.tscn should point to it
#   and this file stays as the debug entry (run with scenes/smoke_test.tscn).
extends Node

var _label: Label
var _lines: Array = []
var _timer: float = 0.0
var _started: bool = false
var _finished: bool = false
var _welcomed_pid: String = ""
var _nodes_spawned: bool = false

func _ready() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_label = Label.new()
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.add_theme_font_size_override("font_size", 22)
	layer.add_child(_label)
	_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_log("Green Land - phase 0 smoke test")
	Game.start_single_player("Tester")
	Game.client.welcomed.connect(_on_welcomed)
	Game.client.event_received.connect(_on_event)
	Game.client.rejected.connect(_on_rejected)

func _on_welcomed(pid: String) -> void:
	_log("welcomed as " + pid)
	var sim := Game.host.sim
	_welcomed_pid = pid
	_started = true

func _on_event(ev: Dictionary) -> void:
	var t := str(ev.get("type", ""))
	if t == Ids.EVT_NODE_DEPLETED or t == Ids.EVT_INVENTORY or t == Ids.EVT_NODE_SPAWNED:
		_log(t)

func _on_rejected(_seq: int, error: String) -> void:
	_log("rejected: " + error)

func _process(delta: float) -> void:
	if not _started or _finished:
		return
	_timer += delta
	if _timer < 0.4:
		return
	# The world is no longer centred on the origin and the player is moved onto the island shortly after
	# joining, so the test nodes are placed next to the player's real position on the first tick after that.
	if not _nodes_spawned:
		_nodes_spawned = true
		var sim := Game.host.sim
		var base: Vector3 = sim.world.players[_welcomed_pid].get("pos", Vector3.ZERO)
		sim.spawn_node("oak_tree", base + Vector3(1, 0, 1))
		sim.spawn_node("boulder", base + Vector3(-1, 0, 1))
		sim.spawn_node("berry_bush", base + Vector3(0, 0, -2))
		return
	_timer = 0.0
	# The island already holds many resource nodes; gather the nearest live one (the three we placed beside the player).
	var target := ""
	var best := 6.0
	var mypos: Vector3 = Game.client.mirror.players.get(Game.local_player_id(), {}).get("pos", Vector3.ZERO)
	for nid in Game.client.mirror.nodes:
		var node: Dictionary = Game.client.mirror.nodes[nid]
		if not node["alive"]: continue
		var np: Vector3 = node["pos"]
		var d := Vector2(np.x - mypos.x, np.z - mypos.z).length()
		if d < best:
			best = d
			target = str(nid)
	if target != "":
		# boulders need a pickaxe; trees are chopped by hand and berries picked bare-handed
		var ntype := str(Game.client.mirror.nodes[target].get("type", ""))
		Game.host.sim.world.players[_welcomed_pid]["equip"] = {"tool": "stone_pickaxe"} if ntype == "boulder" else {}
		Game.client.send_command({"type": Ids.CMD_GATHER, "node_id": target})
		return
	_finished = true
	var me: Dictionary = Game.client.mirror.players.get(Game.local_player_id(), {})
	var inv: Dictionary = me.get("inv", {})
	var passed := InventoryOps.count(inv, "wood") > 0 and InventoryOps.count(inv, "stone") > 0 and InventoryOps.count(inv, "berry") > 0
	_log("inventory: " + str(inv))
	_log("SELF-TEST PASSED" if passed else "SELF-TEST FAILED")
	_log("save: " + ("ok" if Game.save_current() else "failed"))

func _log(text: String) -> void:
	print(text)
	_lines.append(text)
	if _lines.size() > 24:
		_lines.pop_front()
	if _label != null:
		_label.text = "\n".join(_lines)

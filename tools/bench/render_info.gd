extends Node
## Rendering statistics probe: objects, draw calls, primitives and node counts after the world has streamed in.
##   xvfb-run -a godot --path . res://tools/bench/render_info.tscn -- 10 [x,z]
var _flow: AppFlow
var _t := 0.0
var _secs := 10.0

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: _secs = float(args[0])
	SettingsStore.set_value("character", "gender", "female")
	if args.size() > 1: SettingsStore.set_value("graphics", "quality", args[1])
	_flow = AppFlow.new()
	add_child(_flow)
	await get_tree().process_frame
	_flow._start_new_game("Bench")

func _count(n: Node, acc: Dictionary) -> void:
	acc[n.get_class()] = int(acc.get(n.get_class(), 0)) + 1
	for c in n.get_children(): _count(c, acc)

func _process(delta: float) -> void:
	_t += delta
	if _t < _secs: return
	var vp := get_viewport().get_viewport_rid()
	var acc := {}
	_count(get_tree().root, acc)
	var top := []
	for k in acc: top.append([int(acc[k]), k])
	top.sort_custom(func(a, b): return a[0] > b[0])
	print("RENDERINFO objects=%d draw_calls=%d primitives=%d nodes=%d" % [
		RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_OBJECTS_IN_FRAME),
		RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
		RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME),
		get_tree().get_node_count()])
	var by := {}
	_by_owner(get_tree().root, by, 0)
	var rows := []
	for k in by: rows.append([int(by[k]), k])
	rows.sort_custom(func(a, b): return a[0] > b[0])
	print("RENDERINFO meshes by owner: ", rows.slice(0, 14))
	var cr := _flow.world_view._creatures if _flow.get("world_view") != null else {}
	var alive := 0
	var near := 0
	var pp: Vector3 = Vector3.ZERO
	for pid in _flow.world_view.client.mirror.players: pp = _flow.world_view.client.mirror.players[pid].pos
	for cid in _flow.world_view.client.mirror.creatures:
		var c: Dictionary = _flow.world_view.client.mirror.creatures[cid]
		if bool(c.get("alive", true)): alive += 1
		if (Vector3(c.pos) - pp).length() < 60.0: near += 1
	print("RENDERINFO creature views=%d mirror=%d alive=%d within60m=%d" % [cr.size(), _flow.world_view.client.mirror.creatures.size(), alive, near])
	var rigs := {}
	_rigs(get_tree().root, rigs)
	print("RENDERINFO rigs: ", rigs)
	print("RENDERINFO top classes: ", top.slice(0, 8))
	get_tree().quit()

func _by_owner(n: Node, acc: Dictionary, depth: int) -> void:
	if n is MeshInstance3D:
		var o: Node = n
		var key := ""
		while o != null and o != get_tree().root:
			if o.get_parent() != null and o.get_parent().get_class() == "Node3D" and o.get_parent().name.length() > 0:
				key = String(o.get_parent().name)
			o = o.get_parent()
		var par := n.get_parent()
		acc[str(par.name).rstrip("0123456789") + "<" + str(par.get_parent().name if par.get_parent() else "")] = int(acc.get(str(par.name).rstrip("0123456789") + "<" + str(par.get_parent().name if par.get_parent() else ""), 0)) + 1
	for c in n.get_children(): _by_owner(c, acc, depth + 1)

func _rigs(n: Node, acc: Dictionary) -> void:
	if n.name == "rig":
		var k := str(n.get_parent().get_parent().name) + "/" + str(n.get_parent().name) + (" vis" if (n as Node3D).is_visible_in_tree() else " hidden")
		acc[k] = int(acc.get(k, 0)) + 1
	for c in n.get_children(): _rigs(c, acc)

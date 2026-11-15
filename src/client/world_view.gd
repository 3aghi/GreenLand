# STATUS: DONE
# PHASE: 1
# DEPENDS: net/game_client.gd, client/asset_catalog.gd
# SPEC: Root of the 3D presentation. Mirrors authoritative entities without gameplay rules.
# API: func bind(client: GameClient) -> void
class_name WorldView
extends Node3D

var client: GameClient
var players_root: Node3D
var nodes_root: Node3D
var creatures_root: Node3D
var structures_root: Node3D
var npcs_root: Node3D
var _players: Dictionary = {}
var _nodes: Dictionary = {}
var _creatures: Dictionary = {}
var _structures: Dictionary = {}
var _npcs: Dictionary = {}
const LOD_UPDATE_INTERVAL := 0.2
var _lod_elapsed := 0.0
var _graphics_quality := "medium"

func set_graphics_quality(level: String) -> void:
	_graphics_quality = GraphicsQuality.normalise(level)
	_update_distance_lod()

func _process(delta: float) -> void:
	_lod_elapsed += delta
	if _lod_elapsed < LOD_UPDATE_INTERVAL:
		return
	_lod_elapsed = 0.0
	_update_distance_lod()

func _update_distance_lod() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var camera_position := camera.global_position
	var local_id := client.player_id if client != null else ""
	_update_lod_collection(_players, camera_position, local_id, true)
	_update_lod_collection(_nodes, camera_position, local_id)
	_update_lod_collection(_creatures, camera_position, local_id)
	_update_lod_collection(_structures, camera_position, local_id)
	_update_lod_collection(_npcs, camera_position, local_id)

func _update_lod_collection(collection: Dictionary, camera_position: Vector3, local_id: String, skip_local: bool = false) -> void:
	for key in collection.keys():
		var view := collection.get(key) as Node3D
		if not is_instance_valid(view):
			continue
		var force_3d := skip_local and str(key) == local_id
		var distance := camera_position.distance_to(view.global_position)
		WorldLod.update(view, distance, _graphics_quality, force_3d, camera_position)

func _ready() -> void:
	_ensure_roots()
	EventBus.target_changed.connect(_on_target_for_held)
	EventBus.hud_action.connect(_on_hud_action_for_held)

func _ensure_roots() -> void:
	if players_root == null: players_root = _make_root("Players")
	if nodes_root == null: nodes_root = _make_root("ResourceNodes")
	if creatures_root == null: creatures_root = _make_root("Creatures")
	if structures_root == null: structures_root = _make_root("Structures")
	if npcs_root == null: npcs_root = _make_root("NPCs")

func bind(p_client: GameClient) -> void:
	_ensure_roots()
	if client != null and client.event_received.is_connected(_on_event):
		client.event_received.disconnect(_on_event)
	client = p_client
	if client == null:
		_clear_views()
		return
	if not client.event_received.is_connected(_on_event):
		client.event_received.connect(_on_event)
	_sync_snapshot()

func _make_root(root_name: String) -> Node3D:
	var root := Node3D.new()
	root.name = root_name
	add_child(root)
	return root

func _sync_snapshot() -> void:
	_clear_views()
	for pid in client.mirror.players:
		if bool(client.mirror.players[pid].get("online", true)):
			_add_player(str(pid), client.mirror.players[pid])
	for nid in client.mirror.nodes:
		_add_node(str(nid), client.mirror.nodes[nid])
	for cid in client.mirror.creatures:
		_add_creature(str(cid), client.mirror.creatures[cid])
	for sid in client.mirror.structures:
		_add_structure(str(sid), client.mirror.structures[sid])
	var npcs: Dictionary = client.mirror.flags.get("npcs", {})
	for npc_id in npcs: _add_npc(str(npc_id), npcs[npc_id])

func _on_event(ev: Dictionary) -> void:
	match str(ev.get("type", "")):
		Ids.EVT_PLAYER_JOINED:
			_add_player(str(ev.player.id), ev.player)
		Ids.EVT_PLAYER_LEFT:
			var left := _players.get(str(ev.player)) as PlayerView
			if is_instance_valid(left): left.queue_free()
			_players.erase(str(ev.player))
		Ids.EVT_PLAYER_MOVED, Ids.EVT_PLAYER_TELEPORT:
			var view := _players.get(str(ev.player)) as PlayerView
			if is_instance_valid(view): view.set_remote_target(ev.pos, float(ev.get("yaw", 0.0)))
		Ids.EVT_NODE_SPAWNED:
			_add_node(str(ev.node.id), ev.node)
		Ids.EVT_NODE_DAMAGED:
			var nv := _nodes.get(str(ev.node)) as Node3D
			if nv != null and nv.has_method("hit"): nv.hit(str(ev.node))
		Ids.EVT_NODE_DEPLETED:
			var nd := _nodes.get(str(ev.node)) as Node3D
			if nd != null and nd.has_method("deplete"): nd.deplete(str(ev.node))
		Ids.EVT_NODE_RESPAWNED:
			var nr := _nodes.get(str(ev.node)) as Node3D
			if nr != null and nr.has_method("respawn"): nr.respawn(str(ev.node))
		Ids.EVT_STRUCTURE_PLACED:
			_add_structure(str(ev.structure.id), ev.structure)
		Ids.EVT_EQUIPMENT:
			var eq_view := _players.get(str(ev.player)) as PlayerView
			if is_instance_valid(eq_view): eq_view.set_equipment(ev.get("equip", {}), Game.data)
		Ids.EVT_PLAYER_STATE:
			var st_view := _players.get(str(ev.player)) as PlayerView
			if is_instance_valid(st_view):
				var fields: Dictionary = ev.get("fields", {})
				var pdata: Dictionary = client.mirror.players.get(str(ev.player), {})
				var safe := bool(fields.get("in_safe_zone", pdata.get("in_safe_zone", false)))
				var pvp_on := bool(fields.get("pvp", pdata.get("pvp", false)))
				st_view.set_name_style(safe, pvp_on)
			if str(ev.player) == client.player_id and (ev.get("fields", {}) as Dictionary).has("map_id"):
				_sync_snapshot()
		Ids.EVT_STRUCTURE_UPDATED:
			_remove_view(_structures, str(ev.structure.id))
			_add_structure(str(ev.structure.id), ev.structure)
		Ids.EVT_STRUCTURE_REMOVED:
			_remove_view(_structures, str(ev.structure))
		Ids.EVT_CREATURE_SPAWNED:
			_add_creature(str(ev.creature.id), ev.creature)
		Ids.EVT_CREATURE_MOVED:
			var cv := _creatures.get(str(ev.creature)) as CreatureView
			if is_instance_valid(cv): cv.set_target(ev.pos)
		Ids.EVT_CREATURE_DAMAGED:
			var hurt := _creatures.get(str(ev.creature)) as CreatureView
			if is_instance_valid(hurt):
				hurt.set_health(float(ev.hp), float(client.mirror.creatures[str(ev.creature)].get("max_hp", 1)))
				hurt.hit()
				hurt.show_damage(float(ev.get("damage", 0)), bool(ev.get("crit", false)))
		Ids.EVT_CREATURE_DIED:
			var defeated := _creatures.get(str(ev.creature)) as CreatureView
			if is_instance_valid(defeated): defeated.visible = false
		Ids.EVT_CREATURE_STATE:
			var state_view := _creatures.get(str(ev.creature)) as CreatureView
			if is_instance_valid(state_view): state_view.set_tame_state(bool(ev.stunned), float(ev.tame_progress))
		Ids.EVT_CREATURE_TAMED:
			var pet_view := _creatures.get(str(ev.creature)) as CreatureView
			if is_instance_valid(pet_view): pet_view.set_tamed(true)

func _add_player(pid: String, data: Dictionary) -> void:
	if not bool(data.get("online", true)) or _players.has(pid): return
	var view := PlayerView.new()
	# style applied after setup below
	view.setup(pid, str(data.get("name", pid)), str(data.get("gender", "male")), str(data.get("outfit", "starter")))
	players_root.add_child(view)
	view.position = data.get("pos", Vector3.ZERO)
	view.rotation.y = float(data.get("yaw", 0.0))
	_players[pid] = view
	view.set_equipment(data.get("equip", {}), Game.data)
	view.set_name_style(bool(data.get("in_safe_zone", false)), bool(data.get("pvp", false)))
	WorldLod.attach(view, "player", pid, 2.2)

func _local_map_id() -> int:
	if client == null: return 1
	return int(client.mirror.players.get(client.player_id, {}).get("map_id", 1))

func _visible_on_map(data: Dictionary) -> bool:
	var mid := int(data.get("map_id", 1))
	if mid == 0: return true  # global hub portals
	return mid == _local_map_id()

func _add_node(nid: String, data: Dictionary) -> void:
	if not _visible_on_map(data): return
	if _nodes.has(nid): return
	var view := ResourceNodeView.new()
	nodes_root.add_child(view)
	view.add_node(nid, str(data.get("type", "")), data.get("pos", Vector3.ZERO))
	_nodes[nid] = view

func _add_creature(cid: String, data: Dictionary) -> void:
	if not _visible_on_map(data): return
	if _creatures.has(cid):
		var existing := _creatures[cid] as CreatureView
		if is_instance_valid(existing):
			existing.visible = bool(data.get("alive", true)) and (data.get("expedition", {}) as Dictionary).is_empty()
			existing.set_tamed(bool(data.get("tamed", false)))
		return
	var view := CreatureView.new()
	creatures_root.add_child(view)
	if view.has_method("setup"): view.setup(cid, str(data.get("type", "")))
	view.position = data.get("pos", Vector3.ZERO)
	view.visible = bool(data.get("alive", true)) and (data.get("expedition", {}) as Dictionary).is_empty()
	_creatures[cid] = view
	WorldLod.attach(view, "creature", str(data.get("type", "")), 2.2)

func _add_structure(sid: String, data: Dictionary) -> void:
	if not _visible_on_map(data): return
	if _structures.has(sid): return
	var view := StructureView.new()
	structures_root.add_child(view)
	view.add_structure(sid, str(data.get("type", "")), data.get("pos", Vector3.ZERO), float(data.get("yaw", 0.0)))
	_structures[sid] = view
	if str(data.get("type", "")) == "aquarium":
		view.set_aquarium_fish(sid, data.get("aquarium_fish", {}))
	if str(data.get("type", "")) == "crop_field":
		PlaceholderFactory.decorate_crop_field(view, data.get("plots", []), data.get("pos", Vector3.ZERO), float(data.get("yaw", 0.0)))

func _remove_view(collection: Dictionary, key: String) -> void:
	var item: Object = collection.get(key)
	if is_instance_valid(item): item.queue_free()
	collection.erase(key)

func _clear_views() -> void:
	for collection in [_players, _nodes, _creatures, _structures, _npcs]:
		for key in collection.keys(): _remove_view(collection, str(key))

func get_player_view(pid: String) -> PlayerView:
	return _players.get(pid) as PlayerView

func _add_npc(npc_id: String, data: Dictionary) -> void:
	if _npcs.has(npc_id): return
	var root := Node3D.new()
	root.name = "NPC_" + npc_id
	root.position = data.get("pos", Vector3.ZERO)
	var visual := AssetCatalog.make_visual("creature", "harbor_trader")
	root.add_child(visual)
	var tag := Label3D.new()
	tag.text = Localization.tr_key("npc.harbor_trader")
	tag.position = Vector3(0, 2.0, 0)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	root.add_child(tag)
	npcs_root.add_child(root)
	WorldLod.attach(root, "npc", "harbor_trader", 2.2)
	_npcs[npc_id] = root

var _last_target_action := ""

func _on_target_for_held(target: Dictionary) -> void:
	_last_target_action = str(target.get("action", ""))

func _on_hud_action_for_held(action_id: String) -> void:
	if action_id != "swing" or client == null: return
	var view := _players.get(client.player_id) as PlayerView
	if not is_instance_valid(view): return
	view.show_held("tool" if _last_target_action == "gather" else "weapon", Game.data)

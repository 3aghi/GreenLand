# STATUS: DONE
# PHASE: 1
# DEPENDS: net/game_client.gd, client/asset_catalog.gd
# SPEC: Root of the 3D presentation. Mirrors authoritative entities without gameplay rules.
# API: func bind(client: GameClient) -> void
class_name WorldView
extends Node3D

var client: GameClient
var graphics_quality := "medium"   # last quality AppFlow applied (kept for future per-view LOD tuning)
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
var _telegraphs: Array = []            # live BossTelegraph rings

var loot_view: LootPileView
var _loot_timer := 0.0

func _ready() -> void:
	_ensure_roots()
	loot_view = LootPileView.new()
	loot_view.name = "LootPiles"
	add_child(loot_view)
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
	_npc_timer = 0.0
	_stream_npcs()

const NPC_SHOW_M := 140.0
const NPC_HIDE_M := 180.0
var _npc_timer := 0.0

func _process(delta: float) -> void:
	_loot_timer += delta
	if _loot_timer >= 0.3 and client != null:
		_loot_timer = 0.0
		loot_view.sync(client.mirror.flags, int(client.mirror.players.get(client.player_id, {}).get("map_id", 1)))
	_npc_timer += delta
	if _npc_timer >= 0.5:
		_npc_timer = 0.0
		_stream_npcs()

## The canonical world has dozens of merchants; only the ones near the local player get a (rigged, ~20 mesh) view.
func _stream_npcs() -> void:
	if client == null: return
	var me: Dictionary = client.mirror.players.get(client.player_id, {})
	var origin: Vector3 = me.get("pos", Vector3.ZERO)
	var npcs: Dictionary = client.mirror.flags.get("npcs", {})
	for gone in _npcs.keys():
		if not npcs.has(gone): _remove_view(_npcs, str(gone))       # temporary NPCs (traveling merchant) leave the list
	for npc_id in npcs:
		var d := (Vector3(npcs[npc_id].get("pos", Vector3.ZERO)) - origin).length()
		if not _npcs.has(str(npc_id)):
			if d <= NPC_SHOW_M: _add_npc(str(npc_id), npcs[npc_id])
		elif d > NPC_HIDE_M:
			_remove_view(_npcs, str(npc_id))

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
			if is_instance_valid(view):
				view.set_remote_target(ev.pos, float(ev.get("yaw", 0.0)))
				if str(ev.get("type", "")) == Ids.EVT_PLAYER_TELEPORT and str(ev.player) != client.player_id:
					view.position = ev.pos            # a teleport is a jump, not a 30 m glide across the map
		Ids.EVT_NODE_SPAWNED:
			_add_node(str(ev.node.id), ev.node)
		Ids.EVT_NODE_REMOVED:
			var gone_view := _nodes.get(str(ev.node)) as Node3D
			if is_instance_valid(gone_view): gone_view.queue_free()
			_nodes.erase(str(ev.node))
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
		Ids.EVT_LOOK:
			var look_view := _players.get(str(ev.player)) as PlayerView
			if is_instance_valid(look_view):
				look_view.set_show_armor(bool(ev.get("show_armor", false)), Game.data)
				look_view.set_equipment(ev.get("equip", {}), Game.data)
		Ids.EVT_PLAYER_STATE:
			var st_view := _players.get(str(ev.player)) as PlayerView
			if is_instance_valid(st_view):
				var fields: Dictionary = ev.get("fields", {})
				var pdata: Dictionary = client.mirror.players.get(str(ev.player), {})
				var safe := bool(fields.get("in_safe_zone", pdata.get("in_safe_zone", false)))
				var pvp_on := bool(fields.get("pvp", pdata.get("pvp", false)))
				st_view.set_name_style(safe, pvp_on)
				if fields.has("diving"): st_view.set_diving(bool(fields["diving"]))
			if str(ev.player) == client.player_id and (ev.get("fields", {}) as Dictionary).has("map_id"):
				_sync_snapshot()
		Ids.EVT_STRUCTURE_UPDATED:
			_remove_view(_structures, str(ev.structure.id))
			_add_structure(str(ev.structure.id), ev.structure)
		Ids.EVT_STRUCTURE_MOVED:
			var moved_view := _structures.get(str(ev.structure)) as StructureView
			if is_instance_valid(moved_view): moved_view.move_structure(str(ev.structure), ev.pos, float(ev.yaw))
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
				var attacker_view := _players.get(str(ev.get("by", ""))) as PlayerView
				if is_instance_valid(attacker_view): hurt.face_toward(attacker_view.global_position)   # turn to whoever hit it
				hurt.hit()   # damage numbers come from VfxManager (pooled); no second label here
		Ids.EVT_MOUNTED, Ids.EVT_DISMOUNTED:
			var rider := _players.get(str(ev.player)) as PlayerView
			if is_instance_valid(rider):
				var ridden_type := ""
				if str(ev.type) == Ids.EVT_MOUNTED:       # use the event itself, not the mirror (its update order is not guaranteed)
					ridden_type = str(client.mirror.creatures.get(str(ev.creature), {}).get("type", ""))
				MountRider.sync(rider, ridden_type, Game.data)
		Ids.EVT_SHOT:
			var archer := _players.get(str(ev.get("player", ""))) as PlayerView
			if is_instance_valid(archer):
				if str(ev.get("player", "")) != client.player_id:       # your own draw already played on the swing button
					var w := str(ev.get("weapon", ""))
					archer.set_action("shoot" if w.contains("bowgun") or w.contains("crossbow") else "bow")
		Ids.EVT_RIDER_UNSEATED:
			var fallen := _players.get(str(ev.player)) as PlayerView
			if is_instance_valid(fallen): fallen.play_fall(float(ev.get("height", 0.0)) + fallen.seat_height)
			var startled := _creatures.get(str(ev.creature)) as CreatureView
			if is_instance_valid(startled): startled.hit()          # the bird / dragon flinches as it is hit
		Ids.EVT_PLAYER_HURT:
			var attacker := _creatures.get(str(ev.get("cause", ""))) as CreatureView   # cause = the creature that hit (or a player id: no match)
			if is_instance_valid(attacker):
				var victim := _players.get(str(ev.get("player", ""))) as PlayerView
				if is_instance_valid(victim): attacker.face_toward(victim.global_position, true)   # bite the player, not the air behind it
				attacker.play_attack()
		Ids.EVT_CREATURE_DIED:
			var defeated := _creatures.get(str(ev.creature)) as CreatureView
			if is_instance_valid(defeated): defeated.die()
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
	view.set_show_armor(bool(data.get("show_armor", false)), Game.data)
	view.set_equipment(data.get("equip", {}), Game.data)
	view.set_name_style(bool(data.get("in_safe_zone", false)), bool(data.get("pvp", false)))
	view.set_diving(bool(data.get("diving", false)))
	MountRider.sync_from_mirror(view, data, client.mirror.creatures, Game.data)    # joined / snapshot while already riding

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
			if bool(data.get("alive", true)): existing.revive()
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

## Cave mouths share the dungeon entrance rules but get their own rocky look.
static func visual_type_of(data: Dictionary) -> String:
	var ty := str(data.get("type", ""))
	if ty == "dungeon_entrance" and str(data.get("dungeon_id", "")).begins_with("cave_"): return "cave_mouth"
	return ty

func _add_structure(sid: String, data: Dictionary) -> void:
	if not _visible_on_map(data): return
	if _structures.has(sid): return
	var view := StructureView.new()
	structures_root.add_child(view)
	view.add_structure(sid, visual_type_of(data), data.get("pos", Vector3.ZERO), float(data.get("yaw", 0.0)))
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
	tag.text = Localization.tr_key("shop." + str(data.get("shop_id", "harbor_trader")))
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

## Called by AppFlow when the graphics quality changes. Per-view LOD distances are fixed for now; the level is only recorded.
func set_graphics_quality(level: String) -> void:
	graphics_quality = level

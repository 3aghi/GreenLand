# STATUS: DONE
# SPEC: Chest panel opened by interacting with your storage chest (EVT_STORAGE_OPEN). Top grid = what is in the chest,
#   bottom grid = your backpack. Tap a chest tile to take the stack, tap a backpack tile to store the stack
#   (max 99 per move, the server's limit). Closes by itself when you walk away from the chest.
class_name StorageUI
extends Control

var client: GameClient
var data: GameData
var structure_id := ""
var chest_grid: GridContainer
var pack_grid: GridContainer
var _title_chest: Label
var _title_pack: Label

func bind(p_client: GameClient, p_data: GameData, p_structure_id: String) -> void:
	client = p_client
	data = p_data
	structure_id = p_structure_id
	var parts := PanelKit.scaffold(self, Localization.tr_key("ui.storage_chest"), 4)
	var column: VBoxContainer = parts[0]
	chest_grid = parts[1]
	pack_grid = GridContainer.new()
	pack_grid.columns = 4
	pack_grid.add_theme_constant_override("h_separation", 6)
	pack_grid.add_theme_constant_override("v_separation", 6)
	_title_pack = Label.new()
	_title_pack.text = Localization.tr_key("ui.backpack")
	column.add_child(_title_pack)
	column.add_child(pack_grid)
	column.add_child(PanelKit.close_button(self))
	if not client.event_received.is_connected(_on_event): client.event_received.connect(_on_event)
	refresh()

func refresh() -> void:
	if chest_grid == null or client == null: return
	PanelKit.clear(chest_grid)
	PanelKit.clear(pack_grid)
	var chest: Dictionary = client.mirror.structures.get(structure_id, {})
	var inv: Dictionary = chest.get("inv", {})
	if inv.is_empty():
		var empty := ItemTile.make("hand", Localization.tr_key("ui.chest_empty"), Color(1, 1, 1, 0.3), Color(0.4, 0.4, 0.5, 0.6))
		empty.dimmed = true
		chest_grid.add_child(empty)
	for item_id in inv:
		if int(inv[item_id]) <= 0: continue
		var tile := ItemTile.for_item(data, str(item_id), int(inv[item_id]))
		tile.pressed.connect(move.bind(Ids.CMD_STORAGE_TAKE, str(item_id), int(inv[item_id])))
		chest_grid.add_child(tile)
	var me: Dictionary = client.mirror.players.get(client.player_id, {})
	for item_id in me.get("inv", {}):
		var n := int(me["inv"][item_id])
		if n <= 0 or Currency.is_currency(str(item_id)): continue
		var tile2 := ItemTile.for_item(data, str(item_id), n)
		tile2.pressed.connect(move.bind(Ids.CMD_STORAGE_PUT, str(item_id), n))
		pack_grid.add_child(tile2)

func move(cmd_type: String, item_id: String, count: int) -> void:
	client.send_command({"type": cmd_type, "structure_id": structure_id, "item": item_id, "count": clampi(count, 1, 99)})

func _process(_dt: float) -> void:
	if client == null: return
	var me: Dictionary = client.mirror.players.get(client.player_id, {})
	var chest: Dictionary = client.mirror.structures.get(structure_id, {})
	if chest.is_empty() or me.is_empty(): queue_free(); return
	var a: Vector3 = me.get("pos", Vector3.ZERO)
	var b: Vector3 = chest.get("pos", Vector3.ZERO)
	if Vector2(a.x - b.x, a.z - b.z).length() > Rules.INTERACT_REACH + 2.0: queue_free()

func _on_event(ev: Dictionary) -> void:
	var t := str(ev.get("type", ""))
	if t == Ids.EVT_STORAGE or (t == Ids.EVT_INVENTORY and str(ev.get("player", "")) == client.player_id): refresh()

func _exit_tree() -> void:
	if client != null and client.event_received.is_connected(_on_event): client.event_received.disconnect(_on_event)

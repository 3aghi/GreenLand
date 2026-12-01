# STATUS: DONE
# PHASE: 6
# DEPENDS: net/game_client.gd, ui/item_tile.gd, ui/panel_kit.gd
# SPEC: Equipment slots as icon tiles (slot name under the icon) and a grid of wearable items from the
#   backpack. Tap an equipped tile to unequip; tap a backpack tile to equip.
class_name EquipmentUI
extends Control

const SLOTS := ["weapon", "head", "chest", "legs", "feet", "tool"]
const SLOT_ICON := {"weapon": "sword", "head": "armor", "chest": "armor", "legs": "armor", "feet": "armor", "tool": "pickaxe"}

var client: GameClient
var data: GameData
var slot_grid: GridContainer
var grid: GridContainer
var repair_box: VBoxContainer

func _ready() -> void:
	var parts := PanelKit.scaffold(self, Localization.tr_key("ui.equipment"), 4)
	var column: VBoxContainer = parts[0]
	grid = parts[1]
	slot_grid = GridContainer.new()
	slot_grid.columns = 3
	slot_grid.add_theme_constant_override("h_separation", 6)
	slot_grid.add_theme_constant_override("v_separation", 6)
	column.add_child(slot_grid)
	column.move_child(slot_grid, 1)
	repair_box = VBoxContainer.new()
	column.add_child(repair_box)
	column.move_child(repair_box, 2)
	column.add_child(PanelKit.close_button(self))

func bind(p_client: GameClient, p_data: GameData) -> void:
	client = p_client
	data = p_data
	if not client.event_received.is_connected(_on_event): client.event_received.connect(_on_event)
	refresh()

func refresh() -> void:
	if grid == null or client == null or data == null: return
	PanelKit.clear(slot_grid)
	PanelKit.clear(grid)
	var player: Dictionary = client.mirror.players.get(client.player_id, {})
	var equipped: Dictionary = player.get("equip", {})
	_refresh_repair(player, equipped)
	for slot in SLOTS:
		var item_id := str(equipped.get(slot, ""))
		var tile: ItemTile
		if item_id.is_empty():
			tile = ItemTile.make(str(SLOT_ICON[slot]), Localization.tr_key("equip." + slot), Color(1, 1, 1, 0.25), Color(0.4, 0.4, 0.5, 0.6))
			tile.dimmed = true
		else:
			tile = ItemTile.for_item(data, item_id, 0)
			tile.caption = Localization.tr_key("equip." + slot) + ": " + tile.caption
			tile.pressed.connect(_unequip.bind(str(slot)))
		slot_grid.add_child(tile)
	for item_id in player.get("inv", {}):
		var def := data.get_def("items", str(item_id))
		var slot := str(def.get("slot", ""))
		if slot.is_empty() or int(player["inv"][item_id]) <= 0: continue
		var tile := ItemTile.for_item(data, str(item_id), int(player["inv"][item_id]))
		tile.pressed.connect(_equip.bind(str(item_id), slot))
		grid.add_child(tile)

## One "Repair <slot> (n%)" button per worn-down item; needs a repair kit in the backpack (server: CMD_REPAIR).
func _refresh_repair(player: Dictionary, equipped: Dictionary) -> void:
	PanelKit.clear(repair_box)
	var kit := str(data.get_def("progression", "repair").get("kit_item", "repair_kit"))
	var has_kit: bool = int(player.get("inv", {}).get(kit, 0)) > 0
	var dur: Dictionary = player.get("dur", {})
	for slot in SLOTS:
		var item_id := str(equipped.get(slot, ""))
		if item_id.is_empty(): continue
		var maximum := float(data.get_def("items", item_id).get("durability", 0.0))
		if maximum <= 0.0: continue
		var left := float(dur.get(item_id, maximum))
		if left >= maximum: continue
		var label := "%s %s (%d%%)" % [Localization.tr_key("ui.repair"), Localization.tr_key("equip." + slot), int(round(left / maximum * 100.0))]
		if not has_kit: label += " - " + Localization.tr_key("ui.repair_none")
		repair_box.add_child(PanelKit.action_button(label, _repair.bind(str(slot)), has_kit))

func _repair(slot: String) -> void:
	client.send_command({"type": Ids.CMD_REPAIR, "slot": slot})

func _equip(item_id: String, slot: String) -> void:
	client.send_command({"type": Ids.CMD_EQUIP, "item_id": item_id, "slot": slot})

func _unequip(slot: String) -> void:
	client.send_command({"type": Ids.CMD_UNEQUIP, "slot": slot})

func _on_event(ev: Dictionary) -> void:
	if str(ev.get("type", "")) in [Ids.EVT_INVENTORY, Ids.EVT_EQUIPMENT] and str(ev.get("player", "")) == client.player_id: refresh()

func _exit_tree() -> void:
	if client != null and client.event_received.is_connected(_on_event): client.event_received.disconnect(_on_event)

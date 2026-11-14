# STATUS: DONE
# PHASE: 1
# DEPENDS: net/game_client.gd
# SPEC: Recipe list and ingredient availability display; craft requests go to the host.
class_name CraftingUI
extends Control

var client: GameClient
var station_id := ""
var list: VBoxContainer
var _recipes: Dictionary = {}

func _ready() -> void:
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	if Game.data != null: _recipes = Game.data.table("recipes")

func bind(p_client: GameClient) -> void:
	client = p_client
	if client != null and not client.event_received.is_connected(_on_event): client.event_received.connect(_on_event)
	refresh()

func _on_event(ev: Dictionary) -> void:
	if str(ev.get("type", "")) == Ids.EVT_INVENTORY and str(ev.get("player", "")) == client.player_id: refresh()

func _exit_tree() -> void:
	if client != null and client.event_received.is_connected(_on_event): client.event_received.disconnect(_on_event)

func set_station(value: String) -> void:
	station_id = value
	refresh()

func refresh() -> void:
	if list == null: return
	PanelKit.clear(list)
	var data: GameData = Game.data
	var player: Dictionary = client.mirror.players.get(client.player_id, {}) if client != null else {}
	var inventory: Dictionary = player.get("inv", {})
	var ids: Array = []
	for recipe_id in _recipes:
		var station := str(_recipes[recipe_id].get("station", "hand"))
		if not station_id.is_empty() and station != station_id: continue
		ids.append(str(recipe_id))
	ids.sort_custom(func(a, b): return int(_can_craft(_recipes[a])) > int(_can_craft(_recipes[b])))
	for recipe_id in ids:
		var recipe: Dictionary = _recipes[recipe_id]
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", RarityStyle.panel_style(Color(0.35, 0.8, 0.45) if _can_craft(recipe) else Color(0.35, 0.37, 0.42)))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 5)
		card.add_child(row)
		var outputs: Dictionary = recipe.get("outputs", {})
		for out_id in outputs:
			var out_tile := ItemTile.for_item(data, str(out_id), int(outputs[out_id]))
			out_tile.custom_minimum_size = Vector2(80, 88)
			out_tile.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			row.add_child(out_tile)
		var arrow := ItemTile.new()
		arrow.kind = "arrow"
		arrow.fill = Color(0, 0, 0, 0)
		arrow.border = Color(0, 0, 0, 0)
		arrow.custom_minimum_size = Vector2(30, 88)
		arrow.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		row.add_child(arrow)
		var inputs: Dictionary = recipe.get("inputs", {})
		var flow := HFlowContainer.new()
		flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		flow.custom_minimum_size = Vector2(80, 0)
		row.add_child(flow)
		for in_id in inputs:
			var have := int(inventory.get(str(in_id), 0))
			var need := int(inputs[in_id])
			var tile := ItemTile.for_item(data, str(in_id), 0)
			tile.badge = "%d/%d" % [have, need]
			tile.dimmed = have < need
			tile.custom_minimum_size = Vector2(72, 88)
			tile.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			flow.add_child(tile)
		var craft := Button.new()
		craft.text = Localization.tr_key("ui.craft")
		craft.custom_minimum_size = Vector2(84, 60)
		craft.size_flags_horizontal = Control.SIZE_SHRINK_END
		craft.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		craft.disabled = not _can_craft(recipe)
		craft.pressed.connect(_craft.bind(str(recipe_id)))
		row.add_child(craft)
		list.add_child(card)

func _can_craft(recipe: Dictionary) -> bool:
	if client == null or not client.connected: return false
	var player: Dictionary = client.mirror.players.get(client.player_id, {})
	var inventory: Dictionary = player.get("inv", {})
	for item_id in recipe.get("inputs", {}):
		if int(inventory.get(str(item_id), 0)) < int(recipe["inputs"][item_id]): return false
	return true

func _craft(recipe_id: String) -> void:
	if client == null or not client.connected: return
	var recipe: Dictionary = _recipes.get(recipe_id, {})
	var command := Ids.CMD_COOK if str(recipe.get("skill", "")) == "cooking" else Ids.CMD_CRAFT
	client.send_command({"type": command, "recipe_id": recipe_id, "station": station_id})

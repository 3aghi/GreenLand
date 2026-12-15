# STATUS: DONE
# Backpack screen inspired by the supplied reference: dense item grid, weight, 3D avatar and gear slots.
class_name InventoryUI
extends Control

var client: GameClient
var data: GameData
var grid: GridContainer
var tabs: HBoxContainer
var weight_label: Label
var tooltip: ItemTooltipUI
var actions: HBoxContainer
var equipment_grid: GridContainer
var outfit_label: Label
var armor_toggle: CheckBox
var preview: ModelPreview
var item_preview: ModelPreview
var category := "all"
var selected := ""
var gear_mode := "armor"
var show_armor := true           # mirrors the host flag: draw worn armour on the 3D character (drawn by default; the toggle hides it to show the bare body)
var _player: Dictionary = {}

const EQUIPMENT_SLOTS := ["head", "chest", "legs", "feet", "weapon", "tool"]

func _ready() -> void:
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var outer := VBoxContainer.new()
	outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	outer.add_theme_constant_override("separation", 8)
	add_child(outer)
	var header := HBoxContainer.new()
	outer.add_child(header)
	var title := Label.new()
	title.text = Localization.tr_key("bag.title")
	title.add_theme_font_size_override("font_size", 22)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	weight_label = Label.new()
	weight_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	header.add_child(weight_label)
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	outer.add_child(body)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.custom_minimum_size = Vector2(430, 0)
	body.add_child(left)
	tabs = HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 3)
	left.add_child(tabs)
	for entry in [["all", "ui.all"], ["material", "ui.materials"], ["food", "ui.food"], ["tool", "ui.tools"], ["seed", "ui.seeds"]]:
		var b := Button.new()
		b.text = Localization.tr_key(str(entry[1]))
		b.toggle_mode = true
		b.set_meta("category", str(entry[0]))
		b.button_pressed = str(entry[0]) == category
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_set_category.bind(str(entry[0])))
		tabs.add_child(b)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(scroll)
	grid = GridContainer.new()
	grid.columns = 4
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	scroll.add_child(grid)
	var details_row := HBoxContainer.new()
	details_row.custom_minimum_size = Vector2(0, 112)
	details_row.add_theme_constant_override("separation", 6)
	left.add_child(details_row)
	tooltip = ItemTooltipUI.new()
	tooltip.custom_minimum_size = Vector2(250, 104)
	details_row.add_child(tooltip)
	item_preview = ModelPreview.new()
	item_preview.custom_minimum_size = Vector2(112, 104)
	details_row.add_child(item_preview)
	actions = HBoxContainer.new()
	left.add_child(actions)
	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(270, 0)
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 6)
	body.add_child(right)
	var gear_tabs := HBoxContainer.new()
	right.add_child(gear_tabs)
	var clothes_button := Button.new()
	clothes_button.text = Localization.tr_key("bag.clothes")
	clothes_button.toggle_mode = true
	clothes_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clothes_button.pressed.connect(_set_gear_mode.bind("clothes"))
	gear_tabs.add_child(clothes_button)
	var armor_button := Button.new()
	armor_button.text = Localization.tr_key("bag.armor")
	armor_button.toggle_mode = true
	armor_button.button_pressed = true
	armor_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	armor_button.pressed.connect(_set_gear_mode.bind("armor"))
	gear_tabs.add_child(armor_button)
	preview = ModelPreview.new()
	preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview.custom_minimum_size = Vector2(250, 125)
	right.add_child(preview)
	outfit_label = Label.new()
	outfit_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	right.add_child(outfit_label)
	armor_toggle = CheckBox.new()
	armor_toggle.text = Localization.tr_key("bag.show_armor")
	armor_toggle.button_pressed = true
	armor_toggle.toggled.connect(_toggle_armor)
	right.add_child(armor_toggle)
	var equipment_title := Label.new()
	equipment_title.text = Localization.tr_key("bag.equipped")
	equipment_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	right.add_child(equipment_title)
	equipment_grid = GridContainer.new()
	equipment_grid.columns = 3
	equipment_grid.add_theme_constant_override("h_separation", 4)
	equipment_grid.add_theme_constant_override("v_separation", 4)
	right.add_child(equipment_grid)
	outer.add_child(PanelKit.close_button(self))

func bind(p_client: GameClient, p_data: GameData) -> void:
	client = p_client
	data = p_data
	if not client.event_received.is_connected(_on_event): client.event_received.connect(_on_event)
	refresh()

func refresh() -> void:
	if grid == null or client == null or data == null: return
	PanelKit.clear(grid)
	PanelKit.clear(equipment_grid)
	_player = client.mirror.players.get(client.player_id, {})
	var inv: Dictionary = _player.get("inv", {})
	var carried := Encumbrance.weight_of_inv(data, inv)
	var capacity := Encumbrance.capacity(data, _player)
	var mount_bonus := float(_player.get("petui_mount_capacity_bonus", 0.0))
	var bonus_text := "  (+%.0f)" % mount_bonus if mount_bonus > 0.0 else ""
	weight_label.text = "%s: %.1f / %.1f kg%s" % [Localization.tr_key("bag.weight"), carried, capacity, bonus_text]
	weight_label.modulate = Color("#FF9B72") if carried > capacity else Color("#D7E6D5")
	for tab in tabs.get_children():
		if tab is Button: tab.button_pressed = str(tab.get_meta("category", "")) == category
	if selected != "" and int(inv.get(selected, 0)) <= 0: selected = ""
	var item_ids: Array = inv.keys()
	item_ids.sort()
	for item_id_value in item_ids:
		var item_id := str(item_id_value)
		var count := int(inv.get(item_id, 0))
		var def := data.get_def("items", item_id)
		if def.is_empty() or count <= 0: continue
		if category != "all" and str(def.get("category", "")) != category: continue
		var tile := ItemTile.for_item(data, item_id, count)
		tile.custom_minimum_size = Vector2(82, 88)
		tile.set_selected(item_id == selected)
		tile.pressed.connect(_select_item.bind(item_id))
		grid.add_child(tile)
	if grid.get_child_count() == 0:
		var empty := Label.new()
		empty.text = Localization.tr_key("bag.empty")
		grid.add_child(empty)
	show_armor = bool(_player.get("show_armor", true))
	if armor_toggle != null: armor_toggle.set_pressed_no_signal(show_armor)
	if preview != null: preview.show_player(_player, data)
	_refresh_equipment()
	_refresh_actions()

func _refresh_equipment() -> void:
	if equipment_grid == null: return
	var equip: Dictionary = _player.get("equip", {})
	var slots: Array = ["head", "chest", "legs", "feet", "weapon", "tool"]
	for slot_value in slots:
		var slot := str(slot_value)
		var is_armor := slot in ["head", "chest", "legs", "feet"]
		if gear_mode == "clothes" and is_armor: continue
		# Weapon and tool stay visible in both views; the head/chest/legs/feet slots belong to the armour view.
		var item_id := str(equip.get(slot, ""))
		var tile: ItemTile
		if item_id.is_empty():
			tile = ItemTile.make(_slot_icon(slot), Localization.tr_key("equip." + slot), Color(0.8, 0.9, 0.9, 0.35), Color(0.35, 0.55, 0.62, 0.7))
			tile.dimmed = true
		else:
			tile = ItemTile.for_item(data, item_id, 0)
			tile.caption = Localization.tr_key("equip." + slot)
			tile.pressed.connect(_unequip.bind(slot))
		tile.custom_minimum_size = Vector2(78, 70)
		equipment_grid.add_child(tile)

func _slot_icon(slot: String) -> String:
	match slot:
		"weapon": return "sword"
		"tool": return "pickaxe"
		"head", "chest", "legs", "feet": return "armor"
	return "bag"

func _refresh_actions() -> void:
	PanelKit.clear(actions)
	if selected.is_empty():
		tooltip.visible = false
		item_preview.visible = false
		item_preview.clear_model()
		return
	tooltip.visible = true
	item_preview.visible = true
	tooltip.show_item(data, selected)
	var def := data.get_def("items", selected)
	item_preview.show_item(selected, def)
	if def.has("slot"):
		actions.add_child(PanelKit.action_button(Localization.tr_key("equip." + str(def["slot"])), _send_item.bind(Ids.CMD_EQUIP, selected, 1)))
	elif float(def.get("food", 0.0)) > 0.0 or float(def.get("water", 0.0)) > 0.0 or float(def.get("heal", 0.0)) > 0.0:
		actions.add_child(PanelKit.action_button(Localization.tr_key("ui.use"), _send_item.bind(Ids.CMD_USE_ITEM, selected, 1)))
	actions.add_child(PanelKit.action_button(Localization.tr_key("ui.drop"), _send_item.bind(Ids.CMD_DROP_ITEM, selected, 1)))

func _set_category(value: String) -> void:
	category = value
	refresh()

func _set_gear_mode(value: String) -> void:
	gear_mode = value
	_refresh_equipment()

func _toggle_armor(value: bool) -> void:
	show_armor = value
	if client != null and client.connected: client.send_command({"type": Ids.CMD_SHOW_ARMOR, "value": value})
	if preview != null: preview.show_player(_player, data)

func _select_item(item_id: String) -> void:
	selected = item_id
	refresh()

func _send_item(command: String, item_id: String, amount: int) -> void:
	if client == null or not client.connected: return
	if command == Ids.CMD_EQUIP:
		var def := data.get_def("items", item_id)
		client.send_command({"type": Ids.CMD_EQUIP, "item_id": item_id, "slot": str(def.get("slot", ""))})
	else:
		client.send_command({"type": command, "item_id": item_id, "amount": amount})

func _unequip(slot: String) -> void:
	if client != null and client.connected: client.send_command({"type": Ids.CMD_UNEQUIP, "slot": slot})

func _on_event(ev: Dictionary) -> void:
	if str(ev.get("player", "")) != client.player_id: return
	if str(ev.get("type", "")) in [Ids.EVT_INVENTORY, Ids.EVT_EQUIPMENT, Ids.EVT_PLAYER_STATE, Ids.EVT_MOUNTED, Ids.EVT_DISMOUNTED]: refresh()

func _exit_tree() -> void:
	if client != null and client.event_received.is_connected(_on_event): client.event_received.disconnect(_on_event)

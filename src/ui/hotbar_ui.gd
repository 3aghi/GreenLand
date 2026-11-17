# STATUS: DONE
# PHASE: 6
# DEPENDS: net/game_client.gd, ui/round_button.gd, ui/rarity_style.gd
# SPEC: Bottom quick bar: 10 round item slots (rarity ring, count, equipped bracket), then a swap button
#   (cycles the equipped tool/weapon) and the backpack button (opens the inventory). Tapping a slot uses/equips its item.
# API: bind(client, data); refresh(); assign_item(item_id, slot); signal backpack_pressed
class_name HotbarUI
extends Control

signal backpack_pressed

const SLOT_COUNT := 10
const SLOT_RADIUS := 30.0
const SLOT_GAP := 71.0

var client: GameClient
var data: GameData
var slots: Array[RoundButton] = []
var swap_button: RoundButton
var bag_button: RoundButton
var _item_ids: Array[String] = []

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var total := SLOT_GAP * float(SLOT_COUNT + 1) + 8.0
	var start_x := -total * 0.5 + SLOT_RADIUS
	var y := -SLOT_RADIUS - 8.0
	for i in SLOT_COUNT:
		var b := RoundButton.new()
		b.radius = SLOT_RADIUS
		b.fill = Color(0.30, 0.16, 0.42, 0.72)
		b.ring = Color(0.85, 0.7, 1.0, 0.9)
		b.icon_scale = 0.62
		UiKit.place(b, Vector2(0.5, 1.0), Vector2(start_x + SLOT_GAP * float(i), y), Vector2.ONE * SLOT_RADIUS * 2.0)
		add_child(b)
		b.pressed.connect(_use_slot.bind(i))
		slots.append(b)
		_item_ids.append("")
	swap_button = RoundButton.new()
	swap_button.radius = SLOT_RADIUS
	swap_button.kind = "swap"
	swap_button.fill = UiKit.TEAL
	UiKit.place(swap_button, Vector2(0.5, 1.0), Vector2(start_x + SLOT_GAP * float(SLOT_COUNT) + 6.0, y), Vector2.ONE * SLOT_RADIUS * 2.0)
	add_child(swap_button)
	swap_button.pressed.connect(_cycle_equipped)
	bag_button = RoundButton.new()
	bag_button.radius = SLOT_RADIUS + 3.0
	bag_button.kind = "backpack"
	bag_button.fill = Color(0.12, 0.36, 0.5, 0.82)
	bag_button.icon_color = Color(1.0, 0.85, 0.3)
	UiKit.place(bag_button, Vector2(0.5, 1.0), Vector2(start_x + SLOT_GAP * float(SLOT_COUNT + 1) + 6.0, y), Vector2.ONE * (SLOT_RADIUS + 3.0) * 2.0)
	add_child(bag_button)
	bag_button.pressed.connect(func(): backpack_pressed.emit())

func bind(p_client: GameClient, p_data: GameData) -> void:
	client = p_client
	data = p_data
	if not client.event_received.is_connected(_on_event): client.event_received.connect(_on_event)
	refresh()

func assign_item(item_id: String, slot: int) -> void:
	if client == null or not client.connected or slot < 0 or slot >= SLOT_COUNT: return
	client.send_command({"type": Ids.CMD_MOVE_ITEM, "item_id": item_id, "slot": slot})

func refresh() -> void:
	if client == null or data == null: return
	var player: Dictionary = client.mirror.players.get(client.player_id, {})
	var hotbar: Array = player.get("hotbar", [])
	var inv: Dictionary = player.get("inv", {})
	var equip: Dictionary = player.get("equip", {})
	var equipped_ids: Array = equip.values()
	for i in SLOT_COUNT:
		var item_id := str(hotbar[i]) if i < hotbar.size() else ""
		_item_ids[i] = item_id
		var b := slots[i]
		if item_id.is_empty():
			b.kind = ""
			b.badge = ""
			b.selected = false
			b.fill = Color(0.12, 0.12, 0.14, 0.55)
			b.ring = Color(1, 1, 1, 0.25)
			b.caption = ""
			b.queue_redraw()
			continue
		var def := data.get_def("items", item_id)
		var rarity_color := RarityStyle.color_of(data, str(def.get("rarity", "common")))
		b.kind = ItemIcons.kind_for(item_id, str(def.get("category", "material")))
		b.icon_color = PlaceholderFactory.color_for(item_id, 0.35, 1.0).lightened(0.25)
		b.fill = rarity_color.darkened(0.55)
		b.fill.a = 0.78
		b.ring = rarity_color.lightened(0.2)
		var count := int(inv.get(item_id, 0))
		b.badge = str(count) if count > 1 else ""
		b.selected = item_id in equipped_ids
		b.tooltip_text = Localization.tr_key(str(def.get("name_key", item_id)))
		b.queue_redraw()

func _use_slot(slot: int) -> void:
	if client == null or not client.connected: return
	var item_id: String = _item_ids[slot] if slot < _item_ids.size() else ""
	if item_id.is_empty():
		EventBus.toast_requested.emit("ui.slot_empty", [])
		return
	var def := data.get_def("items", item_id)
	if def.has("slot"):
		client.send_command({"type": Ids.CMD_EQUIP, "item_id": item_id, "slot": str(def["slot"])})
	else:
		client.send_command({"type": Ids.CMD_USE_ITEM, "item_id": item_id})

func _cycle_equipped() -> void:
	# Equip the next equippable hotbar item after the one currently selected.
	var start := -1
	for i in SLOT_COUNT:
		if slots[i].selected: start = i
	for step in range(1, SLOT_COUNT + 1):
		var idx := (start + step) % SLOT_COUNT
		var item_id := _item_ids[idx]
		if item_id.is_empty(): continue
		if data.get_def("items", item_id).has("slot"):
			_use_slot(idx)
			return
	EventBus.toast_requested.emit("ui.slot_empty", [])

func _on_event(ev: Dictionary) -> void:
	var t := str(ev.get("type", ""))
	if (t == Ids.EVT_INVENTORY or t == Ids.EVT_EQUIPMENT) and str(ev.get("player", "")) == client.player_id: refresh()

func _exit_tree() -> void:
	if client != null and client.event_received.is_connected(_on_event): client.event_received.disconnect(_on_event)

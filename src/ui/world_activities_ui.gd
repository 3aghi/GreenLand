# STATUS: PARTIAL
# PHASE: 6
# Mobile-friendly utility panel for treasure maps, companion expeditions and aquarium inventory.
class_name WorldActivitiesUI
extends Control

var client: GameClient
var _body: VBoxContainer
var _status: Label
var _pet_select: OptionButton
var _map_button: Button
var _claim_button: Button
var _fish_select: OptionButton
var _aquarium_select: OptionButton
var _tank_fish_select: OptionButton
var _pet_ids: Array[String] = []
var _contract_list: VBoxContainer
var _contract_status: Label
var _contract_offers: Array = []
var _contract_active: Dictionary = {}

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var outer := PanelContainer.new()
	outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	outer.offset_left = 18; outer.offset_top = 18; outer.offset_right = -18; outer.offset_bottom = -18
	add_child(outer)
	var scroll := ScrollContainer.new(); scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL; scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL; outer.add_child(scroll)
	_body = VBoxContainer.new(); _body.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _body.add_theme_constant_override("separation", 10); scroll.add_child(_body)
	var header := HBoxContainer.new(); _body.add_child(header)
	var title := Label.new(); title.text = Localization.tr_key("ui.activities"); title.add_theme_font_size_override("font_size", 24); title.size_flags_horizontal = Control.SIZE_EXPAND_FILL; header.add_child(title)
	var close := Button.new(); close.text = "✕"; close.pressed.connect(queue_free); header.add_child(close)
	_status = Label.new(); _status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; _body.add_child(_status)
	_add_section(Localization.tr_key("ui.regional_contracts"), Localization.tr_key("ui.regional_contracts_hint"))
	var board_row := HBoxContainer.new(); _body.add_child(board_row)
	var board_button := Button.new(); board_button.text = Localization.tr_key("ui.load_contract_board"); board_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL; board_button.pressed.connect(_load_contract_board); board_row.add_child(board_button)
	_contract_status = Label.new(); _contract_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; _body.add_child(_contract_status)
	var contract_scroll := ScrollContainer.new(); contract_scroll.custom_minimum_size = Vector2(0, 70); contract_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _body.add_child(contract_scroll)
	_contract_list = VBoxContainer.new(); _contract_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL; contract_scroll.add_child(_contract_list)
	_add_section(Localization.tr_key("ui.treasure"), Localization.tr_key("ui.treasure_hint"))
	_map_button = Button.new(); _map_button.text = Localization.tr_key("ui.decode_map"); _map_button.pressed.connect(_decode_treasure); _body.add_child(_map_button)
	var dig := Button.new(); dig.text = Localization.tr_key("ui.dig_treasure"); dig.pressed.connect(_treasure); _body.add_child(dig)
	_add_section(Localization.tr_key("ui.expedition"), Localization.tr_key("ui.expedition_hint"))
	_pet_select = OptionButton.new(); _body.add_child(_pet_select)
	var row := HBoxContainer.new(); _body.add_child(row)
	var start := Button.new(); start.text = Localization.tr_key("ui.start_expedition"); start.size_flags_horizontal = Control.SIZE_EXPAND_FILL; start.pressed.connect(_start_expedition); row.add_child(start)
	_claim_button = Button.new(); _claim_button.text = Localization.tr_key("ui.claim_expedition"); _claim_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _claim_button.pressed.connect(_claim_expedition); row.add_child(_claim_button)
	_add_section(Localization.tr_key("ui.aquarium"), Localization.tr_key("ui.aquarium_hint"))
	_aquarium_select = OptionButton.new(); _body.add_child(_aquarium_select)
	_fish_select = OptionButton.new(); _body.add_child(_fish_select)
	var stock := Button.new(); stock.text = Localization.tr_key("ui.add_fish"); stock.pressed.connect(_stock_fish); _body.add_child(stock)
	_tank_fish_select = OptionButton.new(); _body.add_child(_tank_fish_select)
	var collect := Button.new(); collect.text = Localization.tr_key("ui.remove_fish"); collect.pressed.connect(_collect_fish); _body.add_child(collect)
	_add_section(Localization.tr_key("ui.ai_players"), Localization.tr_key("ui.ai_players_hint"))
	var ai_row := HBoxContainer.new(); _body.add_child(ai_row)
	for stance in ["resident", "friend", "enemy", "neutral"]:
		var b := Button.new(); b.text = Localization.tr_key("ui.ai_" + stance); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_send.bind({"type": "ai_spawn", "stance": stance}))
		ai_row.add_child(b)
	var roster := Button.new(); roster.text = Localization.tr_key("residents.title"); roster.pressed.connect(func(): EventBus.ui_panel_requested.emit("residents")); _body.add_child(roster)
	var dismiss := Button.new(); dismiss.text = Localization.tr_key("ui.ai_dismiss"); dismiss.pressed.connect(_send.bind({"type": "ai_dismiss"})); _body.add_child(dismiss)
	_body.add_child(PanelKit.close_button(self))

func _add_section(title: String, desc: String) -> void:
	var label := Label.new(); label.text = title; label.add_theme_font_size_override("font_size", 18); label.add_theme_color_override("font_color", Color("#F1D58C")); _body.add_child(label)
	var hint := Label.new(); hint.text = desc; hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; hint.add_theme_color_override("font_color", Color("#C4D3D5")); _body.add_child(hint)

func bind(p_client: GameClient) -> void:
	client = p_client
	if client != null and not client.event_received.is_connected(_on_event): client.event_received.connect(_on_event)
	_refresh()

func _refresh() -> void:
	if client == null: return
	_pet_select.clear(); _pet_ids.clear()
	for cid in client.mirror.creatures:
		var pet: Dictionary = client.mirror.creatures[cid]
		if bool(pet.get("alive", true)) and bool(pet.get("tamed", false)) and str(pet.get("owner", "")) == client.player_id:
			_pet_ids.append(str(cid)); _pet_select.add_item(str(pet.get("pet_name", pet.get("type", cid))))
	if _pet_ids.is_empty(): _pet_select.add_item(Localization.tr_key("ui.no_pets"))
	_fish_select.clear()
	var p: Dictionary = client.mirror.players.get(client.player_id, {})
	var inv: Dictionary = p.get("inv", {})
	for id in ["glassfin", "moon_koi", "coral_betta"]:
		if int(inv.get(id, 0)) > 0:
			var fish_name := Localization.tr_key(str(Game.data.get_def("items", id).get("name_key", id)))
			_fish_select.add_item("%s × %d" % [fish_name, int(inv[id])])
			_fish_select.set_item_metadata(_fish_select.item_count - 1, id)
	if _fish_select.item_count == 0: _fish_select.add_item(Localization.tr_key("ui.no_ornamental_fish"))
	_aquarium_select.clear()
	var selected_aquarium: Dictionary = {}
	for sid in client.mirror.structures:
		var st: Dictionary = client.mirror.structures[sid]
		if str(st.get("building_id", "")) == "aquarium" and str(st.get("owner", "")) == client.player_id:
			_aquarium_select.add_item(Localization.tr_key("ui.aquarium_named", [str(sid)]))
			_aquarium_select.set_item_metadata(_aquarium_select.item_count - 1, str(sid))
			if selected_aquarium.is_empty(): selected_aquarium = st
	if _aquarium_select.item_count == 0: _aquarium_select.add_item(Localization.tr_key("ui.build_aquarium_first"))
	_tank_fish_select.clear()
	var tank_fish: Dictionary = selected_aquarium.get("aquarium_fish", {})
	for fish_id in tank_fish:
		if int(tank_fish[fish_id]) <= 0: continue
		var tank_name := Localization.tr_key(str(Game.data.get_def("items", str(fish_id)).get("name_key", fish_id)))
		_tank_fish_select.add_item("%s × %d" % [tank_name, int(tank_fish[fish_id])])
		_tank_fish_select.set_item_metadata(_tank_fish_select.item_count - 1, str(fish_id))
	if _tank_fish_select.item_count == 0: _tank_fish_select.add_item(Localization.tr_key("ui.aquarium_empty"))
	var exp: Dictionary = p.get("gl_expedition", {})
	_claim_button.disabled = exp.is_empty() or not bool(exp.get("ready", false))
	var marker: Vector3 = p.get("treasure_marker", Vector3.ZERO)
	var marker_text := Localization.tr_key("ui.no_treasure_marker") if marker == Vector3.ZERO else "X %.0f · Z %.0f" % [marker.x, marker.z]
	_status.text = "%s: %d | %s: %d | %s: %d | %s" % [Localization.tr_key("item.weathered_map"), int(inv.get("weathered_map", 0)), Localization.tr_key("ui.ornamental_fish"), int(inv.get("glassfin", 0)) + int(inv.get("moon_koi", 0)) + int(inv.get("coral_betta", 0)), Localization.tr_key("ui.companions"), _pet_ids.size(), marker_text]
	_contract_active = p.get("gl_contracts_active", {})
	_render_contract_board()

func _load_contract_board() -> void:
	_contract_status.text = Localization.tr_key("ui.contract_board_near_portal")
	_send({"type": "gl_contract_board"})

func _render_contract_board() -> void:
	if _contract_list == null: return
	for child in _contract_list.get_children(): child.queue_free()
	for offer in _contract_offers:
		var row := VBoxContainer.new()
		_contract_list.add_child(row)
		var name := Localization.tr_key(str(offer.get("name_key", "")))
		var desc := Localization.tr_key(str(offer.get("desc_key", "")))
		var site: Dictionary = offer.get("site", {})
		var site_name := Localization.tr_key(str(site.get("name_key", "")))
		var site_text := "%s (X %.0f, Z %.0f)" % [site_name, float(site.get("x", 0.0)), float(site.get("z", 0.0))]
		var label := Label.new()
		label.text = "%s  ·  %s  ·  %s" % [name, desc, site_text]
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(label)
		var action := Button.new()
		action.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var contract_id := str(offer.get("id", ""))
		var player_data: Dictionary = client.mirror.players.get(client.player_id, {})
		var required_level := int(offer.get("min_level", 1))
		var player_level := int(player_data.get("level", 1))
		if bool(offer.get("active", false)):
			action.text = Localization.tr_key("ui.contract_active")
			action.disabled = true
		elif bool(offer.get("claimed_this_cycle", false)):
			action.text = Localization.tr_key("ui.contract_claimed")
			action.disabled = true
		elif player_level < required_level:
			action.text = Localization.tr_key("ui.contract_level_required", [str(required_level)])
			action.disabled = true
		else:
			action.text = Localization.tr_key("ui.accept_contract")
			action.pressed.connect(_accept_contract.bind(contract_id))
		row.add_child(action)
	for contract_id in _contract_active:
		var state: Dictionary = _contract_active[contract_id]
		var progress: Array = state.get("progress", [])
		var done := 0
		var total := 0
		for objective in progress:
			done += mini(int(objective.get("progress", 0)), int(objective.get("required", 1)))
			total += int(objective.get("required", 1))
		var site: Dictionary = state.get("site", {})
		var site_name := Localization.tr_key(str(site.get("name_key", "")))
		var row := HBoxContainer.new()
		_contract_list.add_child(row)
		var label := Label.new()
		label.text = "%s  %d/%d  ·  %s (X %.0f, Z %.0f)" % [Localization.tr_key(_contract_name_key(str(contract_id))), done, total, site_name, float(site.get("x", 0.0)), float(site.get("z", 0.0))]
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(label)
		var claim := Button.new()
		claim.text = Localization.tr_key("ui.claim_contract")
		claim.disabled = not bool(state.get("complete", false))
		claim.pressed.connect(_claim_contract.bind(str(contract_id)))
		row.add_child(claim)
		var abandon := Button.new()
		abandon.text = Localization.tr_key("ui.abandon_contract")
		abandon.pressed.connect(_abandon_contract.bind(str(contract_id)))
		row.add_child(abandon)

func _contract_name_key(contract_id: String) -> String:
	var catalog: Dictionary = Game.data.table("world_contracts").get("contracts", {})
	return str(catalog.get(contract_id, {}).get("name_key", contract_id))

func _accept_contract(contract_id: String) -> void:
	_send({"type": "gl_contract_accept", "contract_id": contract_id})

func _claim_contract(contract_id: String) -> void:
	_send({"type": "gl_contract_claim", "contract_id": contract_id})

func _abandon_contract(contract_id: String) -> void:
	_send({"type": "gl_contract_abandon", "contract_id": contract_id})

func _decode_treasure() -> void:
	_send({"type": "gl_treasure_decode"})
func _treasure() -> void:
	_send({"type": "gl_treasure_search"})
func _start_expedition() -> void:
	if _pet_ids.is_empty(): return
	_send({"type": "gl_expedition_start", "creature_id": _pet_ids[_pet_select.selected]})
func _claim_expedition() -> void:
	_send({"type": "gl_expedition_claim"})
func _stock_fish() -> void:
	if _fish_select.item_count == 0 or _aquarium_select.item_count == 0: return
	var item := str(_fish_select.get_item_metadata(_fish_select.selected))
	var sid := str(_aquarium_select.get_item_metadata(_aquarium_select.selected))
	if item.is_empty() or sid.is_empty(): return
	_send({"type": "gl_aquarium_stock", "structure_id": sid, "item_id": item})
func _collect_fish() -> void:
	if _tank_fish_select.item_count == 0 or _aquarium_select.item_count == 0: return
	var item := str(_tank_fish_select.get_item_metadata(_tank_fish_select.selected))
	var sid := str(_aquarium_select.get_item_metadata(_aquarium_select.selected))
	if item.is_empty() or sid.is_empty(): return
	_send({"type": "gl_aquarium_collect", "structure_id": sid, "item_id": item})
func _send(cmd: Dictionary) -> void:
	if client != null and client.connected: client.send_command(cmd)
func _on_event(ev: Dictionary) -> void:
	if client == null or str(ev.get("player", "")) != client.player_id: return
	var event_type := str(ev.get("type", ""))
	if event_type == "gl_contract_board":
		_contract_offers = ev.get("offers", [])
		_contract_active = ev.get("active", {})
		_contract_status.text = Localization.tr_key("ui.contract_refresh_in", [str(int(ev.get("refresh_ticks", 0)) / 20)])
		_render_contract_board()
	elif event_type == "gl_contract_claimed":
		var claimed_id := str(ev.get("contract_id", ""))
		_contract_active.erase(claimed_id)
		for index in _contract_offers.size():
			if str(_contract_offers[index].get("id", "")) == claimed_id:
				_contract_offers[index]["claimed_this_cycle"] = true
		_render_contract_board()
	elif event_type in ["gl_contract_accepted", "gl_contract_progress", "gl_contract_abandoned"]:
		if ev.has("active"):
			_contract_active = ev.get("active", {})
		elif event_type == "gl_contract_accepted":
			_contract_active[str(ev.get("contract_id", ""))] = ev.get("state", {})
		elif event_type == "gl_contract_abandoned":
			_contract_active.erase(str(ev.get("contract_id", "")))
		_render_contract_board()
	elif event_type.begins_with("gl_") or event_type in [Ids.EVT_INVENTORY, Ids.EVT_PLAYER_STATE, Ids.EVT_STRUCTURE_UPDATED]:
		_refresh()
func _exit_tree() -> void:
	if client != null and client.event_received.is_connected(_on_event): client.event_received.disconnect(_on_event)

# STATUS: PARTIAL
# NOTE: headless-built only (see tests/cases/test_all_visuals_build.gd); not looked at on a phone yet.
# SPEC: The online player market panel: browse what people and AI players list, buy from anywhere, list your own goods at a price
#   you choose (bronze/silver/gold), and take your listings back. Money is shown as gold / silver / bronze.
class_name OnlineMarketUI
extends Control

var client: GameClient
var data: GameData
var _wallet: Label
var _list: VBoxContainer
var _tab := "buy"
var _sell_item := ""
var _count_box: SpinBox
var _price_box: SpinBox
var _price_preview: Label
var _status: Label

func _ready() -> void:
	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.add_theme_constant_override("separation", 6)
	add_child(column)
	var title := Label.new()
	title.text = Localization.tr_key("market.online")
	title.add_theme_font_size_override("font_size", 22)
	column.add_child(title)
	_wallet = Label.new()
	column.add_child(_wallet)
	var tabs := HBoxContainer.new()
	column.add_child(tabs)
	for t in ["buy", "sell", "mine"]:
		var b := PanelKit.action_button(Localization.tr_key("market.tab_" + t), _set_tab.bind(t))
		tabs.add_child(b)
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_status)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	column.add_child(PanelKit.close_button(self))

func bind(p_client: GameClient, p_data: GameData) -> void:
	client = p_client
	data = p_data
	if not client.event_received.is_connected(_on_event): client.event_received.connect(_on_event)
	refresh()

func _set_tab(t: String) -> void:
	_tab = t
	refresh()

func _inv() -> Dictionary:
	return client.mirror.players.get(client.player_id, {}).get("inv", {})

func _listings() -> Dictionary:
	var m = client.mirror.flags.get("market", {})
	return m if m is Dictionary else {}

func refresh() -> void:
	if _list == null or client == null or data == null: return
	PanelKit.clear(_list)
	var inv := _inv()
	var money := Currency.split(Currency.total(inv))
	_wallet.text = "%s %d   %s %d   %s %d" % [Localization.tr_key("item.gold_coin"), int(money["gold"]), Localization.tr_key("item.silver_coin"), int(money["silver"]), Localization.tr_key("item.coin"), int(money["bronze"])]
	match _tab:
		"buy": _render_buy(inv)
		"sell": _render_sell(inv)
		_: _render_mine()

func _row(l: Dictionary, label_end: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var tile := ItemTile.for_item(data, str(l["item"]), int(l["count"]))
	tile.custom_minimum_size = Vector2(56, 56)
	row.add_child(tile)
	var info := Label.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.text = "%s ×%d\n%s %s · %s" % [PanelKit.item_name(data, str(l["item"])), int(l["count"]), Currency.text(int(l["price"])), Localization.tr_key("market.each"), str(l.get("seller_name", ""))]
	row.add_child(info)
	row.add_child(label_end)
	return row

func _render_buy(inv: Dictionary) -> void:
	var any := false
	for id in _listings():
		var l: Dictionary = _listings()[id]
		if str(l.get("seller", "")) == client.player_id: continue
		any = true
		var afford := Currency.can_afford(inv, int(l["price"]))
		var box := VBoxContainer.new()
		box.add_child(PanelKit.action_button(Localization.tr_key("market.buy_one"), _buy.bind(str(l["id"]), 1), afford))
		if int(l["count"]) > 1:
			box.add_child(PanelKit.action_button(Localization.tr_key("market.buy_all"), _buy.bind(str(l["id"]), int(l["count"])), Currency.can_afford(inv, int(l["price"]) * int(l["count"]))))
		_list.add_child(_row(l, box))
	if not any:
		var empty := Label.new()
		empty.text = Localization.tr_key("market.empty")
		_list.add_child(empty)

func _render_sell(inv: Dictionary) -> void:
	var grid := GridContainer.new()
	grid.columns = 5
	_list.add_child(grid)
	var ids: Array = inv.keys()
	ids.sort()
	for item in ids:
		var it := str(item)
		if Currency.is_currency(it) or int(inv[item]) <= 0 or data.get_def("items", it).is_empty(): continue
		var tile := ItemTile.for_item(data, it, int(inv[item]))
		tile.selected = (it == _sell_item)
		tile.pressed.connect(func():
			_sell_item = it
			refresh())
		grid.add_child(tile)
	if _sell_item == "" or int(inv.get(_sell_item, 0)) <= 0:
		var hint := Label.new()
		hint.text = Localization.tr_key("market.pick_item")
		_list.add_child(hint)
		return
	var fair := AiTrade.base_price_data(data, _sell_item)
	var form := VBoxContainer.new()
	_list.add_child(form)
	var name_l := Label.new()
	name_l.text = "%s  (%s: %s)" % [PanelKit.item_name(data, _sell_item), Localization.tr_key("market.typical"), Currency.text(fair)]
	form.add_child(name_l)
	var crow := HBoxContainer.new()
	form.add_child(crow)
	var cl := Label.new(); cl.text = Localization.tr_key("market.count"); crow.add_child(cl)
	_count_box = SpinBox.new(); _count_box.min_value = 1; _count_box.max_value = int(inv[_sell_item]); _count_box.value = int(inv[_sell_item]); crow.add_child(_count_box)
	var prow := HBoxContainer.new()
	form.add_child(prow)
	var pl := Label.new(); pl.text = Localization.tr_key("market.price_each"); prow.add_child(pl)
	_price_box = SpinBox.new(); _price_box.min_value = 1; _price_box.max_value = MarketSystem.MAX_PRICE; _price_box.step = 1; _price_box.value = maxi(1, fair); prow.add_child(_price_box)
	_price_preview = Label.new()
	form.add_child(_price_preview)
	_price_box.value_changed.connect(func(_v): _update_preview())
	_update_preview()
	form.add_child(PanelKit.action_button(Localization.tr_key("market.list"), _list_it))

func _update_preview() -> void:
	if _price_preview != null and _price_box != null:
		_price_preview.text = "= " + Currency.text(int(_price_box.value)) + " " + Localization.tr_key("market.each") + "\n" + Localization.tr_key("market.fee_note")

func _render_mine() -> void:
	var any := false
	for id in _listings():
		var l: Dictionary = _listings()[id]
		if str(l.get("seller", "")) != client.player_id: continue
		any = true
		_list.add_child(_row(l, PanelKit.action_button(Localization.tr_key("market.cancel"), _cancel.bind(str(l["id"])))))
	if not any:
		var empty := Label.new()
		empty.text = Localization.tr_key("market.none_mine")
		_list.add_child(empty)

func _send(cmd: Dictionary) -> void:
	if client != null and client.connected: client.send_command(cmd)

func _buy(id: String, n: int) -> void:
	_send({"type": Ids.CMD_MARKET_BUY, "listing_id": id, "count": n})

func _cancel(id: String) -> void:
	_send({"type": Ids.CMD_MARKET_CANCEL, "listing_id": id})

func _list_it() -> void:
	if _sell_item == "" or _count_box == null or _price_box == null: return
	_send({"type": Ids.CMD_MARKET_LIST, "item_id": _sell_item, "count": int(_count_box.value), "price": int(_price_box.value)})
	_status.text = Localization.tr_key("market.listed")

func _on_event(ev: Dictionary) -> void:
	var t := str(ev.get("type", ""))
	if t == "market_sale" and str(ev.get("player", "")) == client.player_id:
		_status.text = Localization.tr_key("market.bought")
	if t == Ids.EVT_INVENTORY or t == "world_state_changed": refresh()

func _exit_tree() -> void:
	if client != null and client.event_received.is_connected(_on_event): client.event_received.disconnect(_on_event)

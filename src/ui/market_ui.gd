# STATUS: DONE
# PHASE: 2
# DEPENDS: net/game_client.gd
# SPEC: Shop interface for data-driven buy/sell prices; transactions are validated by TradeSystem.
class_name MarketUI
extends Control

var client: GameClient
var data: GameData
var shop_id := "harbor_trader"
var list: VBoxContainer
var coin_label: Label

func _ready() -> void:
	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(column)
	var title := Label.new()
	title.text = Localization.tr_key("shop." + shop_id) if false else Localization.tr_key("shop.portal_vendor")
	column.add_child(title)
	coin_label = Label.new()
	column.add_child(coin_label)
	var online := Button.new()
	online.text = Localization.tr_key("market.online")
	online.custom_minimum_size = Vector2(0, 44)
	online.pressed.connect(func():
		EventBus.ui_panel_requested.emit("player_market")
		queue_free())
	column.add_child(online)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	var close := Button.new()
	close.text = Localization.tr_key("ui.close")
	close.custom_minimum_size = Vector2(0, 44)
	close.pressed.connect(queue_free)
	column.add_child(close)

func bind(p_client: GameClient, p_data: GameData, p_shop_id: String = "harbor_trader") -> void:
	client = p_client
	data = p_data
	shop_id = p_shop_id
	if not client.event_received.is_connected(_on_event): client.event_received.connect(_on_event)
	refresh()

func refresh() -> void:
	if list == null or client == null or data == null: return
	PanelKit.clear(list)
	var player: Dictionary = client.mirror.players.get(client.player_id, {})
	var inv: Dictionary = player.get("inv", {})
	var money := Currency.split(Currency.total(inv))
	coin_label.text = "%s %d  %s %d  %s %d" % [Localization.tr_key("item.gold_coin"), int(money["gold"]), Localization.tr_key("item.silver_coin"), int(money["silver"]), Localization.tr_key("item.coin"), int(money["bronze"])]
	var shop := data.get_def("shops", shop_id)
	_section(Localization.tr_key("shop.buy_from"), shop.get("sells", {}), Ids.CMD_SHOP_BUY, inv, false)
	_section(Localization.tr_key("shop.sell_to"), shop.get("buys", {}), Ids.CMD_SHOP_SELL, inv, true)

func _section(title: String, prices: Dictionary, command: String, inv: Dictionary, need_owned: bool) -> void:
	var header := Label.new()
	header.text = title
	header.add_theme_font_size_override("font_size", 18)
	list.add_child(header)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	list.add_child(grid)
	for item_id in prices:
		var owned := int(inv.get(str(item_id), 0))
		if need_owned and owned <= 0: continue
		var tile := ItemTile.for_item(data, str(item_id), owned if need_owned else 0)
		tile.badge = "%d" % int(prices[item_id]) if not need_owned else "%d×%d" % [owned, int(prices[item_id])]
		tile.dimmed = (not need_owned) and Currency.total(inv) < int(prices[item_id])
		tile.pressed.connect(_trade.bind(command, str(item_id)))
		grid.add_child(tile)

func _trade(command: String, item_id: String) -> void:
	if client != null and client.connected:
		client.send_command({"type": command, "shop_id": shop_id, "item_id": item_id, "count": 1})

func _on_event(ev: Dictionary) -> void:
	if str(ev.get("type", "")) == Ids.EVT_INVENTORY and str(ev.get("player", "")) == client.player_id: refresh()

func _exit_tree() -> void:
	if client != null and client.event_received.is_connected(_on_event): client.event_received.disconnect(_on_event)

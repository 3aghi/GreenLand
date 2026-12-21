# STATUS: DONE
# PHASE: 7
# DEPENDS: sim/systems/upgrade_system.gd, net/game_client.gd
# SPEC: Anvil panel. One card per equipped slot with its temper level, the next cost and a Temper button (CMD_UPGRADE_ITEM).
class_name AnvilUI
extends VBoxContainer

var client: GameClient
var _cards: VBoxContainer

## Rows: [{slot, item, level, cost:{item:n}, can_afford, maxed}] - pure so tests can read it.
static func rows(player: Dictionary) -> Array:
	var out: Array = []
	var equip: Dictionary = player.get("equip", {})
	var inv: Dictionary = player.get("inv", {})
	for slot in UpgradeSystem.SLOTS:
		if not equip.has(slot): continue
		var item := str(equip[slot])
		var level := UpgradeSystem.level_of(player, item)
		var cost := UpgradeSystem.next_cost(level)
		var afford := not cost.is_empty()
		for k in cost:
			if int(inv.get(k, 0)) < int(cost[k]): afford = false
		out.append({"slot": slot, "item": item, "level": level, "cost": cost, "can_afford": afford, "maxed": cost.is_empty()})
	return out

func bind(p_client: GameClient) -> void:
	client = p_client
	custom_minimum_size = Vector2(440, 0)
	var title := Label.new()
	title.text = Localization.tr_key("ui.anvil")
	title.add_theme_font_size_override("font_size", 22)
	add_child(title)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	_cards = VBoxContainer.new()
	_cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cards.add_theme_constant_override("separation", 8)
	scroll.add_child(_cards)
	add_child(PanelKit.close_button(self))
	if not client.event_received.is_connected(_on_event): client.event_received.connect(_on_event)
	_rebuild()

func _on_event(ev: Dictionary) -> void:
	var t := str(ev.get("type", ""))
	if (t == Ids.EVT_EQUIPMENT or t == Ids.EVT_INVENTORY) and str(ev.get("player", "")) == client.player_id: call_deferred("_rebuild")

func _rebuild() -> void:
	if _cards == null or client == null: return
	for c in _cards.get_children(): c.queue_free()
	var all_rows := rows(client.mirror.players.get(client.player_id, {}))
	if all_rows.is_empty():
		var none := Label.new()
		none.text = Localization.tr_key("ui.anvil_empty")
		_cards.add_child(none)
		return
	for row in all_rows:
		var card := VBoxContainer.new()
		var name_l := Label.new()
		var def := Game.data.get_def("items", str(row["item"])) if Game.data != null else {}
		name_l.text = "%s  (%s)" % [Localization.tr_key(str(def.get("name_key", row["item"]))), Localization.tr_key("ui.anvil_level") % [int(row["level"]), UpgradeSystem.MAX_LEVEL]]
		card.add_child(name_l)
		var btn := Button.new()
		if bool(row["maxed"]):
			btn.text = Localization.tr_key("ui.anvil_maxed")
			btn.disabled = true
		else:
			var parts: Array = []
			for k in row["cost"]:
				var kd := Game.data.get_def("items", str(k)) if Game.data != null else {}
				parts.append("%s x%d" % [Localization.tr_key(str(kd.get("name_key", k))), int(row["cost"][k])])
			btn.text = "%s — %s" % [Localization.tr_key("ui.anvil_temper"), ", ".join(parts)]
			btn.disabled = not bool(row["can_afford"])
			btn.pressed.connect(_temper.bind(str(row["slot"])))
		card.add_child(btn)
		_cards.add_child(card)

func _temper(slot: String) -> void:
	if client == null or not client.connected: return
	client.send_command({"type": Ids.CMD_UPGRADE_ITEM, "slot": slot})

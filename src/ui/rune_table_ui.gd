# STATUS: DONE
# PHASE: 6
# DEPENDS: sim/systems/enchant_system.gd, net/game_client.gd
# SPEC: Rune Table panel. One card per equipped slot showing its current elemental affix and one button per rune the
#   player owns (plus a random-roll button that spends an enchant stone). Sends CMD_ENCHANT; the host decides.
class_name RuneTableUI
extends VBoxContainer

const SLOTS := ["weapon", "head", "chest", "legs", "feet"]
const ELEMENT_COLOR := {"fire": Color("#FF7A3D"), "frost": Color("#7FD4FF"), "storm": Color("#B79BFF"), "ancient": Color("#E8C86A")}

var client: GameClient
var _cards: VBoxContainer

## Rows for the panel: [{slot, item, affix, runes:[{rune, count}], stones}] - pure so tests can read it.
static func rows(player: Dictionary) -> Array:
	var out: Array = []
	var equip: Dictionary = player.get("equip", {})
	var inv: Dictionary = player.get("inv", {})
	for slot in SLOTS:
		if not equip.has(slot): continue
		var runes: Array = []
		for rune in EnchantSystem.RUNES:
			runes.append({"rune": rune, "element": EnchantSystem.RUNES[rune], "count": int(inv.get(rune, 0))})
		out.append({"slot": slot, "item": str(equip[slot]), "affix": str(player.get("affixes", {}).get(slot, {}).get("id", "")),
			"runes": runes, "stones": int(inv.get("enchant_stone", 0))})
	return out

func bind(p_client: GameClient) -> void:
	client = p_client
	custom_minimum_size = Vector2(440, 0)
	var title := Label.new()
	title.text = Localization.tr_key("ui.rune_table")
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
		none.text = Localization.tr_key("ui.rune_slot_empty")
		none.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_cards.add_child(none)
	for row in all_rows:
		var card := PanelContainer.new()
		var box := VBoxContainer.new()
		card.add_child(box)
		var head := Label.new()
		var item_name := Localization.tr_key(str(Game.data.get_def("items", str(row["item"])).get("name_key", row["item"])))
		var affix := str(row["affix"])
		head.text = "%s: %s  -  %s" % [Localization.tr_key("slot." + str(row["slot"])), item_name, Localization.tr_key("affix." + affix) if affix != "" else "-"]
		if affix != "": head.add_theme_color_override("font_color", ELEMENT_COLOR.get(affix, Color.WHITE))
		head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(head)
		var buttons := HFlowContainer.new()
		box.add_child(buttons)
		for r in row["runes"]:
			var b := Button.new()
			b.text = "%s x%d" % [Localization.tr_key("affix." + str(r["element"])), int(r["count"])]
			b.disabled = int(r["count"]) <= 0
			b.add_theme_color_override("font_color", ELEMENT_COLOR.get(str(r["element"]), Color.WHITE))
			b.pressed.connect(_enchant.bind(str(row["slot"]), str(r["rune"])))
			buttons.add_child(b)
		var rnd := Button.new()
		rnd.text = "%s x%d" % [Localization.tr_key("ui.rune_random"), int(row["stones"])]
		rnd.disabled = int(row["stones"]) <= 0
		rnd.pressed.connect(_enchant.bind(str(row["slot"]), ""))
		buttons.add_child(rnd)
		_cards.add_child(card)

func _enchant(slot: String, rune: String) -> void:
	if client == null or not client.connected: return
	var cmd := {"type": Ids.CMD_ENCHANT, "item_slot": slot}
	if rune != "": cmd["rune"] = rune
	client.send_command(cmd)

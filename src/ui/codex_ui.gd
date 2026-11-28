# STATUS: DONE
# SPEC: Discovery journal panel (docs/team/IDEAS_ROADMAP.md #3). Tabs per CodexSystem category, discovered entries show their
#   name, undiscovered ones "???"; progress per category. Reads player["codex"] from the client mirror. Opened with the panel id "codex"
#   (map screen button).
class_name CodexUI
extends Control

static func title_of(cat: String) -> String:
	return Localization.tr_key("codex.cat." + cat)

var client: GameClient
var _tab := "creatures"
var _list: VBoxContainer
var _progress: Label
var _catalog: Dictionary = {}

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var outer := VBoxContainer.new()
	outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
	add_child(outer)
	var title := Label.new()
	title.text = Localization.tr_key("ui.codex_title")
	title.add_theme_font_size_override("font_size", 20)
	outer.add_child(title)
	var tabs := HBoxContainer.new()
	outer.add_child(tabs)
	for cat in ["daily"] + CodexSystem.CATEGORIES:
		var b := Button.new()
		b.text = title_of(cat)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func(): _select(cat))
		tabs.add_child(b)
	_progress = Label.new()
	outer.add_child(_progress)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	var close := Button.new()
	close.text = Localization.tr_key("ui.close")
	close.pressed.connect(queue_free)
	outer.add_child(close)

func bind(p_client: GameClient) -> void:
	client = p_client
	_catalog = CodexSystem.catalog(Game.data)
	_select(_tab)

## "creatures:wolf" -> display name.
func entry_name(cat: String, id: String) -> String:
	match cat:
		"creatures": return Localization.tr_key(str(Game.data.get_def("creatures", id).get("name_key", id)))
		"materials": return Localization.tr_key(str(Game.data.get_def("items", id).get("name_key", id)))
		"biomes": return Localization.tr_key(str(Game.data.get_def("biomes", id).get("name_key", id)))
		"regions": return Localization.tr_key("region." + id)
		"landforms": return Localization.tr_key("codex.lf." + id)
	var lkey := "landmark." + id.trim_prefix("lm_")
	var lt := Localization.tr_key(lkey)
	return lt if lt != lkey else id.trim_prefix("lm_").replace("_", " ").capitalize()

func _select(cat: String) -> void:
	_tab = cat
	for c in _list.get_children(): c.queue_free()
	var me: Dictionary = client.mirror.players.get(client.player_id, {}) if client != null else {}
	if cat == "daily":
		_show_daily(me)
		return
	var seen: Dictionary = (me.get("codex", {}) as Dictionary).get("seen", {})
	var ids: Array = _catalog.get(cat, [])
	var have := 0
	for id in ids: if seen.has("%s:%s" % [cat, id]): have += 1
	_progress.text = "%s: %d / %d" % [title_of(cat), have, ids.size()]
	if cat == "regions" or cat == "landforms":
		var count := CodexSystem.explorer_count(me)
		_progress.text += "   |   " + Localization.tr_key("codex.explorer_rank") % [Localization.tr_key("explorer.rank.%d" % CodexSystem.explorer_rank(count)), count]
	if cat == "creatures" or cat == "materials":      # icon grid: discovered entries show their own icon, the rest a dimmed "???"
		var grid := GridContainer.new()
		grid.columns = 4
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_list.add_child(grid)
		for id in ids:
			var known := seen.has("%s:%s" % [cat, id])
			var tile: ItemTile
			if cat == "creatures":
				tile = ItemTile.make("creature:" + str(id), entry_name(cat, str(id)) if known else "???", PlaceholderFactory.color_for(str(id), 0.4, 0.95).lightened(0.15), Color(0.4, 0.75, 0.7))
			else:
				tile = ItemTile.for_item(Game.data, str(id), 0)
				tile.caption = entry_name(cat, str(id)) if known else "???"
			tile.custom_minimum_size = Vector2(88, 92)
			tile.dimmed = not known
			if not known: tile.kind = ""          # undiscovered: no icon spoiler
			tile.mouse_filter = Control.MOUSE_FILTER_PASS
			grid.add_child(tile)
		return
	for id in ids:
		var known := seen.has("%s:%s" % [cat, id])
		var row := Label.new()
		row.text = ("✓  " + entry_name(cat, str(id))) if known else "؟  ???"
		row.modulate = Color(1, 1, 1, 1.0 if known else 0.45)
		_list.add_child(row)

func _show_daily(me: Dictionary) -> void:
	var daily: Dictionary = me.get("daily", {})
	_progress.text = Localization.tr_key("codex.daily_progress") % int(daily.get("streak", 0))
	var counters := {"kill": "kills", "gather": "gathered", "craft": "crafted"}
	for q in daily.get("quests", []):
		var row := Label.new()
		var target := "" if str(q["target"]) == "" else (entry_name("materials", str(q["target"])) if str(q["kind"]) == "gather" else entry_name("creatures", str(q["target"])))
		var text := Localization.tr_key("daily." + str(q["template"]) + ".desc")
		row.text = ("✓  " if bool(q["done"]) else "○  ") + (text % [int(q["count"]), target] if "%s" in text else text % int(q["count"]))
		row.modulate = Color(1, 1, 1, 0.55 if bool(q["done"]) else 1.0)
		row.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_list.add_child(row)
	var hint := Label.new()
	hint.text = Localization.tr_key("codex.daily_hint")
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.modulate = Color(1, 1, 1, 0.6)
	_list.add_child(hint)

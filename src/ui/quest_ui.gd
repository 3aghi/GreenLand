# STATUS: DONE
# PHASE: 6
# DEPENDS: net/game_client.gd, ui/item_tile.gd, ui/panel_kit.gd
# SPEC: Quests as cards: scroll tile with the quest name, objective item tile with progress, reward tiles.
#   Active quests first, completed ones dimmed with a tick.
class_name QuestUI
extends Control

var client: GameClient
var data: GameData
var _grid: GridContainer

func _ready() -> void:
	var parts := PanelKit.scaffold(self, Localization.tr_key("ui.quests"), 1)
	_grid = parts[1]
	(parts[0] as VBoxContainer).add_child(PanelKit.close_button(self))

func bind(p_client: GameClient, p_data: GameData) -> void:
	client = p_client
	data = p_data
	if not client.event_received.is_connected(_on_event): client.event_received.connect(_on_event)
	refresh()

func refresh() -> void:
	if _grid == null or client == null: return
	PanelKit.clear(_grid)
	var player: Dictionary = client.mirror.players.get(client.player_id, {})
	var states: Dictionary = player.get("quests", {})
	var ids: Array = data.table("quests").keys()
	# Open quests you can do now come first (started ones on top, then by level), locked ones next, finished last.
	var my_level := int(player.get("level", 1))
	var order: Dictionary = {}
	for i in ids.size(): order[ids[i]] = i
	var key := func(qid) -> Array:
		var qd := data.get_def("quests", str(qid))
		var st: Dictionary = states.get(qid, {})
		var need := int(qd.get("min_level", 1))
		for o in qd.get("objectives", []):
			if str(o.get("type", "")) == "level": need = maxi(need, int(o.get("count", 1)))
		var done := bool(st.get("completed", false))
		return [int(done), int(need > my_level), -int(int(st.get("progress", 0)) > 0), need, int(order[qid])]
	ids.sort_custom(func(a, b):
		var ka: Array = key.call(a)
		var kb: Array = key.call(b)
		for i in ka.size():
			if ka[i] != kb[i]: return ka[i] < kb[i]
		return false)
	for quest_id in ids:
		var def := data.get_def("quests", str(quest_id))
		var state: Dictionary = states.get(quest_id, {"progress": 0, "completed": false})
		var done := bool(state.get("completed", false))
		var objective: Dictionary = def.get("objectives", [{}])[0]
		var required := required_total(def)
		var progress := mini(int(state.get("progress", 0)), required)
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", RarityStyle.panel_style(Color(0.4, 0.8, 0.4) if done else Color(0.9, 0.75, 0.3)))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		card.add_child(row)
		var tile := ItemTile.make("scroll", Localization.tr_key(str(def.get("name_key", quest_id))), Color(1, 0.9, 0.55), Color(0.9, 0.75, 0.3), "✓" if done else "%d/%d" % [progress, required])
		tile.custom_minimum_size = Vector2(104, 98)
		tile.dimmed = done
		row.add_child(tile)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		var desc := Label.new()
		desc.text = Localization.tr_key(str(def.get("desc_key", "")))
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.custom_minimum_size = Vector2(120, 0)
		info.add_child(desc)
		var bar := ProgressBar.new()
		bar.max_value = required
		bar.value = progress
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 14)
		info.add_child(bar)
		var obj_item := str(objective.get("item", ""))
		if not obj_item.is_empty():
			var ot := ItemTile.for_item(data, obj_item, 0)
			ot.custom_minimum_size = Vector2(74, 98)
			row.add_child(ot)
		var rewards: Dictionary = def.get("rewards", {}).get("items", {})
		for rid in rewards:
			var rt := ItemTile.for_item(data, str(rid), int(rewards[rid]))
			rt.custom_minimum_size = Vector2(74, 98)
			rt.dimmed = done
			row.add_child(rt)
		_grid.add_child(card)

## QuestSystem stores one progress number: the sum over all objectives of min(progress, count).
## So the bar's maximum is the sum of every objective's count, not just the first one's.
static func required_total(def: Dictionary) -> int:
	var total := 0
	for o in def.get("objectives", []):
		total += maxi(1, int((o as Dictionary).get("count", 1)))
	return maxi(1, total)

func _on_event(ev: Dictionary) -> void:
	if str(ev.get("type", "")) == Ids.EVT_QUEST_UPDATED and str(ev.get("player", "")) == client.player_id: refresh()

func _exit_tree() -> void:
	if client != null and client.event_received.is_connected(_on_event): client.event_received.disconnect(_on_event)

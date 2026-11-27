# STATUS: DONE
# PHASE: 6
# DEPENDS: client/build_ghost.gd, ui/item_tile.gd, ui/panel_kit.gd
# SPEC: Building catalogue: icon tabs per category, a grid of building tiles (icon + name) and, for the
#   selected one, its cost as item tiles (have/need) with a Build button that enters placement mode.
class_name BuildMenuUI
extends Control

signal building_selected(building_id: String)
const CAT_ICON := {"utility": "hammer", "shelter": "house", "production": "flower", "piece": "list", "travel": "wing", "house": "house", "farm": "flower", "special": "wing", "decoration": "flower", "vessel": "wing"}
const CATEGORIES := ["utility", "shelter", "production", "piece", "travel", "house", "farm", "special", "decoration", "vessel"]
var data: GameData
var selected_category := "utility"
var selected := ""
var tabs: HBoxContainer
var list: GridContainer
var cost_row: HBoxContainer
var build_box: HBoxContainer

func _ready() -> void:
	var parts := PanelKit.scaffold(self, Localization.tr_key("ui.build") if Localization.tr_key("ui.build") != "ui.build" else "", 4)
	var column: VBoxContainer = parts[0]
	list = parts[1]
	tabs = HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 4)
	var tab_scroll := ScrollContainer.new()
	tab_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tab_scroll.custom_minimum_size = Vector2(0, 70)
	tab_scroll.add_child(tabs)
	column.add_child(tab_scroll)
	column.move_child(tab_scroll, 1)
	for category in CATEGORIES:
		var tab := ItemTile.make(str(CAT_ICON[category]), Localization.tr_key("building.category." + category), Color(1, 0.9, 0.5), Color(0.5, 0.7, 0.9))
		tab.custom_minimum_size = Vector2(86, 62)
		tab.set_meta("cat", category)
		tab.pressed.connect(_set_category.bind(category))
		tabs.add_child(tab)
	cost_row = HBoxContainer.new()
	column.add_child(cost_row)
	build_box = HBoxContainer.new()
	column.add_child(build_box)
	column.add_child(PanelKit.close_button(self))
	column.get_child(column.get_child_count() - 1).pressed.disconnect(queue_free)
	column.get_child(column.get_child_count() - 1).pressed.connect(hide)
	refresh()

func bind(p_data: GameData) -> void:
	data = p_data
	refresh()

func _set_category(value: String) -> void:
	selected_category = value
	selected = ""
	refresh()

func _inventory() -> Dictionary:
	if Game.client == null: return {}
	return Game.client.mirror.players.get(Game.client.player_id, {}).get("inv", {})

func _blueprints() -> Array:
	if Game.client == null: return []
	return Game.client.mirror.players.get(Game.client.player_id, {}).get("blueprints", [])

## Designs that need a blueprint stay visible but locked until it has been learned.
func _locked(building_id: String) -> bool:
	return bool(data.get_def("buildings", building_id).get("blueprint", false)) and not _blueprints().has(building_id)

func refresh() -> void:
	if list == null or data == null: return
	PanelKit.clear(list)
	for tab in tabs.get_children(): (tab as ItemTile).set_selected(str(tab.get_meta("cat")) == selected_category)
	for building_id in data.table("buildings"):
		var def := data.get_def("buildings", str(building_id))
		if str(def.get("category", "")) != selected_category: continue
		var tile := ItemTile.make("building:" + str(building_id), Localization.tr_key(str(def.get("name_key", building_id))),
			PlaceholderFactory.color_for(str(building_id), 0.35, 1.0).lightened(0.25), Color(0.75, 0.6, 0.35))
		tile.fill = Color(0.18, 0.12, 0.06, 0.92)
		tile.set_selected(str(building_id) == selected)
		tile.dimmed = _locked(str(building_id))
		tile.pressed.connect(_select.bind(str(building_id)))
		list.add_child(tile)
	_refresh_detail()

func _refresh_detail() -> void:
	PanelKit.clear(cost_row)
	PanelKit.clear(build_box)
	if selected.is_empty(): return
	var def := data.get_def("buildings", selected)
	var inv := _inventory()
	var affordable := true
	for item_id in def.get("cost", {}):
		var need := int(def["cost"][item_id])
		var have := int(inv.get(str(item_id), 0))
		var tile := ItemTile.for_item(data, str(item_id), 0)
		tile.badge = "%d/%d" % [have, need]
		tile.dimmed = have < need
		tile.custom_minimum_size = Vector2(74, 84)
		if have < need: affordable = false
		cost_row.add_child(tile)
	if _locked(selected):
		var lock := Label.new()
		lock.text = "%s\n%s" % [Localization.tr_key("ui.blueprint_required"), Localization.tr_key("ui.blueprint_hint")]
		lock.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lock.add_theme_color_override("font_color", Color(1.0, 0.75, 0.4))
		build_box.add_child(lock)
		return
	build_box.add_child(PanelKit.action_button(Localization.tr_key("ui.place"), func(): building_selected.emit(selected)))

func _select(building_id: String) -> void:
	selected = building_id
	refresh()

# STATUS: DONE
# PHASE: 7
# DEPENDS: net/game_client.gd, ui/ui_kit.gd, core/localization.gd
# SPEC: First-30-minutes guide. A small banner at the top centre shows the next unfinished starter quest
#   (STEPS order) with a one-line hint and progress bar. Hides itself when every step is done or the
#   player closes it. All text comes from tutorial.* localization keys.
class_name TutorialUI
extends Control

## Ordered path through the early game (ids from data/quests.json).
const STEPS: Array[String] = [
	"first_wood", "first_tool", "first_fire", "first_hunt", "build_home",
	"forager", "farmer", "first_harvest", "tame_first", "night_survivor",
	# --- Road to Legend: stages 2-8 (levels 5 -> 100). Each step is either "reach level N" or one landmark craft/kill.
	"road_lv5", "road_lv8", "road_copper_plate", "road_kit_skiff",
	"road_lv12", "road_saddle", "road_iron_sword", "road_lv16", "road_wall_stone",
	"road_kit_sloop", "road_lv17", "road_iron_plate", "road_lv22",
	"road_steel_plate", "road_lv24", "road_kit_steam_car", "road_lv26",
	"road_kit_galleon", "road_lv30", "road_kit_airship", "road_elixir_vigor", "map_explorer",
	"dungeon_clear", "golem_breaker", "road_lv42", "road_wall_royal", "road_lv55",
	"road_mythril_ingot", "road_lv60", "road_mythril_sword", "road_lv65", "road_mythril_plate",
	"road_kill_glacial_wyrm", "road_kill_ember_drake", "road_lv70", "road_titan_blade",
	"road_lv82", "road_aegis_plate", "road_lv90", "road_dragon_plate",
	"road_lv92", "road_dragon_helm", "road_kill_ancient_golem", "road_lv98", "road_dragon_gauntlets",
	"road_lv100", "road_crown_of_origin",
]

var client: GameClient
var data: GameData
var dismissed := false
var current_step := ""
var _title: Label
var _hint: Label
var _bar: ProgressBar
var _close: Button

## Pure helper (unit-tested): the first step in STEPS that is not completed and whose min_level the
## player already has. Returns "" when nothing is left to guide.
static func next_step(states: Dictionary, level: int, defs: Dictionary) -> String:
	for id in STEPS:
		if not defs.has(id):
			continue
		if bool((states.get(id, {}) as Dictionary).get("completed", false)):
			continue
		if int((defs[id] as Dictionary).get("min_level", 1)) > level:
			continue
		return id
	return ""

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Below the shortcut row (quests/build/map/market/equipment sit at y~100); y=92 covered those buttons.
	UiKit.place(self, Vector2(0.5, 0.0), Vector2(0.0, 156.0), Vector2(380.0, 60.0))
	var panel := Panel.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.16, 0.18, 0.72)
	sb.border_color = Color(1.0, 0.82, 0.30, 0.85)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	panel.add_theme_stylebox_override("panel", sb)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(panel)
	_title = UiKit.make_label("", 14, UiKit.GOLD, 3)
	_title.position = Vector2(10.0, 4.0)
	_title.size = Vector2(330.0, 20.0)
	add_child(_title)
	_hint = UiKit.make_label("", 13, Color(0.95, 0.98, 1.0), 3)
	_hint.position = Vector2(10.0, 24.0)
	_hint.size = Vector2(350.0, 20.0)
	_hint.clip_text = true
	add_child(_hint)
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.position = Vector2(10.0, 47.0)
	_bar.size = Vector2(360.0, 8.0)
	add_child(_bar)
	_close = Button.new()
	_close.text = "×"
	_close.flat = true
	_close.focus_mode = Control.FOCUS_NONE
	_close.position = Vector2(350.0, 0.0)
	_close.size = Vector2(28.0, 26.0)
	_close.pressed.connect(func():
		dismissed = true
		visible = false)
	add_child(_close)
	visible = false

func bind(p_client: GameClient, p_data: GameData) -> void:
	client = p_client
	data = p_data
	refresh()

func refresh() -> void:
	if client == null or data == null or dismissed or _title == null:
		return
	var player: Dictionary = client.mirror.players.get(client.player_id, {})
	if player.is_empty():
		return
	var states: Dictionary = player.get("quests", {})
	var defs: Dictionary = data.table("quests")
	current_step = next_step(states, int(player.get("level", 1)), defs)
	if current_step == "":
		visible = false
		return
	var def: Dictionary = defs[current_step]
	var objective: Dictionary = (def.get("objectives", [{}]) as Array)[0]
	var required := maxi(1, int(objective.get("count", 1)))
	var progress := mini(int((states.get(current_step, {}) as Dictionary).get("progress", 0)), required)
	var stage := int(def.get("stage", 1))
	_title.text = "%s %d/8 · %s — %s" % [Localization.tr_key("road.title"), stage, Localization.tr_key("road.stage.%d" % stage), Localization.tr_key(str(def.get("name_key", current_step)))]
	_hint.text = Localization.tr_key("tutorial.hint." + current_step)
	_bar.max_value = required
	_bar.value = progress
	visible = true

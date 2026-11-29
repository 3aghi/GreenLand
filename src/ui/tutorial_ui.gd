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
	"explore_first_heights", "explore_waters_and_caves",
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
var _arrow: Control
var _dist: Label
var camera_yaw := 0.0
var _target := Vector3.INF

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

## Pure helper (unit-tested): nearest world thing that advances this objective (a tree/rock that drops the
## item, or a creature of the kind to hunt). Vector3.INF when the objective has no place to point at.
static func guide_target(objective: Dictionary, defs: GameData, nodes: Dictionary, creatures: Dictionary, from: Vector3) -> Vector3:
	var best := Vector3.INF
	var best_d := INF
	var kind := str(objective.get("type", ""))
	if kind == "gather":
		var item := str(objective.get("item", ""))
		var types := {}
		for nid in defs.table("resource_nodes"):
			var lt: Variant = defs.get_def("loot_tables", str(defs.get_def("resource_nodes", str(nid)).get("loot_table", "")))
			for e in (lt.get("entries", []) if lt is Dictionary else []):
				if e is Dictionary and str(e.get("item", "")) == item: types[str(nid)] = true
		for id in nodes:
			var n: Dictionary = nodes[id]
			if not bool(n.get("alive", true)) or not types.has(str(n.get("type", ""))): continue
			var d := Vector2(n["pos"].x - from.x, n["pos"].z - from.z).length()
			if d < best_d: best_d = d; best = n["pos"]
	elif kind == "kill":
		var cid := str(objective.get("creature", ""))
		for id in creatures:
			var c: Dictionary = creatures[id]
			if str(c.get("type", "")) != cid or float(c.get("hp", 1.0)) <= 0.0: continue
			var d2 := Vector2(c["pos"].x - from.x, c["pos"].z - from.z).length()
			if d2 < best_d: best_d = d2; best = c["pos"]
	return best

## Pure helper: clockwise angle (radians, 0 = straight ahead on screen) from the camera to a world offset.
static func arrow_angle(dx: float, dz: float, yaw: float) -> float:
	return atan2(dx, -dz) + yaw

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
	_arrow = Control.new()
	_arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arrow.position = Vector2(318.0, 24.0)
	_arrow.size = Vector2(20.0, 20.0)
	_arrow.pivot_offset = Vector2(10.0, 10.0)
	_arrow.draw.connect(func():
		_arrow.draw_colored_polygon(PackedVector2Array([Vector2(10, 1), Vector2(18, 18), Vector2(10, 13), Vector2(2, 18)]), UiKit.GOLD))
	_arrow.visible = false
	add_child(_arrow)
	_dist = UiKit.make_label("", 12, UiKit.GOLD, 3)
	_dist.position = Vector2(296.0, 44.0)
	_dist.size = Vector2(64.0, 14.0)
	_dist.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_dist)
	visible = false

func _process(_dt: float) -> void:
	if not visible or _arrow == null: return
	var me: Dictionary = client.mirror.players.get(client.player_id, {}) if client != null else {}
	if _target == Vector3.INF or me.is_empty():
		_arrow.visible = false
		_dist.text = ""
		return
	var pos: Vector3 = me["pos"]
	_arrow.visible = true
	_arrow.rotation = arrow_angle(_target.x - pos.x, _target.z - pos.z, camera_yaw)
	_dist.text = "%d m" % int(Vector2(_target.x - pos.x, _target.z - pos.z).length())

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
	if not def.has("stage"):
		_title.text = "%s — %s" % [Localization.tr_key("tutorial.title"), Localization.tr_key(str(def.get("name_key", current_step)))]
	else:
		_title.text = "%s %d/8 · %s — %s" % [Localization.tr_key("road.title"), stage, Localization.tr_key("road.stage.%d" % stage), Localization.tr_key(str(def.get("name_key", current_step)))]
	_hint.text = Localization.tr_key("tutorial.hint." + current_step)
	_target = guide_target(objective, data, client.mirror.nodes, client.mirror.creatures, player["pos"])
	_hint.size = Vector2(285.0 if _target != Vector3.INF else 350.0, 20.0)
	_bar.max_value = required
	_bar.value = progress
	visible = true

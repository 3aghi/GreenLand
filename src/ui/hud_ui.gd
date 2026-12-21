# STATUS: DONE
# PHASE: 6
# DEPENDS: ui/vitals_ui.gd, ui/hotbar_ui.gd, ui/minimap_ui.gd, ui/action_buttons_ui.gd, ui/round_button.gd
# SPEC: In-game HUD composition for landscape phones. Layout (anchors, 720 px design height, expands in width):
#   top-left  : minimap (clock/temp above, area name, coordinates), mail + peace badges, name/level bar,
#               title bar, round shortcut row (quests, build, map, market, equipment)
#   left      : crafting hammer, pets paw, emote/chat/social column, account id
#   bottom-left: joystick (TouchJoystick, separate node)
#   top-right : FPS (+ ping when online) + health/hunger/thirst rings, pause button
#   right     : ActionButtonsUI cluster
#   bottom    : chat strip + hotbar (10 slots, swap, backpack)
#   See docs/UI_REFERENCE.md for the measured reference layout.
class_name HudUI
extends Control

var client: GameClient
var minimap: MinimapUI
var vitals: VitalsUI
var mount_stamina_bar: MountStaminaUI
var oxygen_bar: OxygenBarUI
var hull_bar: HullUI
var dive_controls: DiveControlsUI
var hotbar: HotbarUI
var action_buttons: ActionButtonsUI
var toast: ToastUI
var dungeon_banner: DungeonBannerUI
var emote_wheel: EmoteWheelUI
var photo_mode: PhotoModeUI

func _on_emote_chosen(id: String) -> void:
	if id == "photo": photo_mode.open()
	else: EventBus.hud_action.emit("emote:" + id)
var name_label: Label
var level_label: Label
var title_label: Label
var id_label: Label
var fps_label: Label
var _arming_until_ms := 0
var ammo_label: Label
var chat_label: Label
var shortcut_row: Array[RoundButton] = []
var camera_yaw_source: CameraRig = null
var peace_button: RoundButton
var peace_text: Label
var tutorial: TutorialUI
var _fps_timer := 0.0
var _last_chat := ""

## Keep the HUD out of notches, rounded corners and the gesture bar (Android landscape).
func _apply_safe_area() -> void:
	var m := PlatformUtils.current_safe_margins(get_viewport().get_visible_rect().size)
	offset_left = m.x
	offset_top = m.y
	offset_right = -m.z
	offset_bottom = -m.w

func _ready() -> void:
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_apply_safe_area()
	get_viewport().size_changed.connect(_apply_safe_area)
	_build_top_left()
	_build_left_dock()
	vitals = VitalsUI.new()
	vitals.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vitals.anchor_left = 0.0
	add_child(vitals)
	mount_stamina_bar = MountStaminaUI.new()
	add_child(mount_stamina_bar)
	oxygen_bar = OxygenBarUI.new()
	add_child(oxygen_bar)
	dive_controls = DiveControlsUI.new()
	add_child(dive_controls)
	hull_bar = HullUI.new()
	add_child(hull_bar)
	var pause := _round("list", 20.0, Vector2(1.0, 0.0), Vector2(-30.0, 104.0), false)
	pause.kind = "pause"
	pause.pressed.connect(func(): EventBus.ui_panel_requested.emit("pause"))
	_build_chat_strip()
	tutorial = TutorialUI.new()
	add_child(tutorial)
	hotbar = HotbarUI.new()
	add_child(hotbar)
	hotbar.backpack_pressed.connect(func(): EventBus.ui_panel_requested.emit("inventory"))
	action_buttons = ActionButtonsUI.new()
	add_child(action_buttons)
	toast = ToastUI.new()
	toast.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(toast)
	dungeon_banner = DungeonBannerUI.new()
	add_child(dungeon_banner)
	emote_wheel = EmoteWheelUI.new()
	add_child(emote_wheel)
	emote_wheel.chosen.connect(_on_emote_chosen)
	photo_mode = PhotoModeUI.new()
	add_child(photo_mode)
	fps_label = UiKit.make_label("FPS", 12, Color(1, 1, 1, 0.8), 3)
	UiKit.place(fps_label, Vector2(1.0, 1.0), Vector2(-40.0, -10.0), Vector2(80.0, 18.0))
	fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	fps_label.visible = false          # the FPS counter now lives in the top-right VitalsUI cluster
	add_child(fps_label)
	ammo_label = UiKit.make_label("", 14, Color(1, 1, 1, 0.95), 3)
	UiKit.place(ammo_label, Vector2(0.5, 1.0), Vector2(-120.0, -138.0), Vector2(240.0, 22.0))
	ammo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ammo_label.visible = false
	add_child(ammo_label)

func _round(kind: String, radius: float, anchor: Vector2, offset: Vector2, style_teal: bool = true) -> RoundButton:
	var b := RoundButton.new()
	b.kind = kind
	b.radius = radius
	if not style_teal:
		b.fill = Color(0.12, 0.16, 0.2, 0.6)
		b.ring = Color(0.8, 0.9, 1.0, 0.7)
	UiKit.place(b, anchor, offset, Vector2.ONE * radius * 2.0)
	add_child(b)
	return b

func _build_top_left() -> void:
	minimap = MinimapUI.new()
	UiKit.place(minimap, Vector2(0.0, 0.0), Vector2(86.0, 100.0), Vector2(164.0, 190.0))
	add_child(minimap)
	minimap.area_name = Localization.tr_key("area.green_island")
	var peace := _round("shield", 17.0, Vector2(0.0, 0.0), Vector2(30.0, 146.0), false)
	peace.icon_color = Color(0.4, 1.0, 0.6)
	peace.caption = ""
	peace.pressed.connect(_on_peace_pressed)
	peace_button = peace
	var peace_label := UiKit.make_label(Localization.tr_key("ui.peace"), 12, Color(0.5, 1.0, 0.65), 3)
	peace_text = peace_label
	UiKit.place(peace_label, Vector2(0.0, 0.0), Vector2(30.0, 176.0), Vector2(60.0, 16.0))
	peace_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(peace_label)
	# name + title bars
	var bar := Panel.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.10, 0.36, 0.44, 0.72)
	sb.set_corner_radius_all(6)
	bar.add_theme_stylebox_override("panel", sb)
	UiKit.place(bar, Vector2(0.0, 0.0), Vector2(310.0, 14.0), Vector2(240.0, 28.0))
	add_child(bar)
	name_label = UiKit.make_label("", 17, Color.WHITE, 4)
	UiKit.place(name_label, Vector2(0.0, 0.0), Vector2(284.0, 14.0), Vector2(190.0, 26.0))
	add_child(name_label)
	level_label = UiKit.make_label("", 17, Color(1.0, 0.95, 0.7), 4)
	level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UiKit.place(level_label, Vector2(0.0, 0.0), Vector2(370.0, 14.0), Vector2(60.0, 26.0))
	add_child(level_label)
	var tbar := Panel.new()
	tbar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb2 := sb.duplicate() as StyleBoxFlat
	sb2.bg_color = Color(0.08, 0.30, 0.38, 0.62)
	tbar.add_theme_stylebox_override("panel", sb2)
	UiKit.place(tbar, Vector2(0.0, 0.0), Vector2(262.0, 45.0), Vector2(144.0, 22.0))
	add_child(tbar)
	title_label = UiKit.make_label(Localization.tr_key("ui.title_survivor"), 14, Color(1.0, 0.95, 0.8), 3)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiKit.place(title_label, Vector2(0.0, 0.0), Vector2(262.0, 45.0), Vector2(140.0, 22.0))
	add_child(title_label)
	var shortcuts := [["quest", "quests", 28.0], ["house", "build", 22.0], ["map", "map", 22.0], ["scales", "market", 22.0], ["armor", "equipment", 22.0]]
	var x := 296.0
	for entry in shortcuts:
		var rad := float(entry[2])
		var b := _round(str(entry[0]), rad, Vector2(0.0, 0.0), Vector2(x, 100.0), true)
		b.pressed.connect(_request.bind(str(entry[1])))
		shortcut_row.append(b)
		x += rad + 26.0 + (6.0 if rad > 25.0 else 0.0)

func _build_left_dock() -> void:
	var hammer := _round("hammer", 34.0, Vector2(0.0, 0.0), Vector2(44.0, 250.0), true)
	hammer.fill = Color(0.12, 0.40, 0.46, 0.85)
	hammer.pressed.connect(_request.bind("crafting"))
	# one button per panel: pets live on the right-hand beasts button, chat on the bottom-left bubble
	var activities := _round("compass", 22.0, Vector2(0.0, 0.0), Vector2(44.0, 322.0), false)
	activities.pressed.connect(_request.bind("activities"))
	var balloon := _round("balloon", 22.0, Vector2(0.0, 1.0), Vector2(44.0, -190.0), true)
	balloon.pressed.connect(func(): emote_wheel.open(OwnerHeroes.selected_id()))
	var chat := _round("chat", 22.0, Vector2(0.0, 1.0), Vector2(44.0, -110.0), true)
	chat.pressed.connect(_request.bind("chat"))
	id_label = UiKit.make_label("", 13, Color(1, 1, 1, 0.8), 3)
	UiKit.place(id_label, Vector2(0.0, 1.0), Vector2(60.0, -22.0), Vector2(110.0, 18.0))
	add_child(id_label)

func _build_chat_strip() -> void:
	var strip := Panel.new()
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.12, 0.1, 0.38)
	sb.set_corner_radius_all(4)
	strip.add_theme_stylebox_override("panel", sb)
	UiKit.place(strip, Vector2(0.5, 1.0), Vector2(-30.0, -104.0), Vector2(560.0, 30.0))
	add_child(strip)
	chat_label = UiKit.make_label("", 14, Color(0.92, 0.98, 1.0), 3)
	UiKit.place(chat_label, Vector2(0.5, 1.0), Vector2(-24.0, -104.0), Vector2(540.0, 26.0))
	add_child(chat_label)

func _request(panel_id: String) -> void:
	if panel_id == "map" and minimap != null:
		minimap.open_full_map()
		return
	EventBus.ui_panel_requested.emit(panel_id)

func bind(p_client: GameClient) -> void:
	client = p_client
	dungeon_banner.bind(client)
	minimap.bind(client)
	vitals.bind(client)
	mount_stamina_bar.bind(client)
	oxygen_bar.bind(client)
	dive_controls.bind(client)
	hull_bar.bind(client)
	tutorial.bind(client, Game.data)
	hotbar.bind(client, Game.data)
	action_buttons.bind(client)
	if not client.event_received.is_connected(_on_event): client.event_received.connect(_on_event)
	id_label.text = "ID %s" % client.player_id.substr(0, 10)
	refresh_clock()
	refresh_player()

## Server toasts carry a localization key + args (args that are themselves keys get translated);
## area toasts (boss phases) only show to players within earshot.
func _show_server_toast(ev: Dictionary) -> void:
	if ev.has("player") and str(ev["player"]) != client.player_id: return
	if ev.has("pos"):
		var me: Dictionary = client.mirror.players.get(client.player_id, {})
		var a: Vector3 = me.get("pos", Vector3.ZERO)
		var b: Vector3 = ev["pos"]
		if Vector2(a.x - b.x, a.z - b.z).length() > 70.0: return
	var args: Array = []
	for a in ev.get("args", []):
		var shown := str(a)
		if a is String and Localization.tr_key(shown) != shown: shown = Localization.tr_key(shown)
		args.append(shown if a is String else a)
	EventBus.toast_requested.emit(str(ev.get("text", "")), args)

func _on_event(ev: Dictionary) -> void:
	var t := str(ev.get("type", ""))
	if t == "EVT_SHOP_OPEN" and str(ev.get("player", "")) == client.player_id:
		EventBus.ui_panel_requested.emit("market:" + str(ev.get("shop_id", "portal_vendor")))
		return
	if t == Ids.EVT_SPYGLASS and str(ev.get("player", "")) == client.player_id:
		var lm := str(ev.get("landmark", ""))
		if lm.is_empty(): EventBus.toast_requested.emit("ui.spyglass_none", [])
		else: EventBus.toast_requested.emit("ui.spyglass_sees", [lm.trim_prefix("lm_").replace("_", " ").capitalize(), int(ev.get("dist", 0)), Localization.tr_key("dir." + str(ev.get("dir", "n")))])
		return
	if t == Ids.EVT_INSTRUMENT and str(ev.get("player", "")) == client.player_id:
		EventBus.toast_requested.emit("ui.instrument_played", [Localization.tr_key(str(Game.data.get_def("items", str(ev.get("item", ""))).get("name_key", ""))), Localization.tr_key("effect." + str(ev.get("effect", "regen")))])
		return
	if t == "EVT_RUNE_TABLE" and str(ev.get("player", "")) == client.player_id:
		EventBus.ui_panel_requested.emit("rune_table")
		return
	if t == "EVT_ANVIL" and str(ev.get("player", "")) == client.player_id:
		EventBus.ui_panel_requested.emit("anvil")
		return
	if t == "EVT_ANVIL_RESULT" and str(ev.get("player", "")) == client.player_id:
		if bool(ev.get("success", false)): EventBus.toast_requested.emit("ui.anvil_ok", [int(ev.get("level", 0))])
		else: EventBus.toast_requested.emit("ui.anvil_fail", [])
		return
	if t == "EVT_MAP_MENU" and str(ev.get("player", "")) == client.player_id:
		EventBus.ui_panel_requested.emit("map_travel")
		return
	if t == Ids.EVT_INVENTORY and str(ev.get("player", "")) == client.player_id:
		refresh_ammo()
		var gained: Dictionary = ev.get("gained", {})
		for item_id in gained:
			var def := Game.data.get_def("items", str(item_id))
			var item_name := Localization.tr_key(str(def.get("name_key", item_id)))
			EventBus.toast_requested.emit("ui.gathered_item", [item_name, int(gained[item_id]), ItemIcons.kind_for(str(item_id), str(def.get("category", "material")))])
	elif t == "treasure_found" and str(ev.get("player", "")) == client.player_id:
		EventBus.toast_requested.emit("ui.treasure_found", [])
	elif t == "pet_expedition_started" and str(ev.get("player", "")) == client.player_id:
		EventBus.toast_requested.emit("ui.expedition_started", [])
	if t == Ids.EVT_TIME: refresh_clock()
	elif t == Ids.EVT_LEVEL_UP:
		if str(ev.get("player", "")) == client.player_id:
			EventBus.toast_requested.emit("ui.level_up", [int(ev.get("level", 1))])
			refresh_player()
	elif t == Ids.EVT_XP:
		refresh_player()
	elif t == Ids.EVT_ITEM_BROKEN:
		EventBus.toast_requested.emit("ui.item_broken", [Localization.tr_key("item.%s" % str(ev.get("item", "")))])
	elif t == Ids.EVT_PLAYER_DIED:
		if str(ev.get("player", "")) == client.player_id:
			EventBus.toast_requested.emit("ui.you_died", [int(ev.get("coins_lost", 0))])
	elif t == Ids.EVT_BEACON_MENU:
		if str(ev.get("player", "")) == client.player_id:
			EventBus.beacon_menu_requested.emit(ev.get("beacons", []), str(ev.get("from", "")))
	elif t == Ids.EVT_EQUIPMENT and str(ev.get("player", "")) == client.player_id:
		refresh_ammo()
	elif t == "toast":
		_show_server_toast(ev)
	elif t == Ids.EVT_STRUCTURE_MENU:
		if str(ev.get("player", "")) == client.player_id: EventBus.structure_menu_requested.emit(str(ev.get("structure", "")))
	elif t == Ids.EVT_STORAGE_OPEN:
		if str(ev.get("player", "")) == client.player_id:
			var chest: Dictionary = client.mirror.structures.get(str(ev.get("structure", "")), {})
			if not chest.is_empty(): chest["inv"] = ev.get("inv", {})
			EventBus.storage_menu_requested.emit(str(ev.get("structure", "")))
	elif t == Ids.EVT_PLAYER_STATE:
		var pf: Dictionary = ev.get("fields", {})
		if str(ev.get("player", "")) == client.player_id and pf.has("pvp_arming"):
			var secs := float(pf["pvp_arming"])
			_arming_until_ms = Time.get_ticks_msec() + int(secs * 1000.0) if secs > 0.0 else 0
			EventBus.toast_requested.emit("toast.pvp_arming_started" if secs > 0.0 else "toast.pvp_cancelled", [])
		if str(ev.get("player", "")) == client.player_id and (pf.has("pvp") or pf.has("pvp_arming")):
			_refresh_pvp_badge()
	elif t == Ids.EVT_PET_LEVEL:
		var pet: Dictionary = client.mirror.creatures.get(str(ev.get("creature", "")), {})
		if str(pet.get("owner", "")) == client.player_id:
			var pname := Localization.tr_key(str(Game.data.get_def("creatures", str(pet.get("type", ""))).get("name_key", "")))
			EventBus.toast_requested.emit("ui.pet_level", [pname, int(ev.get("level", 1))])
	elif t == Ids.EVT_DISCOVERED:
		if str(ev.get("player", "")) == client.player_id and str(ev.get("discovery", "")).begins_with("beacon:"):
			EventBus.toast_requested.emit("ui.beacon_found", [])
	elif t == "world_event":
		if str(ev.get("player", "")) == client.player_id:
			EventBus.toast_requested.emit("ui.world_event", [Localization.tr_key("event.%s.%s" % [str(ev.get("event", "")), str(ev.get("phase", "start"))])])
	elif t == "loot_taken" and str(ev.get("player", "")) == client.player_id:
		var parts: Array = []
		for item_id in ev.get("items", {}):
			parts.append("%d× %s" % [int(ev["items"][item_id]), Localization.tr_key(str(Game.data.get_def("items", str(item_id)).get("name_key", item_id)))])
		EventBus.toast_requested.emit("ui.loot_taken", [", ".join(parts)])
	elif t == "creature_phase":
		var boss: Dictionary = client.mirror.creatures.get(str(ev.get("creature", "")), {})
		var me: Dictionary = client.mirror.players.get(client.player_id, {})
		if not boss.is_empty() and not me.is_empty() and (boss.get("pos", Vector3.ZERO) as Vector3).distance_to(me.get("pos", Vector3.ZERO)) < 60.0:
			EventBus.toast_requested.emit("creature.phase_%d" % int(ev.get("phase", 2)), [])
	elif t == "daily_assigned" and str(ev.get("player", "")) == client.player_id:
		EventBus.toast_requested.emit("ui.daily_assigned", [])
	elif t == "daily_done" and str(ev.get("player", "")) == client.player_id:
		EventBus.toast_requested.emit("ui.daily_done", [])
	elif t == "daily_streak" and str(ev.get("player", "")) == client.player_id:
		EventBus.toast_requested.emit("ui.daily_streak", [int(ev.get("streak", 0))])
	elif t == "codex_entry" and str(ev.get("player", "")) == client.player_id:
		EventBus.toast_requested.emit("ui.codex_entry", [])
	elif t == "codex_milestone" and str(ev.get("player", "")) == client.player_id:
		EventBus.toast_requested.emit("ui.codex_milestone", [int(ev.get("pct", 0))])
	elif t == Ids.EVT_CHAT:
		chat_label.text = "%s: %s" % [str(ev.get("name", "")), str(ev.get("text", ""))]

## How a region's recommended levels compare with the player's: "easy", "fair" or "danger".
static func region_danger(player_level: int, lmin: int, lmax: int) -> String:
	if player_level >= lmax + 4: return "easy"
	if lmin > player_level + 4: return "danger"
	return "fair"

var _last_region := "*"

## Shows "Whisper Pines · Lv 6-14" in the minimap caption and announces each new region with a warning when it is far above the player.
func _update_region(me: Dictionary) -> void:
	if not me.has("pos") or client == null: return
	var p: Vector3 = me["pos"]
	var rid := TerrainSampler.region_at(int(client.mirror.world_seed), p.x, p.z) if int(me.get("map_id", 1)) == 1 else ""
	if rid == _last_region: return
	_last_region = rid
	if rid == "":
		return
	var lv := TerrainSampler.region_level_range(rid)
	var rname := Localization.tr_key("region." + rid)
	minimap.area_name = "%s · %s %d-%d" % [rname, Localization.tr_key("ui.lv"), lv.x, lv.y]
	var danger := region_danger(int(me.get("level", 1)), lv.x, lv.y)
	EventBus.toast_requested.emit("ui.region_" + danger, [rname, lv.x, lv.y])

## Shows the ammo the equipped bow will fire next ("Silver Arrow x12"); red "no ammo" when the backpack has none it can use.
func refresh_ammo() -> void:
	if client == null or ammo_label == null: return
	var me: Dictionary = client.mirror.players.get(client.player_id, {})
	var weapon: Dictionary = Game.data.get_def("items", str(me.get("equip", {}).get("weapon", "")))
	ammo_label.visible = bool(weapon.get("ranged", false))
	if not ammo_label.visible: return
	var ammo_id := CombatSystem.pick_ammo_from(Game.data, me.get("inv", {}), weapon)
	if ammo_id.is_empty():
		ammo_label.text = Localization.tr_key("ui.no_ammo")
		ammo_label.add_theme_color_override("font_color", Color(1.0, 0.45, 0.4))
		return
	var def := Game.data.get_def("items", ammo_id)
	ammo_label.text = "%s ×%d" % [Localization.tr_key(str(def.get("name_key", ammo_id))), int(me["inv"].get(ammo_id, 0))]
	ammo_label.add_theme_color_override("font_color", ProjectileView.tint_for(ammo_id).lightened(0.3))

func refresh_player() -> void:
	if client == null: return
	refresh_ammo()
	var me: Dictionary = client.mirror.players.get(client.player_id, {})
	name_label.text = str(me.get("name", ""))
	# bind() can run before the player id is known (label stayed "ID"), so keep it in sync here too.
	if client.player_id != "":
		id_label.text = "ID %s" % client.player_id.substr(0, 10)
	var mid := int(me.get("map_id", 1))
	level_label.text = Localization.tr_key("ui.level_map") % [int(me.get("level", 1)), mid]
	if minimap != null:
		var mdef: Dictionary = Game.data.get_def("maps", str(mid))
		if _last_region == "*" or _last_region == "" or mid != 1: minimap.area_name = str(mdef.get("display_name", "Map %d" % mid))
		_update_region(me)

func refresh_clock() -> void:
	if client == null: return
	var hour := int(client.mirror.hour)
	var minute := int((client.mirror.hour - float(hour)) * 60.0)
	minimap.clock_text = "%02d:%02d" % [hour, minute]
	# Cosmetic temperature curve (coolest 04:00, warmest 15:00). Not a simulation value.
	minimap.temp_text = "%d°C" % int(round(16.0 + 7.0 * sin((client.mirror.hour - 9.0) / 24.0 * TAU)))
	refresh_player()

func _process(delta: float) -> void:
	if camera_yaw_source != null and is_instance_valid(camera_yaw_source):
		minimap.camera_yaw = camera_yaw_source.yaw
		if tutorial != null: tutorial.camera_yaw = camera_yaw_source.yaw
	if _arming_until_ms > 0 and peace_text != null:
		var left := int(ceil(float(_arming_until_ms - Time.get_ticks_msec()) / 1000.0))
		if left <= 0: _arming_until_ms = 0
		else:
			peace_text.text = Localization.tr_key("ui.pvp_arming") % left if "%d" in Localization.tr_key("ui.pvp_arming") else Localization.tr_key("ui.pvp_arming").format([left])
			peace_text.add_theme_color_override("font_color", Color(1.0, 0.75, 0.3))
	_fps_timer += delta
	if _fps_timer >= 0.5:
		_fps_timer = 0.0
		fps_label.text = "FPS %d" % int(Engine.get_frames_per_second())
		if tutorial != null: tutorial.refresh()
		if hotbar != null: hotbar.refresh()   # cheap; also covers the initial snapshot that arrives without an event
		refresh_player()

func _exit_tree() -> void:
	if client != null and client.event_received.is_connected(_on_event): client.event_received.disconnect(_on_event)

func _on_peace_pressed() -> void:
	if client == null or not client.connected: return
	var me: Dictionary = client.mirror.players.get(client.player_id, {})
	var min_level := int(Game.data.get_def("progression", "pvp").get("min_level", 10))
	var now_on := bool(me.get("pvp", false)) or _arming_until_ms > 0       # pressing during the countdown cancels it
	if not now_on and int(me.get("level", 1)) < min_level:
		EventBus.toast_requested.emit("ui.pvp_locked", [min_level])
		return
	client.send_command({"type": Ids.CMD_SET_PVP, "enabled": not now_on})

func _refresh_pvp_badge() -> void:
	if peace_button == null or client == null: return
	var me: Dictionary = client.mirror.players.get(client.player_id, {})
	var pvp := bool(me.get("pvp", false))
	if pvp: _arming_until_ms = 0
	peace_button.kind = "shield_x" if pvp else "shield"
	peace_button.icon_color = Color(1.0, 0.4, 0.35) if pvp else Color(0.4, 1.0, 0.6)
	peace_button.queue_redraw()
	if peace_text != null:
		peace_text.text = Localization.tr_key("ui.chaos" if pvp else "ui.peace")
		peace_text.add_theme_color_override("font_color", Color(1.0, 0.45, 0.4) if pvp else Color(0.5, 1.0, 0.65))
	if _arming_until_ms > 0 and not pvp: return
	EventBus.toast_requested.emit("ui.pvp_on" if pvp else "ui.pvp_off", [])

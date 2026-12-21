# STATUS: DONE
# PHASE: 1
# DEPENDS: core/game.gd, ui/main_menu_ui.gd, client/world_view.gd
# SPEC: Runtime flow for main menu, offline world, loading, gameplay and pause/save.
class_name AppFlow
extends Node

var menu_root: Control
var game_root: Node3D
var world_view: WorldView
var camera_rig: CameraRig
var sky_view: SkyView
var water_view: WaterView
var underwater_view: UnderwaterView
var vfx_manager: VfxManager
var controller: PlayerController
var joystick: TouchJoystick
var actions: HudUI
var streamer: ChunkStreamer
var weather_view: WeatherView
var audio_manager: AudioManager
var music_director: MusicDirector
var sfx_director: SfxDirector
var autosave: Autosave
var status_label: Label
var build_menu: BuildMenuUI
var build_ghost: BuildGhost
var inventory_panel: InventoryUI
var market_panel: MarketUI
var pets_panel: PetsUI
var quest_panel: QuestUI
var equipment_panel: EquipmentUI
var world_map_panel: WorldMapUI
var activities_panel: WorldActivitiesUI
var chat_panel: ChatUI
var lobby_panel: LobbyUI
var lan_code_ui: LanSessionCodeUI
var _continue_snapshot: Dictionary = {}
var _applied_graphics_quality := ""

func _ready() -> void:
	PlatformUtils.apply_mobile_defaults()
	UiKit.reset()
	get_window().theme = UIThemeBuilder.build()      # one theme (with the Persian-capable font) for every panel
	EventBus.ui_panel_requested.connect(_on_panel_requested)
	EventBus.beacon_menu_requested.connect(open_beacon_menu)
	EventBus.storage_menu_requested.connect(open_storage_menu)
	EventBus.structure_menu_requested.connect(open_structure_menu)
	Localization.set_language(str(SettingsStore.get_value("general", "language", "fa")))
	EventBus.language_changed.connect(_on_language_changed)
	_show_menu()

func _on_language_changed() -> void:
	if menu_root != null and is_instance_valid(menu_root) and menu_root.is_inside_tree():
		_show_menu()          # the lobby is rebuilt in the new language
		return
	var old := find_child("Modal_SettingsUI", true, false)
	if old != null:
		old.queue_free()
		_open_settings()      # reopen so the settings panel itself switches language
	EventBus.toast_requested.emit("settings.language_restart", [])   # the HUD is built once: restart applies it fully

func _show_menu() -> void:
	_clear_root()
	menu_root = MainMenuUI.new()
	menu_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(menu_root)
	menu_root.new_game_requested.connect(_start_new_game)
	menu_root.continue_requested.connect(_continue_game)
	menu_root.settings_requested.connect(_open_settings)
	menu_root.lan_requested.connect(_open_lobby)
	menu_root.online_requested.connect(_open_online)


func _start_new_game(player_name: String) -> void:
	SettingsStore.set_value("player", "name", player_name)
	_start_world({})

func _continue_game() -> void:
	_start_world(SaveSystem.load_world("autosave"))

func _start_world(snapshot: Dictionary) -> void:
	_clear_root()
	Game.start_single_player(str(SettingsStore.get_value("player", "name", "Player")), snapshot, OwnerHeroes.gender_of(OwnerHeroes.selected_id(), str(SettingsStore.get_value("character", "gender", "male"))), CharacterLook.current_packed())
	if snapshot.is_empty():
		Game.host.sim.world.world_seed = randi()
		Game.host.sim.rng.seed = Game.host.sim.world.world_seed
		WorldGenerator.generate_initial(Game.host.sim)
	var loading := _begin_loading()
	_setup_game_scene(Game.host.sim.world.world_seed)
	Game.client.welcomed.connect(_on_welcomed.bind(loading), CONNECT_ONE_SHOT)

func _start_connected_world() -> void:
	_clear_root()
	var loading := _begin_loading()
	Game.client.welcomed.connect(_on_lan_welcomed.bind(loading), CONNECT_ONE_SHOT)
	Game.client.disconnected.connect(_on_connection_lost, CONNECT_ONE_SHOT)
	Game.client.kicked.connect(_on_connection_kicked, CONNECT_ONE_SHOT)

func _begin_loading() -> LoadingUI:
	game_root = Node3D.new()
	game_root.name = "Gameplay"
	add_child(game_root)
	var loading := LoadingUI.new()
	loading.name = "Loading"
	loading.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(loading)
	status_label = Label.new()
	status_label.text = Localization.tr_key("ui.connecting")
	status_label.position = Vector2(16, 16)
	add_child(status_label)
	return loading

func _setup_game_scene(world_seed: int) -> void:
	world_view = WorldView.new()
	game_root.add_child(world_view)
	world_view.bind(Game.client)
	var landmark_view := LandmarkView.new()       # settlements / ruins / mines / arenas of the canonical world
	landmark_view.name = "Landmarks"
	game_root.add_child(landmark_view)
	landmark_view.setup(world_seed)
	camera_rig = CameraRig.new()
	game_root.add_child(camera_rig)
	camera_rig.sensitivity_multiplier = float(SettingsStore.get_value("controls", "camera_sensitivity", 1.0))
	# A diver's camera collides with the seabed instead of the (flat, higher) terrain sheet.
	camera_rig.terrain_height = func(x: float, z: float) -> float:
		var me: Dictionary = Game.client.mirror.players.get(Game.client.player_id, {}) if Game.client != null else {}
		return Seabed.height_at(world_seed, x, z) if bool(me.get("diving", false)) else TerrainSampler.height_at(world_seed, x, z)
	sky_view = SkyView.new()
	game_root.add_child(sky_view)
	sky_view.bind(Game.client, camera_rig.camera)
	water_view = WaterView.new()
	game_root.add_child(water_view)
	water_view.bind(camera_rig.camera)
	vfx_manager = VfxManager.new()
	game_root.add_child(vfx_manager)
	vfx_manager.bind(Game.client)
	streamer = ChunkStreamer.new()
	game_root.add_child(streamer)
	var quality := _selected_graphics_quality()
	var profile := GraphicsQuality.profile_for(quality)
	streamer.configure(world_seed, camera_rig.camera, int(profile["view_radius"]), quality)
	underwater_view = UnderwaterView.new()
	game_root.add_child(underwater_view)
	underwater_view.bind(Game.client, camera_rig, sky_view, streamer, world_view)
	weather_view = WeatherView.new()
	game_root.add_child(weather_view)
	weather_view.bind(Game.client)
	audio_manager = AudioManager.new()
	game_root.add_child(audio_manager)
	music_director = MusicDirector.new()
	game_root.add_child(music_director)
	music_director.bind(audio_manager, Game.client, world_seed)
	sfx_director = SfxDirector.new()
	game_root.add_child(sfx_director)
	sfx_director.bind(audio_manager, Game.client)
	autosave = Autosave.new()
	autosave.enabled = Game.mode == Game.Mode.SINGLE_PLAYER or Game.mode == Game.Mode.LAN_HOST
	game_root.add_child(autosave)
	joystick = TouchJoystick.new()
	joystick.left_handed = bool(SettingsStore.get_value("controls", "left_handed", false))
	joystick.name = "Joystick"
	add_child(joystick)
	actions = HudUI.new()
	actions.name = "Hud"
	add_child(actions)
	actions.camera_yaw_source = camera_rig
	var finder := InteractionFinder.new()
	finder.client = Game.client
	finder.terrain_height = func(x: float, z: float) -> float: return TerrainSampler.height_at(world_seed, x, z)
	game_root.add_child(finder)
	actions.bind(Game.client)
	WorldMapUI.prewarm(Game.client, get_viewport().get_visible_rect().size * 0.94 - Vector2(20, 120))
	actions.action_buttons.bind(Game.client, finder)
	chat_panel = ChatUI.new()
	chat_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(chat_panel)
	chat_panel.bind(Game.client)
	chat_panel.hide()
	_apply_graphics_quality(quality)

func _on_lan_welcomed(pid: String, loading: LoadingUI) -> void:
	_setup_game_scene(Game.client.mirror.world_seed)
	_on_welcomed(pid, loading)

func _on_connection_lost() -> void:
	if Game.mode == Game.Mode.LAN_CLIENT or Game.mode == Game.Mode.LAN_HOST or Game.mode == Game.Mode.ONLINE_CLIENT:
		Game.stop()
		_show_menu()

func _on_connection_kicked(_reason: String) -> void:
	_on_connection_lost()

var _loading_ui: LoadingUI = null
var _loading_since_ms := 0

func _on_welcomed(pid: String, loading: LoadingUI) -> void:
	# Keep the loading screen up until the ground around the player exists (see _process), so the world never "rises" in view.
	_loading_ui = loading if is_instance_valid(loading) else null
	_loading_since_ms = Time.get_ticks_msec()
	if _loading_ui != null: _loading_ui.set_progress(25.0, "loading.world")
	world_view.bind(Game.client)
	weather_view.set_weather(str(Game.client.mirror.flags.get("weather", "clear")))
	var view := world_view.get_player_view(pid)
	controller = PlayerController.new()
	game_root.add_child(controller)
	controller.bind(Game.client, camera_rig, joystick, view)
	controller.sprint_changed.connect(actions.action_buttons.set_sprint_active)
	actions.refresh_player()
	if status_label != null: status_label.queue_free()
	if Game.mode == Game.Mode.LAN_HOST:
		_show_lan_session_code()

func _process(_delta: float) -> void:
	UiKit.blocked = _has_modal()
	if _loading_ui != null:
		if not is_instance_valid(_loading_ui):
			_loading_ui = null
		else:
			var frac := streamer.ready_fraction() if is_instance_valid(streamer) else 1.0
			_loading_ui.set_progress(25.0 + 75.0 * frac, "loading.world")
			var waited := Time.get_ticks_msec() - _loading_since_ms
			if (frac >= 1.0 and waited > 700) or waited > 15000:
				_loading_ui.queue_free()
				_loading_ui = null
	if game_root != null and is_instance_valid(game_root):
		var quality := _selected_graphics_quality()
		if quality != _applied_graphics_quality:
			_apply_graphics_quality(quality)
	if build_ghost != null and is_instance_valid(build_ghost) and controller != null:
		var forward := Basis(Vector3.UP, controller.facing_yaw) * Vector3(0.0, 0.0, -1.0)
		build_ghost.update_preview(controller.predicted_position + forward * 4.0)

func _show_lan_session_code() -> void:
	if lan_code_ui != null and is_instance_valid(lan_code_ui):
		lan_code_ui.queue_free()
	lan_code_ui = LanSessionCodeUI.new()
	lan_code_ui.name = "LanSessionCode"
	add_child(lan_code_ui)
	var code := ""
	for raw_ip in IP.get_local_addresses():
		var address := str(raw_ip)
		if ":" in address or address.begins_with("127.") or address.begins_with("169.254."):
			continue
		if address.is_valid_ip_address():
			code = "GL1|%s|%d" % [address, int(SettingsStore.get_value("lan", "port", 47778))]
			break
	lan_code_ui.configure(code)

func _selected_graphics_quality() -> String:
	var fallback_index := clampi(PlatformUtils.performance_tier(), 0, 2)
	var quality_index := clampi(int(SettingsStore.get_value("graphics", "quality_index", fallback_index)), 0, 2)
	var fallback: String = ["low", "medium", "high"][quality_index]
	return GraphicsQuality.normalise(str(SettingsStore.get_value("graphics", "quality", fallback)))

func _apply_graphics_quality(level: String) -> void:
	var quality := GraphicsQuality.normalise(level)
	if is_instance_valid(sky_view):
		sky_view.set_quality(quality)
	if is_instance_valid(weather_view):
		weather_view.set_quality(quality)
	if is_instance_valid(vfx_manager):
		vfx_manager.set_quality(quality)
	if is_instance_valid(streamer):
		streamer.set_quality(quality)
	if is_instance_valid(world_view):
		world_view.set_graphics_quality(quality)
	_applied_graphics_quality = quality

## True while a full panel (inventory, market, pause, ...) is open, so the joystick and HUD buttons ignore touches.
func _has_modal() -> bool:
	for child in get_children():
		if child is Control and (child as Control).visible and (child.is_in_group("modal_panel") or child == chat_panel):
			return true
	return false

## Wraps a panel content Control in a centred, styled, closable window. The wrapper frees itself when the
## content is freed and follows the content's visibility.
func _present(content: Control, panel_size: Vector2) -> Control:
	var wrapper := Panel.new()
	wrapper.name = "Modal_" + content.get_class()
	wrapper.add_to_group("modal_panel")
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.10, 0.14, 0.94)
	sb.border_color = Color(0.45, 0.85, 0.8, 0.8)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(14)
	wrapper.add_theme_stylebox_override("panel", sb)
	wrapper.anchor_left = 0.5
	wrapper.anchor_right = 0.5
	wrapper.anchor_top = 0.5
	wrapper.anchor_bottom = 0.5
	# Keep clear of the hotbar along the bottom edge: cap the height and lift the panel a little (phone aspect is short).
	var vp_h := get_viewport().get_visible_rect().size.y
	var panel_h := minf(panel_size.y, maxf(240.0, vp_h - 140.0)) if vp_h > 0.0 else panel_size.y
	var lift := 36.0 if vp_h > 0.0 and vp_h < 900.0 else 0.0
	var half := Vector2(panel_size.x * 0.5, panel_h * 0.5)
	wrapper.offset_left = -half.x
	wrapper.offset_right = half.x
	wrapper.offset_top = -half.y - lift
	wrapper.offset_bottom = half.y - lift
	add_child(wrapper)
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.offset_left = 14.0
	content.offset_top = 12.0
	content.offset_right = -14.0
	content.offset_bottom = -12.0
	wrapper.add_child(content)
	content.tree_exited.connect(wrapper.queue_free)
	content.visibility_changed.connect(func(): wrapper.visible = content.visible)
	return wrapper

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and Game.mode == Game.Mode.SINGLE_PLAYER:
		_pause_game()

func _on_panel_requested(panel_id: String) -> void:
	if panel_id.begins_with("market:"):
		_open_market(panel_id.get_slice(":", 1))
		return
	if panel_id == "magic_draw":
		_open_magic_draw()
		return
	if panel_id == "map_travel":
		_open_map_travel()
		return
	match panel_id:
		"pause": _pause_game()
		"build": _open_build_menu()
		"inventory": _open_inventory()
		"market": _open_market("harbor_trader")
		"player_market": _open_player_market()
		"residents": _open_residents()
		"pets": _open_pets()
		"rune_table": _open_rune_table()
		"anvil": _open_anvil()
		"quests": _open_quests()
		"equipment": _open_equipment()
		"map": _open_world_map()
		"codex": _open_codex()
		"chat": _toggle_chat()
		"crafting": _open_crafting()
		"skills": _open_skills()
		"activities": _open_activities()

func _open_build_menu() -> void:
	if Game.client == null: return
	if build_menu != null and is_instance_valid(build_menu): build_menu.queue_free()
	build_menu = BuildMenuUI.new()
	build_menu.building_selected.connect(_begin_build)
	_present(build_menu, Vector2(460, 520))
	build_menu.bind(Game.data)

func _begin_build(building_id: String) -> void:
	if build_menu != null: build_menu.hide()
	if build_ghost != null and is_instance_valid(build_ghost): build_ghost.queue_free()
	build_ghost = BuildGhost.new()
	game_root.add_child(build_ghost)
	build_ghost.bind(Game.client)
	build_ghost.set_building(building_id)
	var controls := HBoxContainer.new()
	controls.name = "PlacementControls"
	UiKit.place(controls, Vector2(0.5, 0.0), Vector2(0.0, 50.0), Vector2(300.0, 56.0))
	add_child(controls)
	var rotate := Button.new()
	rotate.text = Localization.tr_key("ui.rotate")
	rotate.pressed.connect(build_ghost.rotate_piece)
	controls.add_child(rotate)
	var confirm := Button.new()
	confirm.text = Localization.tr_key("ui.place")
	confirm.pressed.connect(func():
		if build_ghost.confirm():
			build_ghost.queue_free()
			build_ghost = null
			controls.queue_free()
	)
	controls.add_child(confirm)
	var cancel := Button.new()
	cancel.text = Localization.tr_key("ui.cancel")
	cancel.pressed.connect(_cancel_build.bind(controls))
	controls.add_child(cancel)

func _cancel_build(controls: Control) -> void:
	if build_ghost != null and is_instance_valid(build_ghost): build_ghost.queue_free()
	build_ghost = null
	controls.queue_free()
	if build_menu != null and is_instance_valid(build_menu): build_menu.show()

func _open_settings() -> void:
	var panel := SettingsUI.new()
	_present(panel, Vector2(440, 560))

func _open_magic_draw() -> void:
	if Game.client == null: return
	var panel := MagicDrawUI.new()
	_present(panel, Vector2(440, 500))
	panel.bind(Game.client)

func _open_map_travel() -> void:
	if Game.client == null: return
	var panel := MapTravelUI.new()
	_present(panel, Vector2(420, 560))
	panel.bind(Game.client)

func _open_market(shop_id: String = "harbor_trader") -> void:
	if Game.client == null: return
	market_panel = MarketUI.new()
	_present(market_panel, Vector2(500, 580))
	market_panel.bind(Game.client, Game.data, shop_id)

func _open_residents() -> void:
	if Game.client == null: return
	var panel := ResidentsUI.new()
	var viewport_size := get_viewport().get_visible_rect().size
	_present(panel, Vector2(minf(520.0, viewport_size.x * 0.94), minf(620.0, viewport_size.y * 0.94)))
	panel.bind(Game.client)

func _open_player_market() -> void:
	if Game.client == null: return
	var panel := OnlineMarketUI.new()
	var viewport_size := get_viewport().get_visible_rect().size
	_present(panel, Vector2(minf(560.0, viewport_size.x * 0.94), minf(640.0, viewport_size.y * 0.94)))
	panel.bind(Game.client, Game.data)

func _open_rune_table() -> void:
	if Game.client == null: return
	var panel := RuneTableUI.new()
	_present(panel, Vector2(480, 520))
	panel.bind(Game.client)

func _open_anvil() -> void:
	if Game.client == null: return
	var panel := AnvilUI.new()
	_present(panel, Vector2(480, 520))
	panel.bind(Game.client)

func _open_pets() -> void:
	if Game.client == null: return
	pets_panel = PetsUI.new()
	_present(pets_panel, Vector2(860, 610))
	pets_panel.bind(Game.client)


func _open_activities() -> void:
	if Game.client == null: return
	activities_panel = WorldActivitiesUI.new()
	var viewport_size := get_viewport().get_visible_rect().size
	_present(activities_panel, Vector2(minf(520.0, viewport_size.x * 0.92), minf(640.0, viewport_size.y * 0.92)))
	activities_panel.bind(Game.client)

func _open_skills() -> void:
	if Game.client == null: return
	var panel := SkillsUI.new()
	_present(panel, Vector2(520, 460))
	panel.bind(Game.client)

func open_structure_menu(structure_id: String) -> void:
	if Game.client == null: return
	var panel := StructureMenuUI.new()
	_present(panel, Vector2(420, 360))
	panel.bind(Game.client, Game.data, structure_id)

func open_storage_menu(structure_id: String) -> void:
	if Game.client == null: return
	var panel := StorageUI.new()
	_present(panel, Vector2(520, 560))
	panel.bind(Game.client, Game.data, structure_id)

func open_beacon_menu(beacons: Array, from_id: String) -> void:
	if Game.client == null: return
	var panel := BeaconUI.new()
	_present(panel, Vector2(420, 380))
	panel.bind(Game.client, beacons, from_id)

func _open_quests() -> void:
	if Game.client == null: return
	quest_panel = QuestUI.new()
	_present(quest_panel, Vector2(460, 520))
	quest_panel.bind(Game.client, Game.data)

func _open_online() -> void:
	var panel := ServerBrowserUI.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(panel)
	panel.session_started.connect(_start_connected_world, CONNECT_ONE_SHOT)

func _open_lobby() -> void:
	if lobby_panel != null and is_instance_valid(lobby_panel): lobby_panel.queue_free()
	lobby_panel = LobbyUI.new()
	lobby_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(lobby_panel)
	lobby_panel.session_started.connect(_start_connected_world, CONNECT_ONE_SHOT)

func _toggle_chat() -> void:
	if chat_panel != null: chat_panel.visible = not chat_panel.visible

func _open_codex() -> void:
	if Game.client == null: return
	var codex := CodexUI.new()
	_present(codex, get_viewport().get_visible_rect().size * 0.9)
	codex.bind(Game.client)

func _open_world_map() -> void:
	if Game.client == null: return
	world_map_panel = WorldMapUI.new()
	_present(world_map_panel, get_viewport().get_visible_rect().size * 0.94)
	world_map_panel.bind(Game.client)

func _open_equipment() -> void:
	if Game.client == null: return
	equipment_panel = EquipmentUI.new()
	_present(equipment_panel, Vector2(460, 540))
	equipment_panel.bind(Game.client, Game.data)

func _open_inventory() -> void:
	if Game.client == null: return
	if inventory_panel != null and is_instance_valid(inventory_panel): inventory_panel.queue_free()
	inventory_panel = InventoryUI.new()
	_present(inventory_panel, Vector2(820, 610))
	inventory_panel.bind(Game.client, Game.data)

func _open_crafting() -> void:
	if Game.client == null: return
	var panel := VBoxContainer.new()
	var title := Label.new()
	title.text = Localization.tr_key("ui.crafting")
	title.add_theme_font_size_override("font_size", 22)
	panel.add_child(title)
	var crafting := CraftingUI.new()
	crafting.size_flags_vertical = Control.SIZE_EXPAND_FILL
	crafting.custom_minimum_size = Vector2(0, 420)
	panel.add_child(crafting)
	var close := Button.new()
	close.text = Localization.tr_key("ui.close")
	close.pressed.connect(panel.queue_free)
	panel.add_child(close)
	_present(panel, Vector2(500, 580))
	crafting.bind(Game.client)

func _pause_game() -> void:
	if get_node_or_null("PausePanel") != null: return
	var column := VBoxContainer.new()
	column.name = "PausePanelContent"
	var wrapper := _present(column, Vector2(300, 220))
	wrapper.name = "PausePanel"
	var panel: Control = wrapper
	var resume := Button.new()
	resume.text = Localization.tr_key("ui.resume")
	resume.pressed.connect(column.queue_free)
	column.add_child(resume)
	var save := Button.new()
	save.text = Localization.tr_key("ui.save_game")
	save.pressed.connect(_save_game)
	column.add_child(save)
	var home := Button.new()
	home.text = Localization.tr_key("ui.back_menu")
	home.pressed.connect(_return_to_menu)
	column.add_child(home)

func _save_game() -> void:
	Game.save_current()
	EventBus.toast_requested.emit("ui.saved", [])

func _return_to_menu() -> void:
	Game.save_current()
	Game.stop()
	_show_menu()

func _clear_root() -> void:
	for child in get_children(): child.queue_free()
	build_menu = null
	build_ghost = null
	inventory_panel = null
	market_panel = null
	pets_panel = null
	quest_panel = null
	equipment_panel = null
	world_map_panel = null
	chat_panel = null
	lobby_panel = null
	menu_root = null
	game_root = null
	world_view = null
	lan_code_ui = null

func _exit_tree() -> void:
	if EventBus.ui_panel_requested.is_connected(_on_panel_requested): EventBus.ui_panel_requested.disconnect(_on_panel_requested)

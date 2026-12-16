# STATUS: DONE
# PHASE: 9
# DEPENDS: client/character_builder.gd, core/settings_store.gd
# SPEC: Responsive fantasy character lobby: the owner's sky-island artwork as a living backdrop, a 3D stage with the
#   selectable hero (custom character or a ready-made 3D hero, swipe to turn, arrows to switch) and touch-first buttons.
# Immersive character lobby inspired by premium fantasy MMO character-selection screens.
# Uses the game's own procedural character rig; all controls remain native and touch-friendly.
class_name MainMenuUI
extends Control

signal new_game_requested(player_name: String)
signal continue_requested
signal settings_requested
signal lan_requested
signal online_requested

var name_input: LineEdit
var gender_select: OptionButton
var outfit_select: OptionButton
var preview_viewport: SubViewport
var wardrobe_box: VBoxContainer
var preview_character: Node3D
var lobby_ambience: LobbyAmbience
var hero_index := 0
var hero_name_label: Label
var hero_sub_label: Label
var hero_dots_label: Label
var _preview_container: SubViewportContainer
var _dragging := false
const OUTFITS := ["starter", "royalty", "celestial_guard", "elite_ops", "cyber_chrome", "desert_explorer", "urban_tech", "nightlife", "wilderness_hunter", "sports_tech"]

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = LobbyPalette.build_theme()
	var saved_hero := str(SettingsStore.get_value("character", "hero", ""))
	if saved_hero == "": saved_hero = OwnerHeroes.default_id(str(SettingsStore.get_value("character", "gender", "male")))
	hero_index = LobbyHeroes.index_of(saved_hero)
	if not LobbyHeroes.matches(hero_index, _gender()):
		hero_index = LobbyHeroes.index_of(OwnerHeroes.default_id(_gender()))
	_build_backdrop()
	_build_character_preview()
	_build_title()
	_build_profile()
	_build_hero_switcher()
	_build_side_actions()
	_build_footer()
	_build_language_button()
	_build_start_button()
	_refresh_preview()

func _build_backdrop() -> void:
	var backdrop := LobbyBackdrop.new()
	backdrop.name = "Backdrop"
	add_child(backdrop)
	move_child(backdrop, 0)

func _build_title() -> void:
	var title := Label.new()
	title.text = Localization.tr_key("ui.game_title")
	title.add_theme_font_size_override("font_size", 46)
	title.add_theme_color_override("font_color", LobbyPalette.GOLD)
	title.add_theme_color_override("font_outline_color", Color(0.25, 0.12, 0.0, 0.95))
	title.add_theme_constant_override("outline_size", 9)
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
	title.add_theme_constant_override("shadow_offset_y", 4)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.anchor_left = 0.5
	title.anchor_right = 0.5
	title.offset_left = -260
	title.offset_right = 260
	title.offset_top = 8
	title.offset_bottom = 66
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(title)
	var sub := Label.new()
	sub.text = Localization.tr_key("ui.game_subtitle")
	sub.add_theme_font_size_override("font_size", 17)
	sub.add_theme_color_override("font_color", LobbyPalette.CREAM)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.anchor_left = 0.5
	sub.anchor_right = 0.5
	sub.offset_left = -260
	sub.offset_right = 260
	sub.offset_top = 64
	sub.offset_bottom = 90
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sub)

func _build_character_preview() -> void:
	var container := SubViewportContainer.new()
	container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_STOP
	container.gui_input.connect(_on_stage_input)
	add_child(container)
	_preview_container = container
	preview_viewport = SubViewport.new()
	preview_viewport.size = Vector2i(1280, 720)
	preview_viewport.transparent_bg = true
	preview_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	container.add_child(preview_viewport)
	var world := World3D.new()
	preview_viewport.world_3d = world
	lobby_ambience = LobbyAmbience.new()
	lobby_ambience.name = "LobbyAmbience"
	lobby_ambience.quality = GraphicsQuality.normalise(str(SettingsStore.get_value("graphics", "quality", "medium")))
	preview_viewport.add_child(lobby_ambience)
	_refresh_preview()

func _build_profile() -> void:
	var panel := _panel(Vector2(22, 24), Vector2(300, 198), Vector2(0, 0))
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.add_theme_constant_override("separation", 8)
	panel.add_child(col)
	var profile := Label.new()
	profile.text = Localization.tr_key("menu.profile")
	profile.add_theme_font_size_override("font_size", 18)
	profile.add_theme_color_override("font_color", LobbyPalette.GOLD)
	col.add_child(profile)
	name_input = LineEdit.new()
	name_input.placeholder_text = Localization.tr_key("menu.char_name")
	name_input.text = str(SettingsStore.get_value("player", "name", "Player"))
	col.add_child(name_input)
	gender_select = OptionButton.new()
	gender_select.add_item(Localization.tr_key("menu.male"), 0)
	gender_select.add_item(Localization.tr_key("menu.female"), 1)
	gender_select.select(1 if str(SettingsStore.get_value("character", "gender", "male")) == "female" else 0)
	gender_select.item_selected.connect(_on_gender_selected)
	gender_select.visible = false      # one playable character for now (Lyra); the selector stays for later
	col.add_child(gender_select)
	var tone_row := VBoxContainer.new()
	var tone_label := Label.new()
	tone_label.text = Localization.tr_key("menu.skin_tone")
	tone_label.add_theme_color_override("font_color", LobbyPalette.GOLD)
	tone_row.add_child(tone_label)
	var tone := HSlider.new()
	tone.min_value = 0.0; tone.max_value = 1.0; tone.step = 0.01
	tone.value = float(SettingsStore.get_value("character", "skin_tone", 0.3))
	tone.custom_minimum_size = Vector2(240, 36)
	tone.value_changed.connect(_on_skin_tone)
	tone_row.add_child(tone)
	col.add_child(tone_row)
	# wardrobe: Lyra's garments are cosmetic skins on the bare body; the bitmask travels in the look code so other players see them too
	wardrobe_box = VBoxContainer.new()
	var wl := Label.new(); wl.text = Localization.tr_key("menu.wardrobe"); wl.add_theme_color_override("font_color", LobbyPalette.GOLD)
	wardrobe_box.add_child(wl)
	var wear := int(CharacterLook.from_settings("female")["wear"])
	for gi in CharacterLook.GARMENTS.size():
		var cb := CheckBox.new()
		cb.text = Localization.tr_key("garment." + str(CharacterLook.GARMENTS[gi]))
		cb.button_pressed = (wear >> gi) & 1 == 1
		cb.toggled.connect(_on_garment_toggled.bind(gi))
		wardrobe_box.add_child(cb)
	col.add_child(wardrobe_box)
	outfit_select = OptionButton.new()
	for i in OUTFITS.size(): outfit_select.add_item(Localization.tr_key("outfit." + str(OUTFITS[i])), i)
	var outfit_index := OUTFITS.find(str(SettingsStore.get_value("character", "outfit", "starter")))
	outfit_select.select(maxi(0, outfit_index))
	outfit_select.item_selected.connect(_on_outfit_selected)
	outfit_select.visible = false
	col.add_child(outfit_select)

func _build_hero_switcher() -> void:
	var row := HBoxContainer.new()
	row.anchor_left = 0.5
	row.anchor_right = 0.5
	row.anchor_top = 1.0
	row.anchor_bottom = 1.0
	row.offset_left = -230
	row.offset_right = 230
	row.offset_top = -176
	row.offset_bottom = -72
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	add_child(row)
	var prev := Button.new()
	prev.text = "‹"
	prev.theme_type_variation = "OrbButton"
	prev.custom_minimum_size = Vector2(64, 64)
	prev.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	prev.add_theme_font_size_override("font_size", 34)
	prev.pressed.connect(_step_hero.bind(-1))
	row.add_child(prev)
	var names := VBoxContainer.new()
	names.custom_minimum_size = Vector2(300, 0)
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	names.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(names)
	hero_name_label = Label.new()
	hero_name_label.add_theme_font_size_override("font_size", 25)
	hero_name_label.add_theme_color_override("font_color", LobbyPalette.GOLD)
	hero_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	names.add_child(hero_name_label)
	hero_sub_label = Label.new()
	hero_sub_label.add_theme_font_size_override("font_size", 16)
	hero_sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	names.add_child(hero_sub_label)
	hero_dots_label = Label.new()
	hero_dots_label.add_theme_font_size_override("font_size", 13)
	hero_dots_label.add_theme_color_override("font_color", LobbyPalette.CRYSTAL)
	hero_dots_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	names.add_child(hero_dots_label)
	var next := Button.new()
	next.text = "›"
	next.theme_type_variation = "OrbButton"
	next.custom_minimum_size = Vector2(64, 64)
	next.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	next.add_theme_font_size_override("font_size", 34)
	next.pressed.connect(_step_hero.bind(1))
	row.add_child(next)

func _gender() -> String:
	if gender_select != null: return "female" if gender_select.selected == 1 else "male"
	return "female" if str(SettingsStore.get_value("character", "gender", "male")) == "female" else "male"

func _step_hero(direction: int) -> void:
	hero_index = LobbyHeroes.step_in(hero_index, direction, _gender())
	SettingsStore.set_value("character", "hero", str(LobbyHeroes.entry(hero_index)["id"]))
	_refresh_preview()

var _drag_dist := 0.0

func _on_stage_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_drag_dist = 0.0
			elif _dragging and _drag_dist < 10.0 and preview_character != null:
				_tap_preview()           # a tap (not a swipe) plays the next showcase animation
			_dragging = mb.pressed
		elif mb.pressed and lobby_ambience != null and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			lobby_ambience.zoom(-0.06)
		elif mb.pressed and lobby_ambience != null and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			lobby_ambience.zoom(0.06)
	elif event is InputEventMouseMotion and _dragging and lobby_ambience != null:
		_drag_dist += absf((event as InputEventMouseMotion).relative.x) + absf((event as InputEventMouseMotion).relative.y)
		lobby_ambience.turn((event as InputEventMouseMotion).relative.x * 0.012)
	elif event is InputEventMagnifyGesture and lobby_ambience != null:
		lobby_ambience.zoom(-((event as InputEventMagnifyGesture).factor - 1.0) * 0.8)

func _tap_preview() -> void:
	var holder := preview_character
	var played := false
	for c in holder.get_children():
		if c is Node3D and (c as Node3D).has_meta("hero"):
			OwnerHeroes.preview_next(c as Node3D)
			played = true
	if not played and not LobbyHeroes.is_custom(hero_index):
		for c in holder.get_children():
			LobbyHeroes.play_next_move(c, _gender())

func _build_side_actions() -> void:
	var panel := _panel(Vector2(22, 244), Vector2(280, 0), Vector2(0, 0))
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.add_theme_constant_override("separation", 8)
	panel.add_child(col)
	var modes := Label.new()
	modes.text = Localization.tr_key("menu.modes")
	modes.add_theme_font_size_override("font_size", 16)
	modes.add_theme_color_override("font_color", LobbyPalette.GOLD)
	col.add_child(modes)
	# 1) Solo offline — whole world for one player
	_add_action(col, Localization.tr_key("menu.solo"), func(): new_game_requested.emit(_player_name()))
	# 2) Local Wi-Fi / hotspot multiplayer
	_add_action(col, Localization.tr_key("menu.lan"), func(): lan_requested.emit())
	# 3) Online dedicated (Utopia-style)
	_add_action(col, Localization.tr_key("menu.online"), func(): EventBus.toast_requested.emit(Localization.tr_key("menu.online_off"), []))
	_add_action(col, Localization.tr_key("menu.settings"), func(): settings_requested.emit())

func _build_language_button() -> void:
	var lang := Button.new()
	lang.text = "English" if Localization.language == "fa" else "فارسی"          # shows the language you can switch to, in that language
	lang.custom_minimum_size = Vector2(104, 40)
	lang.anchor_left = 1.0
	lang.anchor_right = 1.0
	lang.offset_left = -120
	lang.offset_right = -16
	lang.offset_top = 14
	lang.offset_bottom = 54
	lang.pressed.connect(func():
		var next := "en" if Localization.language == "fa" else "fa"
		SettingsStore.set_value("general", "language", next)
		Localization.set_language(next)
		EventBus.language_changed.emit())
	add_child(lang)

func _build_footer() -> void:
	var row := HBoxContainer.new()
	row.anchor_left = 0.5
	row.anchor_right = 0.5
	row.anchor_top = 1.0
	row.anchor_bottom = 1.0
	row.offset_left = -260
	row.offset_right = 260
	row.offset_top = -62
	row.offset_bottom = -14
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	add_child(row)
	for pair in [[Localization.tr_key("menu.world"), Callable(self, "_open_online")], [Localization.tr_key("menu.market"), Callable(self, "_open_online")], [Localization.tr_key("menu.guild"), Callable(self, "_open_lobby")], [Localization.tr_key("menu.help"), Callable(self, "_open_settings")]]:
		var b := Button.new()
		b.text = str(pair[0])
		b.custom_minimum_size = Vector2(108, 42)
		b.pressed.connect(pair[1])
		row.add_child(b)

func _build_start_button() -> void:
	var start := Button.new()
	start.text = Localization.tr_key("menu.new_world")
	start.theme_type_variation = "PrimaryButton"
	start.custom_minimum_size = Vector2(280, 74)
	start.add_theme_font_size_override("font_size", 23)
	start.anchor_left = 1.0
	start.anchor_right = 1.0
	start.anchor_top = 1.0
	start.anchor_bottom = 1.0
	start.offset_left = -312
	start.offset_right = -24
	start.offset_top = -112
	start.offset_bottom = -30
	start.pressed.connect(func(): new_game_requested.emit(_player_name()))
	add_child(start)
	if SaveSystem.has_slot("autosave"):
		var resume := Button.new()
		resume.text = Localization.tr_key("menu.continue")
		resume.anchor_left = 1.0
		resume.anchor_right = 1.0
		resume.anchor_top = 1.0
		resume.anchor_bottom = 1.0
		resume.offset_left = -312
		resume.offset_right = -24
		resume.offset_top = -164
		resume.offset_bottom = -122
		resume.pressed.connect(func(): continue_requested.emit())
		add_child(resume)

func _panel(pos: Vector2, min_size: Vector2, _unused: Vector2) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.position = pos
	panel.custom_minimum_size = min_size
	add_child(panel)
	return panel

func _add_action(parent: VBoxContainer, label: String, callback: Callable) -> void:
	var button := Button.new()
	button.text = label
	button.custom_minimum_size = Vector2(210, 44)
	button.pressed.connect(callback)
	parent.add_child(button)

var _pending_hero_file := ""
var _hero_res: Resource

func _process(_delta: float) -> void:
	if _pending_hero_file == "": return
	var st := ResourceLoader.load_threaded_get_status(_pending_hero_file)
	if st == ResourceLoader.THREAD_LOAD_LOADED or ResourceLoader.has_cached(_pending_hero_file):
		_hero_res = ResourceLoader.load_threaded_get(_pending_hero_file)   # keep it referenced: the cache only holds weak refs
		_refresh_preview()
	elif st == ResourceLoader.THREAD_LOAD_FAILED or st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		_pending_hero_file = ""

func _refresh_preview() -> void:
	if preview_viewport == null or lobby_ambience == null: return
	var entry := LobbyHeroes.entry(hero_index)
	var custom := LobbyHeroes.is_custom(hero_index)
	if hero_name_label != null:
		var fa_ui := Localization.language == "fa"
		hero_name_label.text = str(entry["fa"]) if fa_ui else str(entry["name"])
		hero_sub_label.text = ""
		hero_dots_label.text = LobbyHeroes.dots_for(hero_index, _gender())
	if outfit_select != null: outfit_select.disabled = not custom
	var node: Node3D = null
	# Hero models are 10-34 MB: loading one on the main thread froze the lobby when switching characters.
	# Load in a background thread, keep showing the previous character, and build once the file is ready.
	var hero_file := OwnerHeroes.path_of(str(entry["id"])) if LobbyHeroes.is_owner(hero_index) else ("" if custom else str(entry["path"]))
	if hero_file != "" and ResourceLoader.exists(hero_file) and not ResourceLoader.has_cached(hero_file):
		if ResourceLoader.load_threaded_get_status(hero_file) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			ResourceLoader.load_threaded_request(hero_file)
		_pending_hero_file = hero_file
		if hero_dots_label != null: hero_dots_label.text = Localization.tr_key("menu.loading_hero")
		return
	_pending_hero_file = ""
	if LobbyHeroes.is_owner(hero_index):
		var owner := OwnerHeroes.build(str(entry["id"]))
		if owner != null:
			OwnerHeroes.attach_idle(owner)
			OwnerHeroes.apply_look(owner, str(entry["id"]), CharacterLook.from_settings("female"))
			owner.rotation.y = PI
			var oh := Node3D.new()
			oh.add_child(owner)
			node = oh
	elif not custom:
		node = LobbyHeroes.build_model(str(entry["path"]))
	if node == null:
		var gender := "female" if gender_select != null and gender_select.selected == 1 else str(SettingsStore.get_value("character", "gender", "male"))
		var outfit: String = OUTFITS[outfit_select.selected] if outfit_select != null and outfit_select.selected >= 0 else str(SettingsStore.get_value("character", "outfit", "starter"))
		var built := CharacterBuilder.build(gender, outfit, {})
		var holder := Node3D.new()
		built.rotation.y = PI      # CharacterBuilder fronts -Z; the lobby camera looks from +Z
		holder.add_child(built)
		node = holder
	preview_character = node
	lobby_ambience.show_hero(node)

func _on_gender_selected(index: int) -> void:
	var g := "female" if index == 1 else "male"
	SettingsStore.set_value("character", "gender", g)
	if not LobbyHeroes.matches(hero_index, g):   # switching gender shows that gender's characters
		hero_index = LobbyHeroes.index_of(OwnerHeroes.default_id(g))
		SettingsStore.set_value("character", "hero", str(LobbyHeroes.entry(hero_index)["id"]))
	_refresh_preview()

func _on_garment_toggled(on: bool, gi: int) -> void:
	var look := CharacterLook.from_settings("female")
	var wear := int(look["wear"])
	wear = (wear | (1 << gi)) if on else (wear & ~(1 << gi))
	CharacterLook.save("female", {"wear": wear})
	if preview_character != null: OwnerHeroes.apply_look(preview_character, "lyra", {"wear": wear})

func _on_skin_tone(v: float) -> void:
	SettingsStore.set_value("character", "skin_tone", v)
	if preview_character != null: OwnerHeroes.apply_skin_tone(preview_character, v)

func _on_outfit_selected(index: int) -> void:
	if index >= 0 and index < OUTFITS.size():
		SettingsStore.set_value("character", "outfit", OUTFITS[index])
		_refresh_preview()

func _player_name() -> String:
	var value := name_input.text.strip_edges()
	if value.is_empty(): value = "Player"
	SettingsStore.set_value("player", "name", value)
	return value

func _open_online() -> void:
	online_requested.emit()
func _open_lobby() -> void:
	lan_requested.emit()
func _open_settings() -> void:
	settings_requested.emit()

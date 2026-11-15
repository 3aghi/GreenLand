# STATUS: DONE
# PHASE: 9
# DEPENDS: client/character_builder.gd, core/settings_store.gd
# SPEC: Responsive fantasy character lobby with live 3D preview and touch-first navigation.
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
var preview_character: Node3D
var lobby_ambience: LobbyAmbience
var lobby_backdrop: TextureRect
const OUTFITS := ["starter", "royalty", "celestial_guard", "elite_ops", "cyber_chrome", "desert_explorer", "urban_tech", "nightlife", "wilderness_hunter", "sports_tech"]
const OUTFIT_LABELS := ["Survivor", "Royalty", "Celestial Guard", "Elite Ops", "Cyber Chrome", "Desert Explorer", "Urban Tech", "Nightlife", "Wilderness Hunter", "Sports Tech"]

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_backdrop()
	_build_character_preview()
	_build_profile()
	_build_side_actions()
	_build_footer()
	_build_start_button()

func _build_backdrop() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color("#07152f")
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	move_child(bg, 0)
	lobby_backdrop = TextureRect.new()
	lobby_backdrop.name = "GreenLandLobbyBackdrop"
	lobby_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lobby_backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	lobby_backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	lobby_backdrop.texture = load("res://assets/lobby/green_land_lobby_backdrop.jpg")
	lobby_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lobby_backdrop.modulate = Color(1.0, 1.0, 1.0, 0.92)
	add_child(lobby_backdrop)
	move_child(lobby_backdrop, 1)
	var glow := ColorRect.new()
	glow.anchor_left = 0.18
	glow.anchor_right = 0.82
	glow.anchor_top = 0.08
	glow.anchor_bottom = 0.92
	glow.color = Color(0.06, 0.22, 0.52, 0.24)
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(glow)
	var title := Label.new()
	title.text = "GREEN LAND  •  THE LIVING ISLES"
	title.position = Vector2(0, 18)
	title.size = Vector2(420, 28)
	title.add_theme_font_size_override("font_size", 15)
	title.add_theme_color_override("font_color", Color(0.62, 0.84, 1.0, 0.8))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.anchor_left = 0.5
	title.anchor_right = 0.5
	title.offset_left = -210
	title.offset_right = 210
	add_child(title)

func _build_character_preview() -> void:
	var container := SubViewportContainer.new()
	container.anchor_left = 0.25
	container.anchor_right = 0.75
	container.anchor_top = 0.08
	container.anchor_bottom = 1.0
	container.offset_top = 18
	container.offset_bottom = -72
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(container)
	preview_viewport = SubViewport.new()
	preview_viewport.size = Vector2i(640, 720)
	preview_viewport.transparent_bg = true
	preview_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	container.add_child(preview_viewport)
	var world := World3D.new()
	preview_viewport.world_3d = world
	lobby_ambience = LobbyAmbience.new()
	lobby_ambience.name = "LobbyAmbience"
	preview_viewport.add_child(lobby_ambience)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#071a46")
	sky_mat.sky_horizon_color = Color("#245b9c")
	sky_mat.ground_bottom_color = Color("#06142b")
	sky_mat.ground_horizon_color = Color("#153b70")
	sky.sky_material = sky_mat
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.42, 0.58, 0.9)
	environment.ambient_light_energy = 0.8
	var env_node := WorldEnvironment.new()
	env_node.environment = environment
	preview_viewport.add_child(env_node)
	var camera := Camera3D.new()
	camera.position = Vector3(0, 1.45, 4.8)
	camera.fov = 34
	preview_viewport.add_child(camera)
	camera.look_at(Vector3(0, 1.0, 0), Vector3.UP)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-38, -28, 0)
	key.light_energy = 1.5
	key.shadow_enabled = true
	preview_viewport.add_child(key)
	var fill := OmniLight3D.new()
	fill.position = Vector3(-2.2, 2.2, 1.0)
	fill.light_color = Color(0.18, 0.48, 1.0)
	fill.light_energy = 1.8
	fill.omni_range = 8.0
	preview_viewport.add_child(fill)
	var floor_mesh := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 1.45
	cylinder.bottom_radius = 1.7
	cylinder.height = 0.18
	cylinder.radial_segments = 48
	floor_mesh.mesh = cylinder
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color("#163e72")
	floor_mat.metallic = 0.35
	floor_mat.roughness = 0.38
	floor_mesh.material_override = floor_mat
	floor_mesh.position.y = -0.1
	preview_viewport.add_child(floor_mesh)
	_refresh_preview()

func _build_profile() -> void:
	var panel := _panel(Vector2(22, 24), Vector2(300, 198), Vector2(0, 0))
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.add_theme_constant_override("separation", 8)
	panel.add_child(col)
	var profile := Label.new()
	profile.text = "✦  ADVENTURER PROFILE"
	profile.add_theme_font_size_override("font_size", 18)
	profile.add_theme_color_override("font_color", Color("#a8dcff"))
	col.add_child(profile)
	name_input = LineEdit.new()
	name_input.placeholder_text = "Character name"
	name_input.text = str(SettingsStore.get_value("player", "name", "Player"))
	col.add_child(name_input)
	gender_select = OptionButton.new()
	gender_select.add_item("Male", 0)
	gender_select.add_item("Female", 1)
	gender_select.select(1 if str(SettingsStore.get_value("character", "gender", "male")) == "female" else 0)
	gender_select.item_selected.connect(_on_gender_selected)
	col.add_child(gender_select)
	outfit_select = OptionButton.new()
	for i in OUTFITS.size(): outfit_select.add_item(OUTFIT_LABELS[i], i)
	var outfit_index := OUTFITS.find(str(SettingsStore.get_value("character", "outfit", "starter")))
	outfit_select.select(maxi(0, outfit_index))
	outfit_select.item_selected.connect(_on_outfit_selected)
	col.add_child(outfit_select)

func _build_side_actions() -> void:
	var panel := _panel(Vector2(22, 244), Vector2(280, 0), Vector2(0, 0))
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.add_theme_constant_override("separation", 8)
	panel.add_child(col)
	var modes := Label.new()
	modes.text = "PLAY MODES"
	modes.add_theme_font_size_override("font_size", 16)
	modes.add_theme_color_override("font_color", Color("#a8dcff"))
	col.add_child(modes)
	# 1) Solo offline — whole world for one player
	_add_action(col, "1  Solo Offline", func(): new_game_requested.emit(_player_name()))
	# 2) Local Wi-Fi / hotspot multiplayer
	_add_action(col, "2  Local Wi-Fi (Host / Join)", func(): lan_requested.emit())
	# 3) Online dedicated (Utopia-style)
	_add_action(col, "3  Online (later — no server yet)", func(): EventBus.toast_requested.emit("Online mode is disabled for now. Use Solo or Local Wi-Fi.", []))
	_add_action(col, "⚙  Settings", func(): settings_requested.emit())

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
	for pair in [["World", Callable(self, "_open_online")], ["Market", Callable(self, "_open_online")], ["Guild", Callable(self, "_open_lobby")], ["Help", Callable(self, "_open_settings")]]:
		var b := Button.new()
		b.text = str(pair[0])
		b.custom_minimum_size = Vector2(108, 42)
		b.pressed.connect(pair[1])
		row.add_child(b)

func _build_start_button() -> void:
	var start := Button.new()
	start.text = "▶   SOLO — NEW WORLD"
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
		resume.text = "▶   SOLO — CONTINUE"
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
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.025, 0.07, 0.16, 0.82)
	style.border_color = Color(0.25, 0.67, 0.95, 0.8)
	style.set_border_width_all(1)
	style.set_corner_radius_all(14)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)
	return panel

func _add_action(parent: VBoxContainer, label: String, callback: Callable) -> void:
	var button := Button.new()
	button.text = label
	button.custom_minimum_size = Vector2(210, 44)
	button.pressed.connect(callback)
	parent.add_child(button)

func _refresh_preview() -> void:
	if preview_viewport == null: return
	if preview_character != null and is_instance_valid(preview_character): preview_character.queue_free()
	var gender := "female" if gender_select != null and gender_select.selected == 1 else str(SettingsStore.get_value("character", "gender", "male"))
	var outfit: String = OUTFITS[outfit_select.selected] if outfit_select != null and outfit_select.selected >= 0 else str(SettingsStore.get_value("character", "outfit", "starter"))
	preview_character = CharacterBuilder.build(gender, outfit, {})
	preview_character.position = Vector3(0, 0, 0)
	preview_viewport.add_child(preview_character)

func _on_gender_selected(index: int) -> void:
	SettingsStore.set_value("character", "gender", "female" if index == 1 else "male")
	_refresh_preview()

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

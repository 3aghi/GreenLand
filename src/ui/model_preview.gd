# STATUS: DONE
# Reusable, lightweight 3D preview for the backpack avatar and owned creatures.
class_name ModelPreview
extends SubViewportContainer

var _viewport: SubViewport
var _stage: Node3D
var _camera: Camera3D
var _model: Node3D
var _look_height := 0.85
var _camera_distance := 4.0

func _ready() -> void:
	stretch = true
	custom_minimum_size = Vector2(180, 220)
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(0.06, 0.13, 0.17, 0.94)
	panel.border_color = Color(0.28, 0.62, 0.65, 0.85)
	panel.set_border_width_all(2)
	panel.set_corner_radius_all(12)
	add_theme_stylebox_override("panel", panel)
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(360, 440)
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_viewport.own_world_3d = true
	add_child(_viewport)
	_stage = Node3D.new()
	_viewport.add_child(_stage)
	var environment_node := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#173C4A")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#B9D5D8")
	environment.ambient_light_energy = 0.75
	environment_node.environment = environment
	_stage.add_child(environment_node)
	var key_light := DirectionalLight3D.new()
	key_light.rotation_degrees = Vector3(-35.0, -25.0, 0.0)
	key_light.light_energy = 1.4
	_stage.add_child(key_light)
	var fill_light := OmniLight3D.new()
	fill_light.position = Vector3(-2.0, 1.8, 1.5)
	fill_light.light_energy = 0.55
	fill_light.omni_range = 7.0
	_stage.add_child(fill_light)
	_camera = Camera3D.new()
	_camera.position = Vector3(0.0, 1.35, _camera_distance)
	_stage.add_child(_camera)
	_camera.look_at(Vector3(0.0, _look_height, 0.0), Vector3.UP)
	_camera.current = true

func show_player(player: Dictionary, data: GameData = null) -> void:
	var gender := str(player.get("gender", "male"))
	var outfit := str(player.get("outfit", "starter"))
	var avatar := PlaceholderFactory.make_player("preview", gender, outfit)
	if data != null and bool(player.get("show_armor", false)): WornArmor.apply(PlaceholderFactory.parts_of(avatar), player.get("equip", {}), data)
	_look_height = 0.9
	_camera_distance = 2.3
	_set_model(avatar, 0.95)

func show_creature(creature_type: String) -> void:
	var creature := PlaceholderFactory.make("creature", creature_type)
	_look_height = 0.68
	_camera_distance = 3.8
	_set_model(creature, 0.92)

func show_item(item_id: String, definition: Dictionary) -> void:
	var item_model := ItemModelFactory.make(item_id, definition)
	_look_height = 0.0
	_camera_distance = 2.4
	_set_model(item_model, 1.25)

func clear_model() -> void:
	if is_instance_valid(_model): _model.queue_free()
	_model = null

func _set_model(model: Node3D, scale_factor: float) -> void:
	clear_model()
	if _stage == null:      # not built yet (panel not ready) — drop the model instead of crashing
		model.queue_free()
		return
	_model = model
	_model.scale = Vector3.ONE * scale_factor
	_model.rotation.y = PI
	_stage.add_child(_model)
	if is_instance_valid(_camera):
		_camera.position = Vector3(0.0, _look_height + 0.42, _camera_distance)
		_camera.look_at(Vector3(0.0, _look_height, 0.0), Vector3.UP)

func _process(delta: float) -> void:
	if is_instance_valid(_model): _model.rotation.y += delta * 0.22

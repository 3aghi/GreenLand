# STATUS: DONE
# PHASE: 2
# DEPENDS: client/sky_view.gd
# SPEC: GL Compatibility-safe rain, storm and fog particle visuals from weather events.
class_name WeatherView
extends Node3D

var client: GameClient
var rain: CPUParticles3D
var _weather := "clear"
var _quality := "medium"

func _ready() -> void:
	rain = CPUParticles3D.new()
	rain.name = "RainParticles"
	rain.amount = 500
	rain.lifetime = 1.5
	rain.emitting = false
	rain.direction = Vector3(0.0, -1.0, 0.0)
	rain.gravity = Vector3(0.0, -22.0, 0.0)
	rain.initial_velocity_min = 13.0
	rain.initial_velocity_max = 19.0
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents = Vector3(24.0, 8.0, 24.0)
	rain.position.y = 8.0
	add_child(rain)

func bind(p_client: GameClient) -> void:
	client = p_client
	if not client.event_received.is_connected(_on_event): client.event_received.connect(_on_event)

func _process(_delta: float) -> void:
	if client == null: return
	var player: Dictionary = client.mirror.players.get(client.player_id, {})
	if not player.is_empty(): global_position = player.get("pos", global_position)

func set_quality(level: String) -> void:
	_quality = GraphicsQuality.normalise(level)
	set_weather(_weather)

func set_weather(value: String) -> void:
	_weather = value
	var profile := GraphicsQuality.profile_for(_quality)
	rain.emitting = value == "rain" or value == "storm"
	var base_amount := int(profile["rain_amount"])
	rain.amount = int(round(float(base_amount) * (1.6 if value == "storm" else 1.0)))
	rain.speed_scale = 1.5 if value == "storm" else 1.0

func _on_event(ev: Dictionary) -> void:
	if str(ev.get("type", "")) == Ids.EVT_WEATHER: set_weather(str(ev.get("weather", "clear")))

func _exit_tree() -> void:
	if client != null and client.event_received.is_connected(_on_event): client.event_received.disconnect(_on_event)

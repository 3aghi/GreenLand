# STATUS: DONE
# PHASE: 2
# DEPENDS: client/sky_view.gd
# SPEC: GL Compatibility-safe weather presentation: visible quality-scaled rain streaks, smoothed
#   wind gusts, local shadowless multi-pulse storm lightning and mirror-driven world fog.
class_name WeatherView
extends Node3D

var client: GameClient
var rain: CPUParticles3D
var _weather := "clear"
var _quality := "medium"
var _wind := Vector2.ZERO
var _wind_target := Vector2.ZERO
var _gust_timer := 0.0
var _lightning: OmniLight3D
var _lightning_timer := 10.0
var _lightning_flash := 0.0
var _lightning_elapsed := -1.0
var _lightning_strength := 1.0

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
	var streak_mesh := BoxMesh.new()
	streak_mesh.size = Vector3(0.018, 0.28, 0.018)
	var streak_material := StandardMaterial3D.new()
	streak_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	streak_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	streak_material.albedo_color = Color(0.68, 0.8, 0.94, 0.62)
	streak_material.roughness = 1.0
	streak_mesh.material = streak_material
	rain.mesh = streak_mesh
	add_child(rain)
	_lightning = OmniLight3D.new()
	_lightning.name = "StormLightning"
	_lightning.light_color = Color(0.72, 0.84, 1.0)
	_lightning.light_energy = 0.0
	_lightning.omni_range = 56.0
	_lightning.shadow_enabled = false
	_lightning.position = Vector3(0.0, 18.0, 0.0)
	add_child(_lightning)

func bind(p_client: GameClient) -> void:
	client = p_client
	if not client.event_received.is_connected(_on_event): client.event_received.connect(_on_event)

func _process(delta: float) -> void:
	if client != null:
		var player: Dictionary = client.mirror.players.get(client.player_id, {})
		if not player.is_empty(): global_position = player.get("pos", global_position)
	_update_wind(delta)
	_update_lightning(delta)

## Rain leans with a smoothed local gust; the direction is normalized so particle speed stays stable.
func _update_wind(delta: float) -> void:
	var wet := is_rain_weather(_weather)
	if wet:
		_gust_timer -= maxf(delta, 0.0)
		if _gust_timer <= 0.0:
			var strength := 1.0 if _weather == "storm" else 0.45
			_wind_target = Vector2(randf_range(-0.65, 0.65), randf_range(-0.65, 0.65)) * strength
			_gust_timer = randf_range(1.8, 4.2) if _weather == "storm" else randf_range(3.5, 7.0)
	else:
		_wind_target = Vector2.ZERO
	var response := 1.0 - exp(-1.4 * maxf(delta, 0.0))
	_wind = _wind.lerp(_wind_target, response)
	rain.direction = rain_direction_for_wind(_wind)

## Storm flashes are local, short, shadowless and quality-scaled to avoid a costly global light.
func _update_lightning(delta: float) -> void:
	var safe_delta := maxf(delta, 0.0)
	if _weather == "storm":
		_lightning_timer -= safe_delta
		if _lightning_timer <= 0.0:
			_lightning_elapsed = 0.0
			_lightning_strength = randf_range(0.78, 1.0)
			_lightning.position = Vector3(randf_range(-22.0, 22.0), randf_range(14.0, 26.0), randf_range(-22.0, 22.0))
			_lightning_timer = randf_range(8.0, 16.0)
	if _lightning_elapsed >= 0.0:
		_lightning_flash = lightning_flash_at(_lightning_elapsed, _lightning_strength)
		_lightning_elapsed += safe_delta
		if _lightning_elapsed > 0.42:
			_lightning_elapsed = -1.0
			_lightning_flash = 0.0
	else:
		_lightning_flash = 0.0
	if _lightning != null:
		_lightning.light_energy = _lightning_flash * (2.6 if _quality == "low" else 4.0)
		_lightning.visible = _lightning_flash > 0.01

## A brief primary flash followed by a weaker secondary pulse gives storms a more natural strike rhythm.
static func lightning_flash_at(elapsed: float, strength: float = 1.0) -> float:
	if elapsed < 0.0 or elapsed > 0.42 or strength <= 0.0:
		return 0.0
	var primary := exp(-22.0 * elapsed)
	var secondary_elapsed := elapsed - 0.11
	var secondary := 0.0 if secondary_elapsed < 0.0 else 0.48 * exp(-25.0 * secondary_elapsed)
	return clampf((primary + secondary) * clampf(strength, 0.0, 1.0), 0.0, 1.25)

static func rain_direction_for_wind(wind: Vector2) -> Vector3:
	return Vector3(wind.x, -1.0, wind.y).normalized()

func set_quality(level: String) -> void:
	_quality = GraphicsQuality.normalise(level)
	if _lightning != null:
		_lightning.omni_range = 36.0 if _quality == "low" else 56.0
	set_weather(_weather)

func set_weather(value: String) -> void:
	var previous := _weather
	_weather = normalise_weather(value)
	rain.emitting = is_rain_weather(_weather)
	rain.amount = maxi(1, rain_particle_count(_weather, _quality)) # CPUParticles3D rejects zero; `emitting` controls clear/fog
	rain.speed_scale = 1.5 if _weather == "storm" else 1.0
	if _weather == "storm" and previous != "storm":
		_lightning_timer = randf_range(3.0, 7.0)
	if _weather != "storm":
		_lightning_elapsed = -1.0
		_lightning_flash = 0.0
		if _lightning != null:
			_lightning.light_energy = 0.0
			_lightning.visible = false

static func normalise_weather(value: String) -> String:
	var weather := value.strip_edges().to_lower()
	return weather if ["clear", "rain", "storm", "fog"].has(weather) else "clear"

static func is_rain_weather(value: String) -> bool:
	var weather := normalise_weather(value)
	return weather == "rain" or weather == "storm"

## Keep the CPU particle budget tied to the existing graphics profiles and canonical weather states.
static func rain_particle_count(weather: String, quality: String) -> int:
	var normalized_weather := normalise_weather(weather)
	if not is_rain_weather(normalized_weather):
		return 0
	var base_amount := int(GraphicsQuality.profile_for(quality)["rain_amount"])
	return int(round(float(base_amount) * (1.6 if normalized_weather == "storm" else 1.0)))

func _on_event(ev: Dictionary) -> void:
	if str(ev.get("type", "")) == Ids.EVT_WEATHER: set_weather(str(ev.get("weather", "clear")))

func _exit_tree() -> void:
	if client != null and client.event_received.is_connected(_on_event): client.event_received.disconnect(_on_event)

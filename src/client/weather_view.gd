# STATUS: DONE
# PHASE: 2
# DEPENDS: client/sky_view.gd
# SPEC: GL Compatibility-safe rain, storm and fog particle visuals from weather events.
class_name WeatherView
extends Node3D

var client: GameClient
var rain: CPUParticles3D
var snow: CPUParticles3D
var fog: CPUParticles3D
var leaves: CPUParticles3D
var fireflies: CPUParticles3D
var lightning: OmniLight3D
var _storm_clock := 0.0
var _flash_clock := 0.0
var _flash_duration := 0.0
var _next_flash := 7.0
var _wind_strength := 0.0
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
	rain.draw_pass_1 = _weather_box(Vector3(0.018, 0.42, 0.018), Color("#C5E6F8", 0.7))
	add_child(rain)
	_build_ambient_emitters()

func bind(p_client: GameClient) -> void:
	client = p_client
	if not client.event_received.is_connected(_on_event): client.event_received.connect(_on_event)

func _process(delta: float) -> void:
	if client != null:
		var player: Dictionary = client.mirror.players.get(client.player_id, {})
		if not player.is_empty(): global_position = player.get("pos", global_position)
	_storm_clock += delta
	if _weather == "storm":
		_flash_clock += delta
		if _flash_clock >= _next_flash:
			trigger_lightning()
			_flash_clock = 0.0
			_next_flash = 5.0 + fmod(_storm_clock * 1.73, 8.0)
	if _flash_duration > 0.0:
		_flash_duration = maxf(0.0, _flash_duration - delta)
		lightning.light_energy = 7.5 if _flash_duration > 0.08 else 2.5
		lightning.visible = true
	else:
		lightning.visible = false

func set_quality(level: String) -> void:
	_quality = GraphicsQuality.normalise(level)
	set_weather(_weather)

func set_weather(value: String) -> void:
	_weather = value.to_lower()
	var profile := GraphicsQuality.profile_for(_quality)
	var base_amount := int(profile["rain_amount"])
	rain.amount = int(round(float(base_amount) * (1.6 if _weather == "storm" else 1.0)))
	rain.emitting = _weather in ["rain", "storm"]
	rain.speed_scale = 1.5 if _weather == "storm" else 1.0
	snow.emitting = _weather in ["snow", "blizzard"]
	snow.amount = 28 if _quality == "low" else (90 if _quality == "medium" else 180)
	fog.emitting = _weather in ["fog", "mist"]
	fog.amount = 8 if _quality == "low" else (22 if _quality == "medium" else 42)
	leaves.emitting = _weather in ["wind", "leaves"]
	leaves.amount = 10 if _quality == "low" else (36 if _quality == "medium" else 72)
	fireflies.emitting = _weather in ["fireflies", "aurora"]
	fireflies.amount = 8 if _quality == "low" else (20 if _quality == "medium" else 36)
	_wind_strength = 1.0 if _weather in ["wind", "storm", "blizzard"] else (0.35 if _weather == "rain" else 0.0)
	leaves.initial_velocity_min = 0.4 + _wind_strength * 0.7
	leaves.initial_velocity_max = 1.0 + _wind_strength * 1.8

func _build_ambient_emitters() -> void:
	snow = CPUParticles3D.new()
	snow.name = "SnowParticles"
	snow.amount = 90
	snow.lifetime = 4.5
	snow.one_shot = false
	snow.direction = Vector3(0, -1, 0)
	snow.spread = 22.0
	snow.gravity = Vector3(0, -0.8, 0)
	snow.initial_velocity_min = 0.35
	snow.initial_velocity_max = 1.2
	snow.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	snow.emission_box_extents = Vector3(22, 8, 22)
	snow.position.y = 6.0
	snow.draw_pass_1 = _weather_sphere(0.045, Color("#EAF7FF", 0.92))
	add_child(snow)

	fog = CPUParticles3D.new()
	fog.name = "FogBanks"
	fog.amount = 22
	fog.lifetime = 8.0
	fog.direction = Vector3(1, 0.05, 0)
	fog.spread = 12.0
	fog.gravity = Vector3.ZERO
	fog.initial_velocity_min = 0.05
	fog.initial_velocity_max = 0.22
	fog.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	fog.emission_box_extents = Vector3(24, 3, 24)
	fog.draw_pass_1 = _weather_sphere(0.65, Color("#C9D5DF", 0.16))
	add_child(fog)

	leaves = CPUParticles3D.new()
	leaves.name = "WindLeaves"
	leaves.amount = 36
	leaves.lifetime = 4.0
	leaves.direction = Vector3(1, -0.15, 0)
	leaves.spread = 42.0
	leaves.gravity = Vector3(0, -1.2, 0)
	leaves.initial_velocity_min = 0.5
	leaves.initial_velocity_max = 1.8
	leaves.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	leaves.emission_box_extents = Vector3(22, 7, 22)
	leaves.position.y = 3.5
	leaves.draw_pass_1 = _weather_box(Vector3(0.11, 0.035, 0.012), Color("#B4C978"))
	add_child(leaves)

	fireflies = CPUParticles3D.new()
	fireflies.name = "Fireflies"
	fireflies.amount = 20
	fireflies.lifetime = 3.8
	fireflies.direction = Vector3.UP
	fireflies.spread = 180.0
	fireflies.gravity = Vector3(0, 0.08, 0)
	fireflies.initial_velocity_min = 0.04
	fireflies.initial_velocity_max = 0.22
	fireflies.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	fireflies.emission_box_extents = Vector3(18, 5, 18)
	fireflies.position.y = 1.5
	fireflies.draw_pass_1 = _weather_sphere(0.035, Color("#F8E7A1"), 1.6)
	add_child(fireflies)

	lightning = OmniLight3D.new()
	lightning.name = "StormLightningFlash"
	lightning.light_color = Color("#DDEBFF")
	lightning.light_energy = 0.0
	lightning.omni_range = 48.0
	lightning.visible = false
	lightning.position = Vector3(0, 14, 0)
	add_child(lightning)

func _weather_box(size: Vector3, color: Color) -> Mesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = _weather_material(color, 0.0)
	return mesh

func _weather_sphere(radius: float, color: Color, glow: float = 0.0) -> Mesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 6
	mesh.rings = 3
	mesh.material = _weather_material(color, glow)
	return mesh

func _weather_material(color: Color, glow: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if color.a < 1.0 else BaseMaterial3D.TRANSPARENCY_DISABLED
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if glow > 0.0:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = glow
	return material

func trigger_lightning(strength: float = 1.0) -> void:
	if _weather != "storm": return
	_flash_duration = 0.16 + clampf(strength, 0.2, 1.5) * 0.06
	lightning.light_energy = 7.5 * clampf(strength, 0.2, 1.5)
	lightning.visible = true

func set_wind_strength(value: float) -> void:
	_wind_strength = clampf(value, 0.0, 2.0)
	leaves.initial_velocity_min = 0.3 + _wind_strength * 0.7
	leaves.initial_velocity_max = 0.8 + _wind_strength * 1.8

func weather_status() -> Dictionary:
	return {
		"weather": _weather,
		"quality": _quality,
		"rain": rain.emitting,
		"snow": snow.emitting,
		"fog": fog.emitting,
		"leaves": leaves.emitting,
		"fireflies": fireflies.emitting,
		"wind_strength": _wind_strength,
		"lightning_active": _flash_duration > 0.0,
	}

func _on_event(ev: Dictionary) -> void:
	if str(ev.get("type", "")) == Ids.EVT_WEATHER: set_weather(str(ev.get("weather", "clear")))

func _exit_tree() -> void:
	if client != null and client.event_received.is_connected(_on_event): client.event_received.disconnect(_on_event)

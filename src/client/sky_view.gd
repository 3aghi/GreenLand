# STATUS: DONE
# PHASE: 1
# DEPENDS: net/game_client.gd
# SPEC: DirectionalLight3D + one WorldEnvironment driven by mirror.hour and canonical weather:
#   sun arc, sky/fog ramps, stars and moon, rain/storm/fog atmosphere, camera-depth underwater fog,
#   ambient attenuation and quality-scaled bubbles. Weather and time changes are eased at runtime.
# API:
#   var client: GameClient              # set by the world view; reads client.mirror.hour
#   var follow_node: Node3D             # stars and moon stay centred on this node (the camera)
#   func bind(p_client: GameClient, p_follow: Node3D = null) -> void
#   static func compute(hour: float) -> Dictionary   # pure lighting values for an hour; used by tests
# NOTES: Hour 6 = sunrise, 12 = noon, 18 = sunset, 0 = midnight (matches TimeSystem). Between EVT_TIME
#   updates the shown hour advances at the real clock rate and is eased toward mirror.hour.
class_name SkyView
extends Node3D

const STAR_COUNT := 140
const SKY_RADIUS := 300.0
const UNDERWATER_ENTER_DEPTH := -0.25
const UNDERWATER_FULL_DEPTH := 1.25
const UNDERWATER_FOG_COLOR := Color(0.035, 0.16, 0.23, 1.0)
const UNDERWATER_FOG_MULTIPLIER := 2.6
const UNDERWATER_DEEP_START := 2.5
const UNDERWATER_DEEP_FULL := 12.0
const UNDERWATER_DEEP_FOG_MULTIPLIER := 4.8
const UNDERWATER_DEEP_FOG_COLOR := Color(0.008, 0.045, 0.095, 1.0)
const UNDERWATER_AMBIENT_COLOR := Color(0.06, 0.18, 0.24, 1.0)
const UNDERWATER_BLEND_SPEED := 3.5
const WEATHER_BLEND_SPEED := 1.8

# [hour, colour] key frames, wrapping at 24.
const TOP_KEYS := [[0.0, "#0A0E2A"], [5.0, "#0F1838"], [6.5, "#4A6FA8"], [9.0, "#3D8FE0"], [17.0, "#3D8FE0"], [18.5, "#5A4A8A"], [20.0, "#0F1838"]]
const HORIZON_KEYS := [[0.0, "#182040"], [5.0, "#2A2F55"], [6.5, "#F0A070"], [9.0, "#BFE0F5"], [17.0, "#BFE0F5"], [18.5, "#F08A5A"], [20.0, "#2A2F55"]]
const FOG_KEYS := [[0.0, "#141A36"], [5.0, "#232845"], [6.5, "#D9A58A"], [9.0, "#B5D5EA"], [17.0, "#B5D5EA"], [18.5, "#D98F6A"], [20.0, "#232845"]]

var client: GameClient = null
var follow_node: Node3D = null

var sun: DirectionalLight3D = null
var world_env: WorldEnvironment = null
var env: Environment = null

var _sky_mat: ProceduralSkyMaterial = null
var _stars: MultiMeshInstance3D = null
var _star_mat: StandardMaterial3D = null
var _moon: MeshInstance3D = null
var _underwater_bubbles: CPUParticles3D = null
var _hour: float = 8.0
var _have_hour: bool = false
var _quality_stars_enabled := true
var _quality_fog_density := 0.006
var _underwater_blend := 0.0
var _underwater_depth_blend := 0.0
var _ambient_base_color := Color.WHITE
var _ambient_base_energy := 0.5
var _weather := "clear"
var _weather_fog_multiplier := 1.0
var _weather_fog_target_multiplier := 1.0
var _weather_fog_color := Color.WHITE
var _weather_fog_target_color := Color.WHITE
var _weather_fog_color_strength := 0.0
var _weather_fog_color_target_strength := 0.0
var _weather_ambient_tint := Color.WHITE
var _weather_ambient_target_tint := Color.WHITE
var _weather_ambient_tint_strength := 0.0
var _weather_ambient_tint_target_strength := 0.0
var _weather_ambient_energy_multiplier := 1.0
var _weather_ambient_energy_target_multiplier := 1.0

func _ready() -> void:
	_build()
	_apply(compute(_hour))

func bind(p_client: GameClient, p_follow: Node3D = null) -> void:
	client = p_client
	follow_node = p_follow
	if client != null:
		set_weather(str(client.mirror.flags.get("weather", "clear")))

## Applies presentation-only settings; lighting time-of-day remains unchanged.
func set_quality(level: String) -> void:
	var profile := GraphicsQuality.profile_for(level)
	sun.shadow_enabled = bool(profile["sun_shadows"])
	sun.directional_shadow_max_distance = float(profile["shadow_distance"])
	sun.shadow_blur = float(profile["shadow_blur"])
	_quality_fog_density = float(profile["fog_density"])
	if env != null: env.glow_enabled = normalise_level_has_glow(level)
	_quality_stars_enabled = bool(profile["stars"])
	_stars.visible = _quality_stars_enabled and float(compute(_hour)["night"]) > 0.02 and _underwater_blend < 0.98
	if _underwater_bubbles != null:
		_underwater_bubbles.amount = maxi(4, int(profile["vfx_particle_amount"]))
	_apply_underwater_fog()

static func normalise_level_has_glow(level: String) -> bool:
	return GraphicsQuality.normalise(level) != "low"

func _build() -> void:
	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL   # one shadow map: PSSM splits re-draw every caster per split
	sun.shadow_enabled = true      # handoff 009: soft sun shadows on (short distance keeps phones fast)
	sun.directional_shadow_max_distance = 60.0
	sun.shadow_blur = 1.5
	sun.light_energy = 1.1
	add_child(sun)

	_sky_mat = ProceduralSkyMaterial.new()
	_sky_mat.sun_angle_max = 25.0
	var sky := Sky.new()
	sky.sky_material = _sky_mat
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.fog_enabled = true
	_quality_fog_density = 0.006
	env.fog_density = _quality_fog_density
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_sun_scatter = 0.22            # warm halo in the fog toward the sun
	env.glow_enabled = true               # soft bloom on bright highlights (switched off on the low profile)
	env.glow_intensity = 0.45
	env.glow_strength = 0.9
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 0.95
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.08
	env.adjustment_contrast = 1.04
	env.tonemap_exposure = 0.9
	world_env = WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	add_child(world_env)

	_star_mat = StandardMaterial3D.new()
	_star_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_star_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_star_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_star_mat.albedo_color = Color(1, 1, 1, 0)
	var quad := QuadMesh.new()
	quad.size = Vector2(1.4, 1.4)
	quad.material = _star_mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = quad
	mm.instance_count = STAR_COUNT
	var rng := RandomNumberGenerator.new()
	rng.seed = 424242
	for i in STAR_COUNT:
		var dir := Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(0.05, 1.0), rng.randf_range(-1.0, 1.0)).normalized()
		var s := rng.randf_range(0.5, 1.4)
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3(s, s, s)), dir * (SKY_RADIUS - 20.0)))
	_stars = MultiMeshInstance3D.new()
	_stars.name = "Stars"
	_stars.multimesh = mm
	_stars.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_stars)

	var moon_mesh := SphereMesh.new()
	moon_mesh.radius = 10.0
	moon_mesh.height = 20.0
	moon_mesh.radial_segments = 12
	moon_mesh.rings = 6
	var moon_mat := StandardMaterial3D.new()
	moon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	moon_mat.albedo_color = Color("#EDEBD8")
	_moon = MeshInstance3D.new()
	_moon.name = "Moon"
	_moon.mesh = moon_mesh
	_moon.material_override = moon_mat
	_moon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_moon)

	_build_underwater_bubbles()

func _build_underwater_bubbles() -> void:
	var bubble_mesh := SphereMesh.new()
	bubble_mesh.radius = 0.045
	bubble_mesh.height = 0.09
	bubble_mesh.radial_segments = 6
	bubble_mesh.rings = 4
	var bubble_material := StandardMaterial3D.new()
	bubble_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bubble_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bubble_material.albedo_color = Color(0.65, 0.85, 1.0, 0.32)
	bubble_material.roughness = 0.15
	bubble_mesh.material = bubble_material
	_underwater_bubbles = CPUParticles3D.new()
	_underwater_bubbles.name = "UnderwaterBubbles"
	_underwater_bubbles.mesh = bubble_mesh
	_underwater_bubbles.amount = 10
	_underwater_bubbles.lifetime = 3.0
	_underwater_bubbles.one_shot = false
	_underwater_bubbles.emitting = false
	_underwater_bubbles.visible = false
	_underwater_bubbles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_underwater_bubbles.emission_sphere_radius = 2.8
	_underwater_bubbles.direction = Vector3.UP
	_underwater_bubbles.spread = 22.0
	_underwater_bubbles.initial_velocity_min = 0.12
	_underwater_bubbles.initial_velocity_max = 0.42
	_underwater_bubbles.gravity = Vector3(0.0, 0.22, 0.0)
	_underwater_bubbles.randomness = 0.7
	_underwater_bubbles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_underwater_bubbles)

## Per-map atmosphere: each map tints sky, fog and light so a portal trip actually looks like somewhere else.
## id -> [tint colour, strength 0..1]; maps without an entry (1) keep the plain day cycle.
const MAP_TINT := {
	2: [Color(0.45, 0.9, 1.0), 0.25], 3: [Color(0.55, 0.8, 0.6), 0.22], 4: [Color(1.0, 0.55, 0.3), 0.30],
	5: [Color(0.75, 0.8, 0.85), 0.32], 6: [Color(0.3, 0.7, 0.9), 0.30], 7: [Color(0.7, 0.7, 0.78), 0.25],
	8: [Color(0.7, 0.85, 1.0), 0.35], 9: [Color(0.5, 0.5, 0.68), 0.35], 10: [Color(1.0, 0.9, 0.6), 0.22],
	11: [Color(0.82, 0.75, 1.0), 0.28], 12: [Color(1.0, 0.33, 0.15), 0.42], 13: [Color(0.2, 0.5, 0.7), 0.38]}
var _map_tint := Color.WHITE
var _map_tint_strength := 0.0

func _update_map_tint(delta: float) -> void:
	var mid := int(client.mirror.players.get(client.player_id, {}).get("map_id", 1)) if client != null else 1
	var want: Array = MAP_TINT.get(mid, [Color.WHITE, 0.0])
	var k := clampf(delta * 1.5, 0.0, 1.0)
	_map_tint = _map_tint.lerp(want[0] as Color, k)
	_map_tint_strength = lerpf(_map_tint_strength, float(want[1]), k)

func _tinted(c: Color) -> Color:
	return c.lerp(c * _map_tint, _map_tint_strength * 1.6).lerp(_map_tint, _map_tint_strength * 0.35)

func _process(delta: float) -> void:
	_update_map_tint(delta)
	if client != null:
		var weather_now := str(client.mirror.flags.get("weather", "clear"))
		if weather_now != _weather:
			set_weather(weather_now)
		var target := client.mirror.hour
		if not _have_hour:
			_hour = target
			_have_hour = true
		_hour += delta * 24.0 / TimeSystem.DAY_LENGTH_SECONDS
		var diff := wrapf(target - _hour, -12.0, 12.0)
		_hour = wrapf(_hour + diff * clampf(delta * 2.0, 0.0, 1.0), 0.0, 24.0)
	_update_underwater_blend(delta)
	_update_weather_blend(delta)
	_apply(compute(_hour))
	_apply_underwater_fog()
	var has_follow := follow_node != null and is_instance_valid(follow_node)
	if has_follow:
		var p := follow_node.global_position
		_stars.global_position = p
		_moon.global_position = p + _last_moon_dir * SKY_RADIUS
		_underwater_bubbles.global_position = p
		_underwater_bubbles.emitting = underwater_bubbles_active(_underwater_blend, true)
		_underwater_bubbles.visible = _underwater_blend > 0.02
	else:
		_underwater_bubbles.emitting = false
		_underwater_bubbles.visible = false

var _last_moon_dir: Vector3 = Vector3.UP

func _apply(v: Dictionary) -> void:
	if sun == null:
		return
	var light_from := v["light_from"] as Vector3
	sun.global_transform = Transform3D(Basis.looking_at(-light_from, Vector3.UP), Vector3.ZERO)
	sun.light_energy = float(v["sun_energy"])
	sun.light_color = _tinted(v["sun_color"] as Color)
	_sky_mat.sky_top_color = _tinted(v["sky_top"] as Color)
	_sky_mat.sky_horizon_color = _tinted(v["horizon"] as Color)
	_sky_mat.ground_horizon_color = _tinted(v["horizon"] as Color)
	_sky_mat.ground_bottom_color = _tinted(v["sky_top"] as Color).darkened(0.4)
	_ambient_base_color = _tinted(v["ambient"] as Color)
	_ambient_base_energy = float(v["ambient_energy"])
	env.ambient_light_color = _ambient_base_color
	env.ambient_light_energy = _ambient_base_energy
	env.fog_light_color = _tinted(v["fog"] as Color)
	var night := float(v["night"])
	_star_mat.albedo_color = Color(1, 1, 1, night * (1.0 - _underwater_blend))
	_stars.visible = _quality_stars_enabled and night > 0.02 and _underwater_blend < 0.98
	_last_moon_dir = -(v["sun_pos"] as Vector3)
	_moon.visible = _last_moon_dir.y > -0.05 and night > 0.02 and _underwater_blend < 0.5

## Blend the existing world fog into a denser blue underwater atmosphere using the active camera depth.
## This reuses SkyView's WorldEnvironment; it creates no second environment or per-frame scene objects.
func _update_underwater_blend(delta: float) -> void:
	var target := 0.0
	var deep_target := 0.0
	if follow_node != null and is_instance_valid(follow_node):
		var depth := maxf(Rules.WATER_LEVEL - follow_node.global_position.y, 0.0)
		target = smoothstep(UNDERWATER_ENTER_DEPTH, UNDERWATER_FULL_DEPTH, depth)
		deep_target = underwater_depth_factor(depth)
	var weight := 1.0 - exp(-UNDERWATER_BLEND_SPEED * maxf(delta, 0.0))
	_underwater_blend = lerpf(_underwater_blend, target, weight)
	_underwater_depth_blend = lerpf(_underwater_depth_blend, deep_target, weight)

func _apply_underwater_fog() -> void:
	if env == null:
		return
	var daylight_fog := _ramp(FOG_KEYS, _hour)
	var weather_fog := daylight_fog.lerp(_weather_fog_color, _weather_fog_color_strength)
	var deep_fog := UNDERWATER_FOG_COLOR.lerp(UNDERWATER_DEEP_FOG_COLOR, _underwater_depth_blend)
	var underwater_multiplier := lerpf(1.0, underwater_fog_multiplier(_underwater_depth_blend), _underwater_blend)
	env.fog_light_color = weather_fog.lerp(deep_fog, _underwater_blend)
	env.fog_density = _quality_fog_density * _weather_fog_multiplier * underwater_multiplier
	var weather_ambient := _ambient_base_color.lerp(_weather_ambient_tint, _weather_ambient_tint_strength)
	env.ambient_light_color = weather_ambient.lerp(UNDERWATER_AMBIENT_COLOR, _underwater_blend)
	env.ambient_light_energy = _ambient_base_energy * _weather_ambient_energy_multiplier * lerpf(1.0, 0.68, _underwater_blend)

## Weather presentation follows the authoritative mirror flag; it never changes the simulation's weather.
func set_weather(value: String) -> void:
	var next_weather := normalise_weather(value)
	if next_weather == _weather:
		return
	_weather = next_weather
	var profile := weather_fog_profile(_weather)
	_weather_fog_target_multiplier = float(profile["fog_multiplier"])
	_weather_fog_target_color = profile["fog_color"] as Color
	_weather_fog_color_target_strength = float(profile["fog_color_strength"])
	_weather_ambient_target_tint = profile["ambient_tint"] as Color
	_weather_ambient_tint_target_strength = float(profile["ambient_tint_strength"])
	_weather_ambient_energy_target_multiplier = float(profile["ambient_energy_multiplier"])

func _update_weather_blend(delta: float) -> void:
	var weight := 1.0 - exp(-WEATHER_BLEND_SPEED * maxf(delta, 0.0))
	_weather_fog_multiplier = lerpf(_weather_fog_multiplier, _weather_fog_target_multiplier, weight)
	_weather_fog_color = _weather_fog_color.lerp(_weather_fog_target_color, weight)
	_weather_fog_color_strength = lerpf(_weather_fog_color_strength, _weather_fog_color_target_strength, weight)
	_weather_ambient_tint = _weather_ambient_tint.lerp(_weather_ambient_target_tint, weight)
	_weather_ambient_tint_strength = lerpf(_weather_ambient_tint_strength, _weather_ambient_tint_target_strength, weight)
	_weather_ambient_energy_multiplier = lerpf(_weather_ambient_energy_multiplier, _weather_ambient_energy_target_multiplier, weight)

static func normalise_weather(value: String) -> String:
	var weather := value.strip_edges().to_lower()
	return weather if ["clear", "rain", "storm", "fog"].has(weather) else "clear"

## Pure weather atmosphere profile shared by tests and runtime. No WorldEnvironment is created here.
static func weather_fog_profile(weather: String) -> Dictionary:
	match normalise_weather(weather):
		"rain":
			return {"fog_multiplier": 1.2, "fog_color": Color(0.42, 0.56, 0.7), "fog_color_strength": 0.28, "ambient_tint": Color(0.68, 0.76, 0.86), "ambient_tint_strength": 0.18, "ambient_energy_multiplier": 0.94}
		"storm":
			return {"fog_multiplier": 1.55, "fog_color": Color(0.28, 0.35, 0.5), "fog_color_strength": 0.4, "ambient_tint": Color(0.48, 0.56, 0.7), "ambient_tint_strength": 0.32, "ambient_energy_multiplier": 0.78}
		"fog":
			return {"fog_multiplier": 2.25, "fog_color": Color(0.66, 0.7, 0.72), "fog_color_strength": 0.48, "ambient_tint": Color(0.82, 0.84, 0.86), "ambient_tint_strength": 0.24, "ambient_energy_multiplier": 0.9}
		_:
			return {"fog_multiplier": 1.0, "fog_color": Color.WHITE, "fog_color_strength": 0.0, "ambient_tint": Color.WHITE, "ambient_tint_strength": 0.0, "ambient_energy_multiplier": 1.0}

## Pure depth response: shallow water keeps visibility; deeper water gradually gains denser, darker fog.
static func underwater_depth_factor(depth: float) -> float:
	return smoothstep(UNDERWATER_DEEP_START, UNDERWATER_DEEP_FULL, maxf(depth, 0.0))

static func underwater_fog_multiplier(depth_factor: float) -> float:
	return lerpf(UNDERWATER_FOG_MULTIPLIER, UNDERWATER_DEEP_FOG_MULTIPLIER, clampf(depth_factor, 0.0, 1.0))

static func underwater_bubbles_active(blend: float, has_follow: bool) -> bool:
	return has_follow and blend > 0.1

## Pure function: lighting values for a game hour (0..24). No Nodes are touched.
## Keys: sun_pos (unit vector toward the sun), light_from (unit vector toward the active light:
## sun by day, moon by night), sun_energy, sun_color, sky_top, horizon, fog, ambient, ambient_energy,
## night (0 = full day, 1 = full night).
static func compute(hour: float) -> Dictionary:
	var h := wrapf(hour, 0.0, 24.0)
	var a := (h - 6.0) / 24.0 * TAU
	var sun_pos := Vector3(cos(a), sin(a), 0.3).normalized()
	var elev := sun_pos.y
	var day := smoothstep(-0.1, 0.25, elev)
	var night := 1.0 - smoothstep(-0.15, 0.1, elev)
	var light_from := sun_pos if elev >= 0.0 else -sun_pos
	var glow := 1.0 - smoothstep(0.0, 0.35, absf(elev))     # strong near the horizon
	var sun_color := Color("#FFF4E0").lerp(Color("#FF9A5A"), glow * day)
	var energy := lerpf(0.25, 0.95, day)
	var top := _ramp(TOP_KEYS, h)
	var horizon := _ramp(HORIZON_KEYS, h)
	return {
		"sun_pos": sun_pos,
		"light_from": light_from,
		"sun_energy": energy,
		"sun_color": sun_color.lerp(Color("#8FA8FF"), night),
		"sky_top": top,
		"horizon": horizon,
		"fog": _ramp(FOG_KEYS, h),
		"ambient": top.lerp(Color.WHITE, 0.5),
		"ambient_energy": lerpf(0.3, 0.6, day),
		"night": night,
	}

static func _ramp(keys: Array, hour: float) -> Color:
	var n := keys.size()
	for i in n:
		var k0: Array = keys[i]
		var k1: Array = keys[(i + 1) % n]
		var h0 := float(k0[0])
		var h1 := float(k1[0])
		if i == n - 1:
			h1 += 24.0
		var hh := hour
		if hh < h0:
			hh += 24.0
		if hh >= h0 and hh <= h1:
			var t := 0.0 if h1 == h0 else (hh - h0) / (h1 - h0)
			return Color(str(k0[1])).lerp(Color(str(k1[1])), t)
	return Color(str((keys[0] as Array)[1]))

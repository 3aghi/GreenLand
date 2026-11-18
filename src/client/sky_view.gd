# STATUS: DONE
# PHASE: 1
# DEPENDS: net/game_client.gd
# SPEC: DirectionalLight3D + WorldEnvironment driven by mirror.hour: sun arc, sky and fog colour
#   ramps, stars and moon at night, ambient light, smooth interpolation between EVT_TIME
#   updates.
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
var _hour: float = 8.0
var _have_hour: bool = false
var _quality_stars_enabled := true

func _ready() -> void:
	_build()
	_apply(compute(_hour))

func bind(p_client: GameClient, p_follow: Node3D = null) -> void:
	client = p_client
	follow_node = p_follow

## Applies presentation-only settings; lighting time-of-day remains unchanged.
func set_quality(level: String) -> void:
	var profile := GraphicsQuality.profile_for(level)
	sun.shadow_enabled = bool(profile["sun_shadows"])
	sun.directional_shadow_max_distance = float(profile["shadow_distance"])
	sun.shadow_blur = float(profile["shadow_blur"])
	env.fog_density = float(profile["fog_density"])
	_quality_stars_enabled = bool(profile["stars"])
	_stars.visible = _quality_stars_enabled and float(compute(_hour)["night"]) > 0.02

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
	env.fog_density = 0.006
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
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

func _process(delta: float) -> void:
	if client != null:
		var target := client.mirror.hour
		if not _have_hour:
			_hour = target
			_have_hour = true
		_hour += delta * 24.0 / TimeSystem.DAY_LENGTH_SECONDS
		var diff := wrapf(target - _hour, -12.0, 12.0)
		_hour = wrapf(_hour + diff * clampf(delta * 2.0, 0.0, 1.0), 0.0, 24.0)
	_apply(compute(_hour))
	if follow_node != null:
		var p := follow_node.global_position
		_stars.global_position = p
		_moon.global_position = p + _last_moon_dir * SKY_RADIUS

var _last_moon_dir: Vector3 = Vector3.UP

func _apply(v: Dictionary) -> void:
	if sun == null:
		return
	var light_from := v["light_from"] as Vector3
	sun.global_transform = Transform3D(Basis.looking_at(-light_from, Vector3.UP), Vector3.ZERO)
	sun.light_energy = float(v["sun_energy"])
	sun.light_color = v["sun_color"] as Color
	_sky_mat.sky_top_color = v["sky_top"] as Color
	_sky_mat.sky_horizon_color = v["horizon"] as Color
	_sky_mat.ground_horizon_color = v["horizon"] as Color
	_sky_mat.ground_bottom_color = (v["sky_top"] as Color).darkened(0.4)
	env.ambient_light_color = v["ambient"] as Color
	env.ambient_light_energy = float(v["ambient_energy"])
	env.fog_light_color = v["fog"] as Color
	var night := float(v["night"])
	_star_mat.albedo_color = Color(1, 1, 1, night)
	_stars.visible = _quality_stars_enabled and night > 0.02
	_last_moon_dir = -(v["sun_pos"] as Vector3)
	_moon.visible = _last_moon_dir.y > -0.05 and night > 0.02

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

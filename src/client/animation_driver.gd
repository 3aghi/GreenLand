# STATUS: DONE
# PHASE: 1
# DEPENDS:
# SPEC: Procedural action animation for avatars and creatures (idle, walk, run, attack, gather,
#   hurt, death, wave, cast, mine, chop). Rotates bound child nodes; same API for future AnimationPlayer swap.
# API:
#   func set_state(state: String, speed: float) -> void
#   func update(dt: float) -> void
#   func bind(parts: Dictionary) -> void
#   func is_busy() -> bool
# NOTES: Missing parts are skipped. Quadrupeds use leg_l/r (front) and leg_bl/br (back).
class_name AnimationDriver
extends RefCounted

const ONE_SHOT_TIME := {
	"attack": 0.52,
	"gather": 0.42,
	"mine": 0.48,
	"chop": 0.50,
	"hurt": 0.32,
	"wave": 1.25,
	"cast": 0.70,
}
const DEATH_TIME := 0.75
const BLEND_TIME := 0.14          # cross-fade between states, seconds
const LEG_LENGTH := 0.9           # used to derive swing amplitude from stride length

var parts: Dictionary = {}
var state: String = "idle"
var speed: float = 0.0

var _rest: Dictionary = {}
var _rest_position: Dictionary = {}
var _phase: float = 0.0
var _clock: float = 0.0
var _state_time: float = 0.0
# Distance-driven locomotion: when the owner reports how far it really moved this frame, the walk cycle advances
# by distance (no foot sliding at any speed) and the swing amplitude follows the stride length.
var _travel_active := false
var _travel_dist := 0.0
var _travel_speed := 0.0
# Cross-fade: pose of the previous frame, blended into the new state's pose for BLEND_TIME.
var _from_pose: Dictionary = {}
var _last_pose: Dictionary = {}
var _from_position: Dictionary = {}
var _last_position: Dictionary = {}
var _blend := 1.0

func bind(p_parts: Dictionary) -> void:
	parts = p_parts
	_rest.clear()
	_rest_position.clear()
	_from_pose.clear()
	_last_pose.clear()
	_from_position.clear()
	_last_position.clear()
	_blend = 1.0
	_travel_active = false
	_travel_dist = 0.0
	_travel_speed = 0.0
	for k in parts:
		var n := parts[k] as Node3D
		if n != null:
			_rest[k] = n.rotation
			_rest_position[k] = n.position

func set_state(p_state: String, p_speed: float) -> void:
	speed = p_speed
	if p_state == state:
		return
	if is_busy() and p_state in ["idle", "walk", "run"]:
		return
	_begin_blend()
	state = p_state
	_state_time = 0.0

## Report real horizontal travel for the coming update() (metres moved this frame, and speed in m/s).
## Call every frame while moving; the report is consumed by the next update().
func set_travel(distance: float, metres_per_second: float) -> void:
	_travel_active = true
	_travel_dist = maxf(distance, 0.0)
	_travel_speed = maxf(metres_per_second, 0.0)

## Stride length (metres per full leg cycle) for a given ground speed.
static func stride_for_speed(mps: float) -> float:
	return clampf(0.9 + 0.35 * mps, 1.0, 3.4)

## Leg swing (radians) that matches a stride length with LEG_LENGTH legs, so feet do not slide.
static func swing_for_stride(stride: float) -> float:
	return asin(clampf(stride / (4.0 * LEG_LENGTH), 0.1, 0.92))

func _begin_blend() -> void:
	_from_pose = _last_pose.duplicate()
	_from_position = _last_position.duplicate()
	_blend = 0.0

func is_busy() -> bool:
	return state in ONE_SHOT_TIME and _state_time < float(ONE_SHOT_TIME[state])

func update(dt: float) -> void:
	_clock += dt
	_state_time += dt
	if state in ONE_SHOT_TIME and _state_time >= float(ONE_SHOT_TIME[state]):
		state = "idle"
		_state_time = 0.0
	var root_part := parts.get("root") as Node3D
	if root_part != null and root_part.has_meta("anim_player"):
		ModelOverride.play_for_state(root_part, state)   # imported model with its own clips
	_reset_pose()
	match state:
		"walk":
			_pose_locomotion(dt, 0.58, 7.2)
		"run":
			_pose_locomotion(dt, 1.05, 12.0)
		"attack":
			_pose_attack()
		"gather":
			_pose_gather()
		"mine":
			_pose_mine()
		"chop":
			_pose_chop()
		"cast":
			_pose_cast()
		"hurt":
			_pose_hurt()
		"wave":
			_pose_wave()
		"death":
			_pose_death()
		_:
			_pose_idle()
	_apply_blend(dt)
	_travel_active = false

## Cross-fade from the previous pose and remember this frame's pose for the next transition.
func _apply_blend(dt: float) -> void:
	if _blend < 1.0:
		_blend = minf(_blend + dt / BLEND_TIME, 1.0)
		var w := _blend * _blend * (3.0 - 2.0 * _blend)
		for k in _rest:
			var n := parts[k] as Node3D
			if n == null or not _from_pose.has(k): continue
			n.rotation = (_from_pose[k] as Vector3).lerp(n.rotation, w)
			if _from_position.has(k):
				n.position = (_from_position[k] as Vector3).lerp(n.position, w)
	for k in _rest:
		var n2 := parts[k] as Node3D
		if n2 != null:
			_last_pose[k] = n2.rotation
			_last_position[k] = n2.position

func _reset_pose() -> void:
	for k in _rest:
		var n := parts[k] as Node3D
		if n != null:
			n.rotation = _rest[k]
			n.position = _rest_position.get(k, n.position)

func _add_position(part: String, offset: Vector3) -> void:
	var n := parts.get(part) as Node3D
	if n == null:
		return
	var rest: Vector3 = _rest_position.get(part, n.position)
	n.position = rest + offset

func _add(part: String, euler: Vector3) -> void:
	var n := parts.get(part) as Node3D
	if n == null:
		return
	var rest: Vector3 = _rest.get(part, Vector3.ZERO)
	n.rotation = rest + euler

func _pose_idle() -> void:
	var breath := sin(_clock * 2.2) * 0.028
	_add("body", Vector3(breath * 0.45, 0, 0))
	_add("head", Vector3(breath * 0.6, sin(_clock * 0.7) * 0.03, 0))
	_add("arm_l", Vector3(0.04 + breath, 0, 0.08 + breath))
	_add("arm_r", Vector3(0.04 + breath, 0, -0.08 - breath))
	_add("tail", Vector3(0, sin(_clock * 2.8) * 0.32, 0))
	_add("cape", Vector3(-0.05 + sin(_clock * 1.5) * 0.025, 0, 0))
	_add("hair", Vector3(0.03 + sin(_clock * 1.9) * 0.03, sin(_clock * 1.4) * 0.02, 0))
	# subtle idle secondary motion (female pivots; no-op if missing)
	_add("chest", Vector3(breath * 1.2, 0, 0))
	_add("hips", Vector3(0, sin(_clock * 1.1) * 0.02, 0))

func _pose_locomotion(dt: float, amplitude: float, base_freq: float) -> void:
	if _travel_active:
		var stride := stride_for_speed(_travel_speed)
		_phase += TAU * _travel_dist / stride
		amplitude = swing_for_stride(stride)
	else:
		_phase += dt * (base_freq + clampf(speed, 0.0, 12.0) * 0.45)
	var s := sin(_phase)
	var c := cos(_phase)
	var bounce := absf(s) * amplitude * 0.10
	var run_boost := 1.35 if amplitude > 0.85 else 1.0
	# Alternating foot clearance is driven by the same distance phase as the leg swing.
	# The opposite foot stays lower during stance, reducing the "ice skating" look.
	var lift_l := pow(maxf(0.0, c), 1.5) * minf(0.18, amplitude * 0.16)
	var lift_r := pow(maxf(0.0, -c), 1.5) * minf(0.18, amplitude * 0.16)
	_add("leg_l", Vector3(s * amplitude, 0, s * 0.05))
	_add("leg_r", Vector3(-s * amplitude, 0, -s * 0.05))
	_add_position("leg_l", Vector3(0, lift_l, 0))
	_add_position("leg_r", Vector3(0, lift_r, 0))
	_add_position("body", Vector3(0, bounce * 0.42, 0))
	_add_position("hips", Vector3(0, -bounce * 0.16, 0))
	_add("leg_br", Vector3(s * amplitude * 0.95, 0, 0))
	_add("leg_bl", Vector3(-s * amplitude * 0.95, 0, 0))
	# arms counter-swing
	_add("arm_l", Vector3(-s * amplitude * 0.85, 0, 0.08))
	_add("arm_r", Vector3(s * amplitude * 0.85, 0, -0.08))
	# torso lean + sway
	_add("body", Vector3(0.06 + bounce + (0.12 if amplitude > 0.85 else 0.0), sin(_phase * 0.5) * 0.05, s * 0.06))
	_add("head", Vector3(-bounce * 0.5, 0, -s * 0.04))
	_add("tail", Vector3(0, s * 0.35, c * 0.1))
	_add("cape", Vector3(-0.15 - amplitude * 0.1 - absf(s) * 0.08, 0, s * 0.04))
	# Hair follows motion with lag-like sway (stronger when running)
	_add("hair", Vector3(
		0.14 * run_boost + amplitude * 0.12 + s * 0.08 * run_boost,
		c * 0.06 * run_boost,
		s * 0.05 * run_boost
	))
	# Female secondary motion: chest bounce + hip sway (parts only exist on female rig)
	# Vertical bounce on step + slight opposing phase for natural feel
	var chest_bounce := bounce * 2.4 * run_boost + absf(s) * 0.06 * run_boost
	_add("chest", Vector3(chest_bounce, s * 0.03 * run_boost, 0))
	# Hip sway opposite to step, stronger when running
	_add("hips", Vector3(
		-bounce * 0.6,
		s * 0.14 * run_boost,
		c * 0.05 * run_boost
	))

func _pose_attack() -> void:
	# wind-up → strike → recover
	var t := clampf(_state_time / float(ONE_SHOT_TIME["attack"]), 0.0, 1.0)
	var wind := clampf(t / 0.28, 0.0, 1.0)
	var strike := 0.0
	if t > 0.28:
		strike = sin(clampf((t - 0.28) / 0.45, 0.0, 1.0) * PI)
	var recover := 0.0
	if t > 0.75:
		recover = (t - 0.75) / 0.25
	var swing := -0.4 * wind + 2.35 * strike * (1.0 - recover)
	_add("arm_r", Vector3(-swing, 0.15 * strike, -0.35 * strike))
	_add("arm_l", Vector3(-0.55 * strike, 0, 0.25 * strike))
	_add("body", Vector3(0.08 * wind - 0.2 * strike, -0.45 * strike, 0.12 * strike))
	_add("head", Vector3(0.15 * wind + 0.25 * strike, 0, 0.08 * strike))
	_add("leg_l", Vector3(0.15 * strike, 0, 0))
	_add("leg_r", Vector3(-0.1 * strike, 0, 0))

func _pose_gather() -> void:
	var t := clampf(_state_time / float(ONE_SHOT_TIME["gather"]), 0.0, 1.0)
	var reach := sin(t * PI)
	_add("arm_r", Vector3(-1.15 * reach, 0.1 * reach, -0.35 * reach))
	_add("arm_l", Vector3(-0.35 * reach, 0, 0.18 * reach))
	_add("body", Vector3(-0.22 * reach, 0, 0.05 * reach))
	_add("head", Vector3(0.35 * reach, 0, 0))
	_add("leg_l", Vector3(0.08 * reach, 0, 0))

func _pose_mine() -> void:
	# overhead pick swing
	var t := clampf(_state_time / float(ONE_SHOT_TIME["mine"]), 0.0, 1.0)
	var up := clampf(t / 0.35, 0.0, 1.0)
	var down := 0.0
	if t > 0.35:
		down = sin(clampf((t - 0.35) / 0.5, 0.0, 1.0) * PI)
	_add("arm_r", Vector3(-1.8 * up + 2.6 * down, 0.2 * down, -0.25))
	_add("arm_l", Vector3(-0.3 * down, 0, 0.2 * down))
	_add("body", Vector3(-0.15 * up + 0.25 * down, 0, 0))
	_add("head", Vector3(0.2 * down, 0, 0))

func _pose_chop() -> void:
	# side chop with axe
	var t := clampf(_state_time / float(ONE_SHOT_TIME["chop"]), 0.0, 1.0)
	var wind := clampf(t / 0.3, 0.0, 1.0)
	var hit := 0.0
	if t > 0.3:
		hit = sin(clampf((t - 0.3) / 0.5, 0.0, 1.0) * PI)
	_add("arm_r", Vector3(-0.6 * wind - 1.4 * hit, 0.5 * wind - 0.8 * hit, -0.4 * hit))
	_add("arm_l", Vector3(-0.4 * hit, 0, 0.3 * hit))
	_add("body", Vector3(0.05 * wind - 0.15 * hit, -0.35 * hit, 0.2 * hit))
	_add("head", Vector3(0.2 * hit, 0, 0.1 * hit))

func _pose_cast() -> void:
	# raise both arms, hold, release
	var t := clampf(_state_time / float(ONE_SHOT_TIME["cast"]), 0.0, 1.0)
	var raise := clampf(t / 0.35, 0.0, 1.0)
	var hold := 1.0
	if t > 0.75:
		hold = 1.0 - (t - 0.75) / 0.25
	var k := raise * hold
	_add("arm_r", Vector3(-1.6 * k, 0.3 * k, -0.9 * k))
	_add("arm_l", Vector3(-1.5 * k, -0.3 * k, 0.9 * k))
	_add("body", Vector3(-0.08 * k, 0, 0))
	_add("head", Vector3(-0.15 * k, 0, 0))
	_add("hair", Vector3(0.1 * k, 0, 0))

func _pose_wave() -> void:
	var t := clampf(_state_time / float(ONE_SHOT_TIME["wave"]), 0.0, 1.0)
	var up := sin(minf(t * 5.5, 1.0) * PI * 0.5) * (1.0 - maxf(0.0, t - 0.82) / 0.18)
	_add("arm_r", Vector3(0.1, 0, -2.55 * up + sin(t * 28.0) * 0.35 * up))
	_add("head", Vector3(0, 0, 0.15 * up))
	_add("body", Vector3(0, 0, 0.05 * up))

func _pose_hurt() -> void:
	var t := clampf(_state_time / float(ONE_SHOT_TIME["hurt"]), 0.0, 1.0)
	var k := sin(t * PI)
	_add("body", Vector3(-0.4 * k, 0.15 * k, 0.18 * k))
	_add("head", Vector3(-0.35 * k, 0, 0.1 * k))
	_add("arm_l", Vector3(0.2 * k, 0, 0.75 * k))
	_add("arm_r", Vector3(0.2 * k, 0, -0.75 * k))
	_add("leg_l", Vector3(0.15 * k, 0, 0))
	_add("leg_r", Vector3(-0.1 * k, 0, 0))

func _pose_death() -> void:
	var t := clampf(_state_time / DEATH_TIME, 0.0, 1.0)
	var eased := 1.0 - pow(1.0 - t, 3.0)
	_add("root", Vector3(-PI * 0.5 * eased, 0.1 * eased, 0))
	_add("arm_l", Vector3(0.3 * eased, 0, 0.6 * eased))
	_add("arm_r", Vector3(0.3 * eased, 0, -0.6 * eased))
	_add("head", Vector3(0.4 * eased, 0, 0))
	_add("leg_l", Vector3(0.2 * eased, 0, 0))
	_add("leg_r", Vector3(-0.15 * eased, 0, 0))

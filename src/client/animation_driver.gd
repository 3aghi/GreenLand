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
#   Humanoid rigs (parts shin_l/r present: the main character, male + female) get a full biomechanical gait: knee
#   flexion in swing and loading, heel-to-toe foot roll, pelvis rotation/drop, shoulder counter-rotation, elbow
#   flexion, forward lean, and a bob computed from the legs' real reach so the planted foot stays on the ground.
#   Sign conventions (front is -Z): hanging limb +x = swings forward, shin -x = knee bend, fore +x = elbow bend,
#   torso +x = leans BACK (forward lean is negative), foot +x = toe up.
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
	# humanoid action moves (HumanoidMoves); durations for humanoid rigs come from HumanoidMoves.DURATION
	"slash": 0.58, "thrust": 0.58, "smash": 0.78, "punch": 0.42, "bow": 1.15, "shoot": 0.6,
	"fish_cast": 1.0, "fish_catch": 1.1, "sickle": 0.6, "hammer": 0.68, "eat": 1.5, "jump": 0.75,
	"look": 2.6, "stretch": 2.2, "climb": 1.6, "cheer": 1.7, "flex": 1.9, "curtsy": 2.1, "dance": 3.2, "handshake": 2.0,
}
## What follows a finished one-shot (fishing keeps the rod out after the cast).
const CHAIN := {"fish_cast": "fish_wait"}
const DEATH_TIME := 0.75
const BLEND_TIME := 0.14          # cross-fade between states, seconds
const LEG_LENGTH := 0.9           # used to derive swing amplitude from stride length
const THIGH_LEN := 0.44           # humanoid leg segments: hip -> knee, knee -> ankle (the sole sits ~0.045 below the ankle)
const SHIN_LEN := 0.42
const GAIT_EXCURSION := 0.88      # max fore/aft travel of a planted foot relative to the hip (m); bounds step size vs. leg length

var parts: Dictionary = {}
var state: String = "idle"
var combo := 0                    # counts started attacks: picks the next sword / punch variant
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
# Humanoid rig support (see NOTES).
var _humanoid := false
var _has_hips := false
var _hips_under_body := false     # procedural rig: hips pivot is a child of body; imported skeleton: spine under pelvis
var _rest_root_pos := Vector3.ZERO
var _root_target := Vector3.ZERO  # per-frame root offset requested by the active pose (bob, crouch, sway)
var _root_off := Vector3.ZERO     # smoothed version actually applied
var _style: Dictionary = {}      # per-rig gait style (parts["_gait_style"])
var _thigh := THIGH_LEN           # per-rig leg segment lengths (parts["_thigh_len"] / parts["_shin_len"] override the defaults)
var _shin := SHIN_LEN
var _gait_w := 0.0                # 0 -> 1 while the gait settles in after a state change (root height follows it exactly)
# Creature rigs (no humanoid skeleton): quadrupeds, birds, dragons, slimes, scorpions, turtles. See "Creature poses" below.
var flying := false               # airborne winged creature (set by CreatureView): flaps in walk/run, hovers in idle
var reach := 0.3                  # body length scale in metres for lunges / knock-back / hops (CreatureView sets it from the creature size)
var wing_hz := 4.0                # wing beats per second while flying (big wings beat slowly)
var _rest_scale: Dictionary = {}
var _winged := false              # has wing_l and wing_r
var _quad := false                # has a hind leg pair (leg_bl)
var _legless := false             # no legs at all (slime)
var _armless := false             # no arm_r to swing: attacks, flinches and dies with the whole body
var _death_side := 1.0            # which side a dying creature topples to

func bind(p_parts: Dictionary) -> void:
	parts = p_parts
	_rest.clear()
	_rest_scale.clear()
	for k in parts:
		if parts[k] is Node3D:                    # parts may also carry plain numbers (_thigh_len / _shin_len)
			_rest[k] = (parts[k] as Node3D).rotation
			_rest_scale[k] = (parts[k] as Node3D).scale
	_humanoid = parts.get("shin_l") != null and parts.get("shin_r") != null
	_winged = parts.get("wing_l") != null and parts.get("wing_r") != null
	_quad = parts.get("leg_bl") != null
	_legless = not _humanoid and parts.get("leg_l") == null
	_armless = not _humanoid and parts.get("arm_r") == null
	_has_hips = parts.get("hips") != null
	var hips_n := parts.get("hips") as Node3D
	var body_n := parts.get("body") as Node3D
	_hips_under_body = hips_n != null and body_n != null and hips_n.get_parent() == body_n
	var root_n := parts.get("root") as Node3D
	_rest_root_pos = root_n.position if root_n != null else Vector3.ZERO
	_root_off = Vector3.ZERO
	_style = parts.get("_gait_style", {}) as Dictionary
	_thigh = float(parts.get("_thigh_len", THIGH_LEN))
	_shin = float(parts.get("_shin_len", SHIN_LEN))

func set_state(p_state: String, p_speed: float) -> void:
	speed = p_speed
	if p_state == state:
		return
	if is_busy() and p_state in ["idle", "walk", "run"]:
		return
	if state in ["fish_wait", "fish_reel"] and p_state == "idle":
		return                       # standing still keeps the rod out; walking away cancels it
	_begin_blend()
	state = p_state
	_state_time = 0.0
	if p_state in ["slash", "punch", "attack"]: combo += 1      # alternates the sword / punch variants
	if p_state == "death": _death_side = -1.0 if (Time.get_ticks_usec() / 997) % 2 == 0 else 1.0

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

## Length of a one-shot; humanoid rigs use the longer, hand-keyed durations.
func one_shot_time(st: String) -> float:
	if _humanoid and HumanoidMoves.DURATION.has(st): return float(HumanoidMoves.DURATION[st])
	return float(ONE_SHOT_TIME.get(st, 0.0))

func is_busy() -> bool:
	return state in ONE_SHOT_TIME and _state_time < one_shot_time(state)

func update(dt: float) -> void:
	_clock += dt
	_state_time += dt
	if state in ONE_SHOT_TIME and _state_time >= one_shot_time(state):
		state = str(CHAIN.get(state, "idle"))
		_state_time = 0.0
	var root_part := parts.get("root") as Node3D
	if root_part != null and root_part.has_meta("anim_player"):
		ModelOverride.play_for_state(root_part, state)   # imported model with its own clips
	_reset_pose()
	_root_target = Vector3.ZERO
	if state != "walk" and state != "run": _gait_w = 0.0
	var move := state
	if _humanoid and move == "attack": move = "punch"
	if _humanoid and HumanoidMoves.handles(move):
		var dur := one_shot_time(move)
		HumanoidMoves.apply(self, move, clampf(_state_time / maxf(dur, 0.001), 0.0, 1.0), combo, _clock, _sv("move_amp", 1.0))
		_apply_blend(dt)
		_apply_root_motion(dt)
		_travel_active = false
		return
	match state:
		"slash", "thrust", "smash", "bow", "shoot", "punch":
			_pose_attack()
		"hammer", "sickle", "eat":
			_pose_gather()
		"fish_cast", "fish_catch":
			_pose_cast()
		"walk":
			if _humanoid: _pose_gait(dt)
			else: _pose_locomotion(dt, 0.58, 7.2)
		"run":
			if _humanoid: _pose_gait(dt)
			else: _pose_locomotion(dt, 1.05, 12.0)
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
		"ride":
			_pose_ride()
		_:
			if _humanoid: _pose_idle_humanoid()
			else: _pose_idle()
	_apply_blend(dt)
	_apply_root_motion(dt)
	_apply_creature_root()
	_travel_active = false

## Humanoid root offset (body bob, crouch drop, weight shift), smoothed so state changes never pop.
func _apply_root_motion(dt: float) -> void:
	if not _humanoid: return
	var root_part := parts.get("root") as Node3D
	if root_part == null: return
	if state in ["walk", "run"]:
		_root_off.x = lerpf(_root_off.x, _root_target.x, 1.0 - exp(-24.0 * dt))   # y was already smoothed by the gait
	else:
		_root_off = _root_off.lerp(_root_target, 1.0 - exp(-24.0 * dt))
	root_part.position = _rest_root_pos + _root_off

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
			n.scale = _rest_scale.get(k, Vector3.ONE)       # creature poses squash/stretch parts (slime hop, bite recoil)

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
	if _winged:
		if flying: _wings_flap(0.55, 0.55)             # hovering
		else: _wing_pose(0.03 * sin(_clock * 1.7))     # folded, with a faint shuffle
	if _legless:
		_squash(1.0 + 0.04 * sin(_clock * 2.2))        # a slime breathes by squashing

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
	_pose_creature_extras(amplitude, s)

# ---------------------------------------------------------------------------
# Humanoid gait and helpers
# ---------------------------------------------------------------------------

## Smooth periodic bump: 1 at `center`, 0 beyond `half_width` (all in radians of gait phase).
static func _bump(phase: float, center: float, half_width: float) -> float:
	var d := wrapf(phase - center, -PI, PI)
	if absf(d) >= half_width: return 0.0
	return 0.5 * (1.0 + cos(PI * d / half_width))

## Gait parameters for a ground speed (m/s). Everything is continuous in speed, so walk -> jog -> sprint has no seams.
## duty = fraction of the cycle a foot is planted (long for a walk, short for a sprint, which adds a flight phase).
static func gait_for_speed(mps: float, leg_len: float = THIGH_LEN + SHIN_LEN, stride_mul: float = 1.0) -> Dictionary:
	var g := smoothstep(1.2, 6.7, mps)
	var k := leg_len / (THIGH_LEN + SHIN_LEN)                # shorter legs: shorter strides, higher cadence, lower foot lift
	var stride := stride_for_speed(mps) * k * stride_mul
	var duty := clampf(GAIT_EXCURSION * k / stride, 0.3, 0.64)
	return {
		"g": g,
		"stride": stride,                                    # metres per full left+right cycle
		"duty": duty,
		"excursion": stride * duty,                          # how far a planted foot travels back relative to the hip
		"clearance": lerpf(0.07, 0.17, g) * k,               # swing-foot lift
		"lean": lerpf(0.03, 0.21, g),                        # forward trunk lean
		"elbow": lerpf(0.22, 1.25, g),                       # mean elbow flexion
		"arm": lerpf(0.35, 0.8, g),                          # arm swing amplitude, rad
	}

## Vertical distance from the hip to the ankle for a hip angle and knee flexion (two-segment leg).
static func leg_reach(hip: float, knee: float, thigh: float = THIGH_LEN, shin: float = SHIN_LEN) -> float:
	return thigh * cos(hip) + shin * cos(hip - knee)

## Hip drop needed to keep a planted ankle at horizontal offset x from the hip (the leg is an inverted pendulum).
static func stance_drop(x: float, thigh: float = THIGH_LEN, shin: float = SHIN_LEN) -> float:
	var l := thigh + shin
	return l - sqrt(maxf(l * l - x * x, 0.04))

## Two-bone leg IK in the sagittal plane. (x, down) is the ankle relative to the hip (x forward, down positive).
## Returns [hip angle, knee flexion]. The target is pulled in to the leg's reach, keeping the vertical distance.
static func solve_leg(x: float, down: float, thigh: float = THIGH_LEN, shin: float = SHIN_LEN) -> Array:
	var l := thigh + shin
	var d := clampf(down, 0.12, l - 0.002)
	var reach := sqrt(maxf(l * l - d * d, 0.0))
	var xr := clampf(x, -reach + 0.002, reach - 0.002)
	var r := sqrt(xr * xr + d * d)
	var cos_knee := clampf((thigh * thigh + shin * shin - r * r) / (2.0 * thigh * shin), -1.0, 1.0)
	var knee := PI - acos(cos_knee)                                  # 0 = straight
	var cos_h := clampf((thigh * thigh + r * r - shin * shin) / (2.0 * thigh * r), -1.0, 1.0)
	var hip := atan2(xr, d) + acos(cos_h)                            # the knee points forward of the hip->ankle line
	return [hip, knee]

## Pose one leg (side 0 = left, 1 = right): hip flexion, knee flexion and an ankle that keeps the foot flat
## (`foot_extra` adds toe-up / toe-down on top). Returns the vertical hip->ankle reach for ground contact.
func _set_leg(side: int, hip: float, knee: float, foot_extra: float = 0.0) -> float:
	var sfx := "_l" if side == 0 else "_r"
	_add("leg" + sfx, Vector3(hip, 0, 0))
	_add("shin" + sfx, Vector3(-knee, 0, 0))
	_add("foot" + sfx, Vector3(clampf(-(hip - knee) + foot_extra, -0.95, 0.7), 0, 0))
	return leg_reach(hip, knee, _thigh, _shin)

## Put the supporting foot on the ground: the root drops by however much the longest leg has shortened.
func _ground_root(reach_a: float, reach_b: float) -> void:
	_root_target.y += maxf(maxf(reach_a, reach_b) - (_thigh + _shin), -0.24)

## Absolute pelvis / torso orientation -> part rotations for either rig layout (see _hips_under_body).
## torso_pitch: negative leans forward; chest_share of it goes to the chest pivot when the rig has one.
func _pose_core(pelvis_yaw: float, pelvis_roll: float, torso_yaw: float, torso_roll: float, torso_pitch: float, chest_share: float = 0.35) -> void:
	var share := chest_share if parts.get("chest") != null else 0.0
	var body_pitch := torso_pitch * (1.0 - share)
	if not _has_hips:
		_add("body", Vector3(body_pitch, torso_yaw, torso_roll))
	elif _hips_under_body:
		_add("body", Vector3(body_pitch, torso_yaw, torso_roll))
		_add("hips", Vector3(0, pelvis_yaw - torso_yaw, pelvis_roll - torso_roll))
	else:
		_add("hips", Vector3(0, pelvis_yaw, pelvis_roll))
		_add("body", Vector3(body_pitch, torso_yaw - pelvis_yaw, torso_roll - pelvis_roll))
	_add("chest", Vector3(torso_pitch * share, 0, 0))

## Distance-driven gait with inverse kinematics: each planted foot is pinned to the ground and slides back at exactly
## the body's speed (no foot skating at any speed); the swing foot follows a smooth lifted arc; the hip height comes
## from the leg geometry (bob), so the feet never sink into or float above the ground.
func _pose_gait(dt: float) -> void:
	var mps := _travel_speed if _travel_active else maxf(speed, 0.6)
	var gp := gait_for_speed(mps, _thigh + _shin, _sv("stride", 1.0))
	var g: float = gp["g"]
	var stride: float = gp["stride"]
	var duty: float = gp["duty"]
	var excursion: float = gp["excursion"]
	if _travel_active:
		_phase += TAU * _travel_dist / stride
	else:
		_phase += TAU * dt * mps / stride
	# Per-leg foot trajectory (x forward of the hip, lift above the ground) and how firmly it is planted.
	var xs := [0.0, 0.0]
	var lift := [0.0, 0.0]
	var prog := [0.0, 0.0]          # progress through stance (u) or swing (w)
	var in_stance := [true, true]
	var psis := [0.0, 0.0]
	var drop := 0.0
	var any_stance := false
	var spring := lerpf(0.012, 0.05, g)   # extra knee compression at mid-stance (small in a walk, springy in a run)
	for side in 2:
		var psi := fposmod((_phase + PI * float(side)) / TAU, 1.0)
		psis[side] = psi
		if psi < duty:
			var u := psi / duty
			xs[side] = 0.5 * excursion * (1.0 - 2.0 * u)
			drop = maxf(drop, stance_drop(float(xs[side]), _thigh, _shin) + spring * sin(PI * u))
			any_stance = true
			prog[side] = u
		else:
			var w := (psi - duty) / (1.0 - duty)
			# Cubic Hermite from toe-off to heel strike; both ends keep the stance velocity (-stride/cycle), so the
			# foot leaves and lands moving backward with the ground: no jerk at the transitions.
			var m := -excursion * (1.0 - duty) / duty
			var w2 := w * w
			var w3 := w2 * w
			xs[side] = (2.0 * w3 - 3.0 * w2 + 1.0) * (-0.5 * excursion) + (w3 - 2.0 * w2 + w) * m \
				+ (-2.0 * w3 + 3.0 * w2) * (0.5 * excursion) + (w3 - w2) * m
			lift[side] = float(gp["clearance"]) * pow(sin(PI * w), 1.3)
			prog[side] = w
			in_stance[side] = false
	# Hip height. Planted: exactly as low as the planted foot's reach demands (inverted pendulum). Flight phase of a run
	# (both feet in the air): a parabola from the take-off height up to an apex and back down to the landing height.
	if not any_stance:
		var edge := stance_drop(0.5 * excursion, _thigh, _shin)
		var p := minf(float(psis[0]), float(psis[1]))
		var wf := clampf((p - duty) / maxf(0.5 - duty, 0.001), 0.0, 1.0)
		drop = edge - 4.0 * (edge + 0.035 * g) * wf * (1.0 - wf)
	var target_y: float = -drop
	_gait_w = minf(_gait_w + dt / 0.12, 1.0)
	_root_off.y = lerpf(_root_off.y, target_y, lerpf(0.15, 1.0, _gait_w))
	_root_target.y = _root_off.y
	_root_target.x += 0.03 * cos(_phase) * (1.0 - 0.5 * g) * _sv("sway", 1.0)   # the body sways over the supporting foot
	var stand := _thigh + _shin
	for side in 2:
		var down: float = stand + _root_off.y - float(lift[side])
		var sol := solve_leg(float(xs[side]), down, _thigh, _shin)
		var hip: float = sol[0]
		var knee: float = sol[1]
		var shin_world := hip - knee
		# Ankle: net foot pitch is toe-up at heel strike, flat through stance, pushing off (toe down) at the end;
		# in swing it eases from toe-down back to toe-up. The local ankle angle is that minus the shin's pitch.
		var net := 0.0
		if in_stance[side]:
			var u2: float = prog[side]
			net = 0.22 * (1.0 - smoothstep(0.0, 0.25, u2)) - 0.5 * smoothstep(0.78, 1.0, u2)
		else:
			net = -0.5 + 0.72 * smoothstep(0.0, 0.6, float(prog[side]))
		var sfx := "_l" if side == 0 else "_r"
		_add("leg" + sfx, Vector3(hip, 0, 0))
		_add("shin" + sfx, Vector3(-knee, 0, 0))
		_add("foot" + sfx, Vector3(clampf(net - shin_world, -0.95, 0.7), 0, 0))
	# Pelvis turns toward the leading leg, the shoulders counter-rotate; the pelvis drops on the swing side.
	var yaw := sin(_phase)
	var pelvis_yaw := -lerpf(0.10, 0.16, g) * yaw * _sv("pelvis_yaw", 1.0)
	var pelvis_roll := 0.05 * cos(_phase) * _sv("pelvis_roll", 1.0)
	var torso_yaw := lerpf(0.09, 0.2, g) * yaw * _sv("torso_yaw", 1.0)
	var torso_roll := -0.02 * cos(_phase) * _sv("torso_roll", 1.0)
	var lean: float = float(gp["lean"]) + _sv("lean", 0.0)
	var nod := absf(sin(_phase)) * 0.02
	_pose_core(pelvis_yaw, pelvis_roll, torso_yaw, torso_roll, -lean - nod)
	# Head stays level and looks where the body goes.
	_add("head", Vector3(lean * 0.85 - nod * 0.6, -torso_yaw * 0.8, -torso_roll * 0.8))
	# Arms swing against their own-side leg; the elbow folds more as the hand comes forward.
	var arm_amp: float = float(gp["arm"]) * _sv("arm", 1.0)
	var elbow: float = float(gp["elbow"]) + _sv("elbow", 0.0)
	for side in 2:
		var ph2 := _phase + PI * float(side)
		var swing := -arm_amp * (sin(ph2) + 0.1 * sin(2.0 * ph2)) + 0.05
		var sfx2 := "_l" if side == 0 else "_r"
		var inward := (0.08 - 0.07 * g) * (1.0 if side == 0 else -1.0)
		_add("arm" + sfx2, Vector3(swing, 0, inward))
		_add("fore" + sfx2, Vector3(clampf(elbow + 0.55 * swing, 0.08, 2.2), 0, 0))
	# Hair and cape trail behind the movement, with a bounce at each footfall.
	var trail := 0.1 + 0.4 * g
	_add("hair", Vector3(-trail - 0.06 * absf(sin(_phase)), cos(_phase) * 0.05, sin(_phase) * 0.04))
	_add("cape", Vector3(-0.12 - 0.5 * g - 0.06 * absf(sin(_phase)), 0, sin(_phase) * 0.05))
	_add("tail", Vector3(0, sin(_phase) * 0.35, cos(_phase) * 0.1))

## Per-character gait style (parts["_gait_style"], e.g. male / female presets in OwnerHeroes); 1.0 / 0.0 = neutral.
func _sv(key: String, neutral: float) -> float:
	return float(_style.get(key, neutral))

func _pose_idle_humanoid() -> void:
	var breath := sin(_clock * 2.2) * 0.028
	var shift := sin(_clock * 0.5)                      # slow weight shift from one foot to the other
	_root_target.x += 0.012 * shift
	_pose_core(0.0, 0.03 * shift, sin(_clock * 0.37) * 0.04, -0.02 * shift, breath * 0.45)
	_add("head", Vector3(breath * 0.6 + sin(_clock * 0.9) * 0.015, sin(_clock * 0.37 + 1.0) * 0.13, 0.01 * shift))
	_add("arm_l", Vector3(0.04 + breath, 0, 0.08 + breath))
	_add("arm_r", Vector3(0.04 + breath, 0, -0.08 - breath))
	_add("fore_l", Vector3(0.2 + 0.04 * sin(_clock * 1.3), 0, 0))
	_add("fore_r", Vector3(0.2 + 0.04 * sin(_clock * 1.3 + 1.7), 0, 0))
	_add("tail", Vector3(0, sin(_clock * 2.8) * 0.32, 0))
	_add("cape", Vector3(-0.05 + sin(_clock * 1.5) * 0.025, 0, 0))
	_add("hair", Vector3(-0.03 + sin(_clock * 1.9) * 0.03, sin(_clock * 1.4) * 0.02, 0))

## Seated astride a mount (state "ride", `speed` = the mount's speed in m/s): thighs forward and apart, shins hanging,
## hands forward on the reins. At a gallop the torso leans into the wind and the whole body rocks with the gait.
## Not the same as a generic "sit": that one has to stay free for other features (see docs/team/BOARD.md).
func _pose_ride() -> void:
	var pace := clampf(speed / 6.0, 0.0, 1.6)           # 0 standing, ~1 canter, 1.6 flat-out gallop
	var rock := sin(_clock * (5.5 + 5.0 * pace)) * (0.012 + 0.035 * pace)
	_root_target.y += rock - 0.04                        # sink slightly into the saddle
	_pose_core(0.0, 0.0, 0.0, 0.0, -0.05 - 0.28 * pace + rock * 1.5)
	for side in ["_l", "_r"]:
		var sgn := 1.0 if side == "_l" else -1.0
		_add("leg" + side, Vector3(1.0 + 0.1 * pace, 0.0, sgn * 0.34))      # thigh forward, knee out around the barrel
		_add("shin" + side, Vector3(-1.05, 0.0, 0.0))                          # knee bent, shin hangs down the flank
		_add("foot" + side, Vector3(0.35, 0.0, 0.0))
		_add("arm" + side, Vector3(0.55 + 0.1 * pace, 0.0, sgn * 0.12))     # reins
		_add("fore" + side, Vector3(0.7, 0.0, 0.0))
	_add("head", Vector3(0.12 * pace + 0.02 * sin(_clock * 0.9), sin(_clock * 0.37) * 0.08, 0.0))
	_add("cape", Vector3(-0.2 - 0.35 * pace, 0.0, 0.0))
	_add("hair", Vector3(0.1 + 0.25 * pace + rock * 2.0, 0.0, 0.0))
	_add("tail", Vector3(0.0, sin(_clock * 2.8) * 0.32, 0.0))

## Symmetric crouch (0..1): hips and knees fold, feet stay flat, the body drops to keep the feet on the ground.
func _crouch(amount: float) -> void:
	var r_l := _set_leg(0, 0.55 * amount, 1.05 * amount)
	var r_r := _set_leg(1, 0.55 * amount, 1.05 * amount)
	_ground_root(r_l, r_r)

func _pose_attack() -> void:
	if _armless:
		_pose_creature_attack()
		return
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
	if _humanoid:
		# elbow folds in the wind-up and snaps straight on the strike; the front foot steps into a lunge
		_add("fore_r", Vector3(1.25 * wind * (1.0 - strike) + 0.12, 0, 0))
		_add("fore_l", Vector3(0.25 + 0.7 * strike, 0, 0))
		var lunge := strike * (1.0 - recover)
		var r_a := _set_leg(0, 0.5 * lunge, 0.55 * lunge)
		var r_b := _set_leg(1, -0.35 * lunge, 0.25 * lunge)
		_ground_root(r_a, r_b)

func _pose_gather() -> void:
	var t := clampf(_state_time / float(ONE_SHOT_TIME["gather"]), 0.0, 1.0)
	var reach := sin(t * PI)
	_add("arm_r", Vector3(-1.15 * reach, 0.1 * reach, -0.35 * reach))
	_add("arm_l", Vector3(-0.35 * reach, 0, 0.18 * reach))
	_add("body", Vector3(-0.22 * reach, 0, 0.05 * reach))
	_add("head", Vector3(0.35 * reach, 0, 0))
	_add("leg_l", Vector3(0.08 * reach, 0, 0))
	if _humanoid:
		_add("fore_r", Vector3(0.55 * reach + 0.1, 0, 0))
		_add("fore_l", Vector3(0.35 * reach + 0.15, 0, 0))
		_crouch(0.8 * reach)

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
	if _humanoid:
		_add("fore_r", Vector3(1.0 * up * (1.0 - down) + 0.2, 0, 0))
		_add("fore_l", Vector3(0.5 * up + 0.2, 0, 0))
		_crouch(0.3 * maxf(up * (1.0 - down), down))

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
	if _humanoid:
		_add("fore_r", Vector3(1.0 * wind * (1.0 - hit) + 0.15, 0, 0))
		_add("fore_l", Vector3(0.45 * wind + 0.2, 0, 0))
		var stance := maxf(wind * 0.5, hit)
		var r_a := _set_leg(0, 0.28 * stance, 0.5 * stance)
		var r_b := _set_leg(1, -0.22 * stance, 0.35 * stance)
		_ground_root(r_a, r_b)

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
	if _humanoid:
		_add("fore_r", Vector3(0.35 * k + 0.1, 0, 0))
		_add("fore_l", Vector3(0.35 * k + 0.1, 0, 0))
		_crouch(0.12 * k)

func _pose_wave() -> void:
	var t := clampf(_state_time / float(ONE_SHOT_TIME["wave"]), 0.0, 1.0)
	var up := sin(minf(t * 5.5, 1.0) * PI * 0.5) * (1.0 - maxf(0.0, t - 0.82) / 0.18)
	_add("arm_r", Vector3(0.1, 0, -2.55 * up + sin(t * 28.0) * 0.35 * up))
	_add("head", Vector3(0, 0, 0.15 * up))
	_add("body", Vector3(0, 0, 0.05 * up))
	if _humanoid:
		_add("fore_r", Vector3(0.5 * up, 0, sin(t * 28.0) * 0.45 * up))
		_add("fore_l", Vector3(0.2, 0, 0))

func _pose_hurt() -> void:
	if _armless:
		_pose_creature_hurt()
		return
	var t := clampf(_state_time / float(ONE_SHOT_TIME["hurt"]), 0.0, 1.0)
	var k := sin(t * PI)
	_add("body", Vector3(-0.4 * k, 0.15 * k, 0.18 * k))
	_add("head", Vector3(-0.35 * k, 0, 0.1 * k))
	_add("arm_l", Vector3(0.2 * k, 0, 0.75 * k))
	_add("arm_r", Vector3(0.2 * k, 0, -0.75 * k))
	_add("leg_l", Vector3(0.15 * k, 0, 0))
	_add("leg_r", Vector3(-0.1 * k, 0, 0))
	if _humanoid:
		_add("fore_l", Vector3(0.5 * k + 0.2, 0, 0))
		_add("fore_r", Vector3(0.5 * k + 0.2, 0, 0))
		var r_a := _set_leg(0, 0.2 * k, 0.4 * k)
		var r_b := _set_leg(1, 0.1 * k, 0.3 * k)
		_ground_root(r_a, r_b)

func _pose_death() -> void:
	if _armless:
		_pose_creature_death()
		return
	var t := clampf(_state_time / DEATH_TIME, 0.0, 1.0)
	var eased := 1.0 - pow(1.0 - t, 3.0)
	_add("root", Vector3(-PI * 0.5 * eased, 0.1 * eased, 0))
	_add("arm_l", Vector3(0.3 * eased, 0, 0.6 * eased))
	_add("arm_r", Vector3(0.3 * eased, 0, -0.6 * eased))
	_add("head", Vector3(0.4 * eased, 0, 0))
	_add("leg_l", Vector3(0.2 * eased, 0, 0))
	_add("leg_r", Vector3(-0.15 * eased, 0, 0))
	if _humanoid:
		# knees buckle first, then the body topples (the root rotation above)
		var buckle := clampf(t / 0.55, 0.0, 1.0)
		_add("fore_l", Vector3(0.3 + 0.5 * eased, 0, 0))
		_add("fore_r", Vector3(0.3 + 0.5 * eased, 0, 0))
		var r_a := _set_leg(0, 0.7 * buckle, 1.3 * buckle)
		var r_b := _set_leg(1, 0.5 * buckle, 1.0 * buckle)
		_ground_root(r_a, r_b)

# ---------------------------------------------------------------------------
# Creature poses: rigs without arms (quadrupeds, birds, dragons, slimes, scorpions, turtles). They attack, flinch and
# die with the whole body; winged ones flap. Imported models with their own clips are untouched (clips drive them).
# Sign conventions (front is -Z): body/head +x = nose UP (-x = nose down); a hanging leg +x = foot swings forward;
# tail +x = tail DOWN (-x = raised); _wing_pose(angle > 0) lifts both wing tips. Offsets are in the rig's own axes.
# ---------------------------------------------------------------------------

## Add on top of what the state already posed (unlike _add, which sets rest + euler).
func _nudge(part: String, euler: Vector3) -> void:
	var n := parts.get(part) as Node3D
	if n != null: n.rotation += euler

## Both wing tips up by `angle` radians (mirror-symmetric); `sweep` > 0 sweeps them forward.
func _wing_pose(angle: float, sweep: float = 0.0) -> void:
	_add("wing_r", Vector3(0.0, sweep, angle))
	_add("wing_l", Vector3(0.0, -sweep, -angle))

## Flapping flight: fast upstroke, strong downstroke, the body heaves against the wings.
func _wings_flap(hz_mul: float, amp_mul: float) -> void:
	var ph := _clock * TAU * wing_hz * hz_mul
	var up := sin(ph)
	_wing_pose(0.12 + 0.85 * amp_mul * up, -0.2 * amp_mul * cos(ph))
	_nudge("body", Vector3(-0.05 * amp_mul * up, 0.0, 0.0))
	_root_target.y -= 0.06 * reach * amp_mul * up

func _scale_part(part: String, factor: Vector3) -> void:
	var n := parts.get(part) as Node3D
	if n != null: n.scale = (_rest_scale.get(part, Vector3.ONE) as Vector3) * factor

## Volume-preserving squash (y_scale < 1) or stretch of the body.
func _squash(y_scale: float) -> void:
	var xz := 1.0 / sqrt(maxf(y_scale, 0.2))
	_scale_part("body", Vector3(xz, y_scale, xz))

## Extras on top of the generic walk/run cycle: wing flaps and tucked legs in flight, a flutter for running birds,
## hops for slimes. `amplitude` is the swing of the current gait, `s` its sine phase.
func _pose_creature_extras(amplitude: float, s: float) -> void:
	if _winged:
		if flying:
			_wings_flap(1.35 if amplitude > 0.85 else 1.0, 1.0)
			_add("leg_l", Vector3(-0.55, 0.0, 0.05))      # legs trail behind the body while airborne
			_add("leg_r", Vector3(-0.55, 0.0, -0.05))
			_add("leg_bl", Vector3(-0.8, 0.0, 0.05))
			_add("leg_br", Vector3(-0.8, 0.0, -0.05))
		elif not _quad and amplitude > 0.85:
			_wing_pose(0.3 + 0.35 * sin(_clock * TAU * wing_hz * 1.6))     # a running bird flutters
		else:
			_wing_pose(0.02 * s)                                               # folded while walking
	if _legless:
		var hop := absf(sin(_phase * 0.5))              # one hop per half cycle: squashed on landing, stretched in the air
		_root_target.y += 0.35 * reach * hop
		_squash(0.82 + 0.32 * hop)

## Bite / pounce / slam: coil back, then lunge forward and down, then recover.
func _pose_creature_attack() -> void:
	var t := clampf(_state_time / float(ONE_SHOT_TIME["attack"]), 0.0, 1.0)
	var coil := smoothstep(0.0, 0.3, t) * (1.0 - smoothstep(0.3, 0.5, t))   # wind-up: full at t=0.3, released by 0.5
	var k := 0.0                                                           # strike: peaks at t~0.52, over at 0.75
	if t > 0.3: k = sin(clampf((t - 0.3) / 0.45, 0.0, 1.0) * PI)
	_root_target.z = 0.2 * reach * coil - reach * k
	_root_target.y = 0.15 * reach * k
	if _legless:
		_squash(1.0 - 0.3 * coil + 0.35 * k)
		_root_target.z = 0.2 * reach * coil - 1.4 * reach * k
		return
	_add("body", Vector3(0.28 * coil - 0.3 * k, 0.0, 0.0))
	_add("head", Vector3(0.35 * coil - 0.55 * k, sin(t * 38.0) * 0.15 * k, 0.0))     # nose up, then down with a bite shake
	if _quad:
		_add("leg_l", Vector3(0.7 * coil - 0.9 * k, 0.0, 0.0))                          # forepaws rear up, then rake down
		_add("leg_r", Vector3(0.45 * coil - 0.6 * k, 0.0, 0.0))
		_add("leg_bl", Vector3(-0.12 * coil + 0.12 * k, 0.0, 0.0))
		_add("leg_br", Vector3(-0.12 * coil + 0.12 * k, 0.0, 0.0))
	else:
		_add("leg_l", Vector3(0.12 * k, 0.0, 0.0))
		_add("leg_r", Vector3(0.12 * k, 0.0, 0.0))
	_add("tail", Vector3(-0.3 * coil + 0.15 * k, sin(t * TAU) * 0.5 * k, 0.0))
	if _winged:
		_wing_pose(0.8 * coil - 0.35 * k, 0.3 * k)                                      # wings flare, then slam

## Flinch: rear back, snap the head round, clamp the tail, get shoved backwards.
func _pose_creature_hurt() -> void:
	var t := clampf(_state_time / float(ONE_SHOT_TIME["hurt"]), 0.0, 1.0)
	var k := sin(t * PI)
	_root_target.z = 0.4 * reach * k
	if _legless:
		_squash(1.0 - 0.28 * k)
		return
	_add("body", Vector3(0.3 * k, 0.0, 0.14 * k))
	_add("head", Vector3(0.38 * k, 0.2 * k, 0.0))
	_add("leg_l", Vector3(0.16 * k, 0.0, 0.0))
	_add("leg_r", Vector3(-0.1 * k, 0.0, 0.0))
	_add("leg_bl", Vector3(0.1 * k, 0.0, 0.0))
	_add("leg_br", Vector3(-0.1 * k, 0.0, 0.0))
	_add("tail", Vector3(0.6 * k, 0.0, 0.0))
	if _winged: _wing_pose(0.55 * k)

## Topple onto one side with a few last twitches; wings droop; a slime melts. Stays down (the view hides it later).
func _pose_creature_death() -> void:
	var t := clampf(_state_time / DEATH_TIME, 0.0, 1.0)
	var eased := 1.0 - pow(1.0 - t, 3.0)
	if _legless:
		_squash(1.0 - 0.75 * eased)
		_add("head", Vector3(0.3 * eased, 0.0, 0.0))
		return
	_add("root", Vector3(0.0, 0.0, _death_side * PI * 0.5 * eased))
	var twitch := sin(t * 34.0) * 0.14 * (1.0 - t)
	_add("leg_l", Vector3(0.55 * eased + twitch, 0.0, 0.0))
	_add("leg_r", Vector3(0.3 * eased - twitch, 0.0, 0.0))
	_add("leg_bl", Vector3(-0.35 * eased + twitch, 0.0, 0.0))
	_add("leg_br", Vector3(-0.2 * eased - twitch, 0.0, 0.0))
	_add("head", Vector3(0.45 * eased, _death_side * 0.3 * eased, 0.0))
	_add("tail", Vector3(0.5 * eased, 0.0, 0.0))
	if _winged: _wing_pose(-0.9 * eased, 0.2 * eased)

## Creature poses request body offsets (lunge, knock-back, hop) through _root_target; imported rigs animate themselves.
func _apply_creature_root() -> void:
	if _humanoid: return
	var root_part := parts.get("root") as Node3D
	if root_part == null or root_part.has_meta("anim_player"): return
	root_part.position = _rest_root_pos + _root_target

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

signal state_changed(previous: String, current: String)
signal action_phase(action: String, phase: String, progress: float)
signal action_finished(action: String)
signal footstep(side: String, intensity: float)

const ONE_SHOT_TIME := {
	"attack": 0.52,
	"gather": 0.42,
	"mine": 0.48,
	"chop": 0.50,
	"hurt": 0.32,
	"wave": 1.25,
	"cast": 0.70,
	"jump": 0.66, "dodge": 0.42, "roll": 0.72, "parry": 0.48,
	"bow_draw": 0.56, "eat": 0.92, "drink": 0.82, "fish": 0.78,
	"cheer": 1.15, "climb": 0.64, "land": 0.38, "dismount": 0.62,
	"interact": 0.42, "craft": 1.05, "pet": 0.68, "salute": 0.86,
	"stagger": 0.36, "throw": 0.58, "mount": 0.72, "sit": 0.48,
	"push": 0.72, "pull": 0.72, "dig": 0.58, "clap": 0.9, "point": 0.68,
	"laugh": 1.15, "cry": 1.1, "kneel": 0.72, "pray": 1.0, "carry": 0.62,
}
const DEATH_TIME := 0.75
const BLEND_TIME := 0.14          # cross-fade between states, seconds
const LEG_LENGTH := 0.9           # used to derive swing amplitude from stride length

var parts: Dictionary = {}
var state: String = "idle"
var speed: float = 0.0

var _rest: Dictionary = {}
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
var _blend := 1.0
var _aim_yaw := 0.0
var _aim_pitch := 0.0
var _swim_depth := 0.0
var _secondary_strength := 1.0
var _locomotion_mode := "ground"
var _combat_style := "melee"
var _phase_name := ""
var _last_phase_index := -1
var _last_footstep_index := -1
var _queued_state := ""
var _queued_speed := 0.0
var _action_seed := 0.0
var _creature_profile := "humanoid"
var _gait_style := "auto"
var _gait_multiplier := 1.0
var _profile_stride_scale := 1.0
var _profile_bounce := 1.0
var _profile_head_bob := 1.0
var _profile_tail_sway := 1.0
var _profile_wing_rate := 1.0

func bind(p_parts: Dictionary) -> void:
	parts = p_parts
	_rest.clear()
	for k in parts:
		var n := parts[k] as Node3D
		if n != null:
			_rest[k] = n.rotation

func set_state(p_state: String, p_speed: float) -> void:
	speed = p_speed
	if p_state == state:
		return
	if is_busy() and p_state in ["idle", "walk", "run"]:
		return
	_begin_blend()
	var previous := state
	state = p_state
	_state_time = 0.0
	_last_phase_index = -1
	_phase_name = ""
	_action_seed = _clock + float(p_state.hash() % 97) * 0.013
	state_changed.emit(previous, state)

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
	_blend = 0.0

func is_busy() -> bool:
	return state in ONE_SHOT_TIME and _state_time < AnimationActionProfiles.duration(state, float(ONE_SHOT_TIME[state]))

## Queue a one-shot after the current action without interrupting its strike/recovery.
func queue_state(next_state: String, next_speed: float = 1.0) -> void:
	if next_state.is_empty() or next_state == state:
		return
	_queued_state = next_state
	_queued_speed = next_speed

## Cosmetic aim pose; does not change combat hit direction or authority.
func set_aim(yaw_radians: float, pitch_radians: float) -> void:
	_aim_yaw = clampf(yaw_radians, -PI * 0.48, PI * 0.48)
	_aim_pitch = clampf(pitch_radians, -PI * 0.42, PI * 0.42)

func set_locomotion_mode(mode: String) -> void:
	_locomotion_mode = mode if mode in ["ground", "swim", "glide", "climb", "ride", "sneak", "crawl", "hover"] else "ground"

func set_swim_depth(value: float) -> void:
	_swim_depth = clampf(value, 0.0, 1.0)

func set_secondary_strength(value: float) -> void:
	_secondary_strength = clampf(value, 0.0, 2.0)

## Rig archetype selects secondary gait accents; it never changes creature stats or AI.
func set_gait_style(value: String, multiplier: float = 1.0) -> void:
	_gait_style = value if value in ["auto", "walk", "trot", "run", "sprint", "gallop"] else "auto"
	_gait_multiplier = clampf(multiplier, 0.5, 1.8)

func set_creature_profile(value: String) -> void:
	_creature_profile = value if value in ["humanoid", "quadruped", "avian", "dragon", "aquatic", "biped", "slime", "golem"] else "humanoid"

func creature_profile() -> String:
	return _creature_profile

func combat_style() -> String:
	return _combat_style

## Apply validated species-specific animation tuning from CreatureMotionProfiles.
func set_creature_tuning(profile: Dictionary) -> void:
	_profile_stride_scale = clampf(float(profile.get("stride_scale", 1.0)), 0.5, 1.6)
	_profile_bounce = clampf(float(profile.get("body_bob", 1.0)), 0.0, 2.0)
	_profile_head_bob = clampf(float(profile.get("head_bob", 1.0)), 0.0, 2.0)
	_profile_tail_sway = clampf(float(profile.get("tail_sway", 1.0)), 0.0, 2.0)
	_profile_wing_rate = clampf(float(profile.get("wing_rate", 1.0)), 0.4, 2.5)
	set_gait_style(str(profile.get("gait", "auto")), float(profile.get("gait_multiplier", 1.0)))

func creature_tuning_snapshot() -> Dictionary:
	return {
		"archetype": _creature_profile,
		"gait": _gait_style,
		"stride_scale": _profile_stride_scale,
		"body_bob": _profile_bounce,
		"head_bob": _profile_head_bob,
		"tail_sway": _profile_tail_sway,
		"wing_rate": _profile_wing_rate,
	}

func set_combat_style(value: String) -> void:
	_combat_style = value if value in ["melee", "heavy", "dual", "spear", "bow", "magic", "unarmed"] else "melee"

func action_progress() -> float:
	if not ONE_SHOT_TIME.has(state): return 0.0
	return clampf(_state_time / AnimationActionProfiles.duration(state, float(ONE_SHOT_TIME[state])), 0.0, 1.0)

func current_phase() -> String:
	return _phase_name

func reset_pose() -> void:
	_queued_state = ""
	_travel_active = false
	_state_time = 0.0
	_phase = 0.0
	_begin_blend()
	state = "idle"
	_phase_name = ""
	_last_phase_index = -1
	_reset_pose()

func update(dt: float) -> void:
	_clock += dt
	_state_time += dt
	if state in ONE_SHOT_TIME and _state_time >= AnimationActionProfiles.duration(state, float(ONE_SHOT_TIME[state])):
		var finished := state
		var previous := state
		state = "idle"
		_state_time = 0.0
		_phase_name = "complete"
		action_finished.emit(finished)
		state_changed.emit(previous, state)
		if not _queued_state.is_empty():
			var queued := _queued_state
			var queued_speed := _queued_speed
			_queued_state = ""
			set_state(queued, queued_speed)
	var root_part := parts.get("root") as Node3D
	if root_part != null and root_part.has_meta("anim_player"):
		ModelOverride.play_for_state(root_part, state)   # imported model with its own clips
	_reset_pose()
	match state:
		"walk":
			_pose_locomotion(dt, 0.58, 7.2 * _gait_multiplier)
		"trot":
			_pose_locomotion(dt, 0.78, 9.2 * _gait_multiplier)
		"run", "sprint":
			_pose_locomotion(dt, 1.05, 12.0 * _gait_multiplier)
		"gallop":
			_pose_locomotion(dt, 1.22, 14.0 * _gait_multiplier)
		"crawl":
			_pose_crawl(dt)
		"hover":
			_pose_hover(dt)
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
		"jump": _pose_jump()
		"dodge": _pose_dodge()
		"roll": _pose_roll()
		"block", "guard": _pose_guard()
		"parry": _pose_parry()
		"bow_draw", "aim": _pose_bow_draw()
		"eat": _pose_eat()
		"drink": _pose_drink()
		"fish": _pose_fish()
		"sit", "sit_idle": _pose_sit()
		"sleep", "sleep_idle": _pose_sleep()
		"cheer": _pose_cheer()
		"dance", "dance_idle": _pose_dance()
		"climb": _pose_climb()
		"swim": _pose_swim(dt)
		"glide", "fly": _pose_glide()
		"ride", "mounted": _pose_ride()
		"land": _pose_land()
		"interact": _pose_interact()
		"craft": _pose_craft()
		"pet": _pose_pet()
		"salute": _pose_salute()
		"sneak": _pose_sneak(dt)
		"stagger": _pose_stagger()
		"throw": _pose_throw()
		"mount": _pose_mount()
		"dismount": _pose_dismount()
		"push": _pose_push()
		"pull": _pose_pull()
		"dig": _pose_dig()
		"clap": _pose_clap()
		"point": _pose_point()
		"laugh": _pose_laugh()
		"cry": _pose_cry()
		"kneel": _pose_kneel()
		"pray": _pose_pray()
		"carry": _pose_carry()
		_:
			_pose_idle()
	_apply_aim()
	_apply_blend(dt)
	_update_action_phase()
	_travel_active = false

func _pose_push() -> void:
	var t := clampf(_state_time / float(ONE_SHOT_TIME["push"]), 0.0, 1.0)
	var effort := sin(t * PI)
	_add("body", Vector3(-0.42 * effort, 0, 0))
	_add("arm_l", Vector3(-1.45 * effort, 0, 0.28 * effort))
	_add("arm_r", Vector3(-1.45 * effort, 0, -0.28 * effort))
	_add("head", Vector3(0.16 * effort, 0, 0))
	_add("leg_l", Vector3(0.3 * effort, 0, 0.08))
	_add("leg_r", Vector3(0.3 * effort, 0, -0.08))

func _pose_pull() -> void:
	var t := clampf(_state_time / float(ONE_SHOT_TIME["pull"]), 0.0, 1.0)
	var effort := sin(t * PI)
	_add("body", Vector3(0.35 * effort, 0, 0))
	_add("arm_l", Vector3(-0.35 * effort, 0, 0.48 * effort))
	_add("arm_r", Vector3(-0.35 * effort, 0, -0.48 * effort))
	_add("head", Vector3(-0.12 * effort, 0, 0))
	_add("hips", Vector3(-0.16 * effort, 0, 0))

func _pose_dig() -> void:
	var t := clampf(_state_time / float(ONE_SHOT_TIME["dig"]), 0.0, 1.0)
	var lift := _phase(t, 0.0, 0.4)
	var hit := sin(_phase(t, 0.4, 0.9) * PI)
	_add("arm_r", Vector3(-1.1 * lift + 1.3 * hit, 0, -0.25))
	_add("arm_l", Vector3(-0.8 * lift + 0.9 * hit, 0, 0.25))
	_add("body", Vector3(0.3 * lift - 0.22 * hit, 0, 0))
	_add("head", Vector3(0.22 * hit, 0, 0))

func _pose_clap() -> void:
	var t := clampf(_state_time / float(ONE_SHOT_TIME["clap"]), 0.0, 1.0)
	var beat := absf(sin(t * TAU * 2.0))
	_add("arm_l", Vector3(-1.05, 0, 0.52 - beat * 0.3))
	_add("arm_r", Vector3(-1.05, 0, -0.52 + beat * 0.3))
	_add("body", Vector3(-0.05 + beat * 0.04, 0, 0))
	_add("head", Vector3(-0.08, 0, 0))

func _pose_point() -> void:
	var t := clampf(_state_time / float(ONE_SHOT_TIME["point"]), 0.0, 1.0)
	var reach := sin(t * PI)
	_add("arm_r", Vector3(-1.45 * reach, -0.15, -0.1))
	_add("hand_r", Vector3(0, 0, -0.35 * reach))
	_add("head", Vector3(0.0, -0.18 * reach, 0))
	_add("body", Vector3(-0.08 * reach, 0, 0))

func _pose_laugh() -> void:
	var t := clampf(_state_time / float(ONE_SHOT_TIME["laugh"]), 0.0, 1.0)
	var laugh := sin(t * TAU * 2.5) * (1.0 - t * 0.35)
	_add("body", Vector3(-0.18 + laugh * 0.12, 0, 0))
	_add("head", Vector3(-0.25 + laugh * 0.18, 0, 0))
	_add("arm_l", Vector3(-0.3, 0, 0.5))
	_add("arm_r", Vector3(-0.3, 0, -0.5))
	_add("shoulder_l", Vector3(laugh * 0.08, 0, 0))
	_add("shoulder_r", Vector3(-laugh * 0.08, 0, 0))

func _pose_cry() -> void:
	var t := clampf(_state_time / float(ONE_SHOT_TIME["cry"]), 0.0, 1.0)
	var tremble := sin(_clock * 15.0) * 0.025
	_add("body", Vector3(0.24, 0, tremble))
	_add("head", Vector3(0.42 + tremble, 0, 0))
	_add("arm_l", Vector3(-1.4, 0, 0.4))
	_add("arm_r", Vector3(-1.4, 0, -0.4))
	_add("jaw", Vector3(0.04 * sin(t * TAU), 0, 0))

func _pose_kneel() -> void:
	var t := clampf(_state_time / float(ONE_SHOT_TIME["kneel"]), 0.0, 1.0)
	var lower := sin(t * PI)
	_add("body", Vector3(0.12 * lower, 0, 0))
	_add("hips", Vector3(0.3 * lower, 0, 0))
	_add("leg_l", Vector3(1.15 * lower, 0, 0.1))
	_add("leg_r", Vector3(1.15 * lower, 0, -0.1))
	_add("head", Vector3(0.22 * lower, 0, 0))
	_add("arm_l", Vector3(-0.2 * lower, 0, 0.2))
	_add("arm_r", Vector3(-0.2 * lower, 0, -0.2))

func _pose_pray() -> void:
	var t := clampf(_state_time / float(ONE_SHOT_TIME["pray"]), 0.0, 1.0)
	var hold := sin(t * PI)
	_add("arm_l", Vector3(-1.65 * hold, 0, 0.12))
	_add("arm_r", Vector3(-1.65 * hold, 0, -0.12))
	_add("head", Vector3(0.28 * hold, 0, 0))
	_add("body", Vector3(0.08 * hold, 0, 0))

func _pose_carry() -> void:
	var t := clampf(_state_time / float(ONE_SHOT_TIME["carry"]), 0.0, 1.0)
	var lift := sin(t * PI)
	_add("arm_l", Vector3(-0.95 * lift, 0, 0.45))
	_add("arm_r", Vector3(-0.95 * lift, 0, -0.45))
	_add("body", Vector3(-0.12 * lift, 0, 0))
	_add("head", Vector3(-0.08 * lift, 0, 0))
	_add("hips", Vector3(0.04 * lift, 0, 0))

func _pose_crawl(dt: float) -> void:
	_phase += dt * (5.0 + speed * 0.4)
	var s := sin(_phase)
	_add("body", Vector3(0.62, 0, 0))
	_add("head", Vector3(-0.24, 0, 0))
	_add("arm_l", Vector3(0.75 + s * 0.38, 0, 0.32))
	_add("arm_r", Vector3(0.75 - s * 0.38, 0, -0.32))
	_add("leg_l", Vector3(-s * 0.42, 0, 0))
	_add("leg_r", Vector3(s * 0.42, 0, 0))

func _pose_hover(_dt: float) -> void:
	var bob := sin(_clock * 2.8) * 0.045
	_add("body", Vector3(0.08 + bob, 0, 0))
	_add("head", Vector3(-0.05, 0, 0))
	_add("arm_l", Vector3(-0.2, 0, 0.72))
	_add("arm_r", Vector3(-0.2, 0, -0.72))
	_add("wing_l", Vector3(sin(_clock * 7.0) * 0.38, 0, 0.1))
	_add("wing_r", Vector3(sin(_clock * 7.0) * 0.38, 0, -0.1))
	_add("tail", Vector3(0, sin(_clock * 2.0) * 0.12, 0))

## Emit semantic action phases for optional audio, VFX and UI consumers.
func _update_action_phase() -> void:
	if not ONE_SHOT_TIME.has(state):
		_phase_name = ""
		return
	var p := action_progress()
	var phase := AnimationActionProfiles.phase_for(state, p)
	var phase_index := ["start", "action", "impact", "finish", "recover"].find(phase)
	if phase_index != _last_phase_index:
		_last_phase_index = phase_index
		_phase_name = phase
		action_phase.emit(state, phase, p)

func _apply_aim() -> void:
	if absf(_aim_yaw) < 0.001 and absf(_aim_pitch) < 0.001: return
	_add("head", Vector3(_aim_pitch * 0.75, _aim_yaw * 0.75, 0))
	_add("neck", Vector3(_aim_pitch * 0.35, _aim_yaw * 0.25, 0))
	_add("body", Vector3(_aim_pitch * 0.18, _aim_yaw * 0.2, 0))
	_add("arm_r", Vector3(-_aim_pitch * 0.28, _aim_yaw * 0.35, 0))
	_add("arm_l", Vector3(-_aim_pitch * 0.18, _aim_yaw * 0.18, 0))

func _phase(t: float, a: float, b: float) -> float:
	return smoothstep(a, b, clampf(t, a, b))

func _pose_jump() -> void:
	var t := clampf(_state_time / float(ONE_SHOT_TIME["jump"]), 0.0, 1.0)
	var launch := _phase(t, 0.0, 0.28)
	var apex := 1.0 - absf(t - 0.48) / 0.48
	var land := _phase(t, 0.62, 1.0)
	_add("body", Vector3(-0.24 * launch + 0.18 * land, 0, 0))
	_add("arm_l", Vector3(-1.15 * launch + 0.28 * land, 0, 0.35))
	_add("arm_r", Vector3(-1.15 * launch + 0.28 * land, 0, -0.35))
	_add("leg_l", Vector3(0.85 * launch - 0.35 * land + 0.12 * apex, 0, 0))
	_add("leg_r", Vector3(0.65 * launch - 0.35 * land - 0.12 * apex, 0, 0))
	_add("head", Vector3(-0.12 * launch + 0.18 * land, 0, 0))

func _pose_dodge() -> void:
	var t := clampf(_state_time / float(ONE_SHOT_TIME["dodge"]), 0.0, 1.0)
	var tuck := sin(t * PI)
	_add("root", Vector3(0, 0, 0.22 * sin(t * TAU)))
	_add("body", Vector3(0.38 * tuck, 0, 0.42 * sin(t * PI)))
	_add("head", Vector3(-0.22 * tuck, 0, 0))
	_add("arm_l", Vector3(-0.45 * tuck, 0, 0.75 * tuck))
	_add("arm_r", Vector3(-0.45 * tuck, 0, -0.75 * tuck))
	_add("leg_l", Vector3(0.72 * tuck, 0, 0.22 * tuck))
	_add("leg_r", Vector3(0.52 * tuck, 0, -0.22 * tuck))

func _pose_roll() -> void:
	var t := clampf(_state_time / float(ONE_SHOT_TIME["roll"]), 0.0, 1.0)
	var turn := sin(t * PI)
	_add("root", Vector3(0, 0, TAU * t))
	_add("body", Vector3(0.72 * turn, 0, 0))
	_add("head", Vector3(-0.4 * turn, 0, 0))
	_add("arm_l", Vector3(-0.7 * turn, 0, 0.55 * turn))
	_add("arm_r", Vector3(-0.7 * turn, 0, -0.55 * turn))
	_add("leg_l", Vector3(0.9 * turn, 0, 0.25))
	_add("leg_r", Vector3(0.9 * turn, 0, -0.25))

func _pose_guard() -> void:
	var pulse := sin(_clock * 2.4) * 0.035
	_add("body", Vector3(0.12 + pulse, 0, 0))
	_add("arm_l", Vector3(-0.82, 0, 0.58))
	_add("arm_r", Vector3(-0.92, 0, -0.5))
	_add("head", Vector3(-0.12, 0, 0))
	_add("leg_l", Vector3(0.08, 0, 0.08))
	_add("leg_r", Vector3(-0.08, 0, -0.08))
	_add("shoulder_l", Vector3(-0.18, 0, 0.1))
	_add("shoulder_r", Vector3(-0.18, 0, -0.1))

func _pose_parry() -> void:
	var t := clampf(_state_time / float(ONE_SHOT_TIME["parry"]), 0.0, 1.0)
	var snap := sin(t * PI)
	_add("arm_l", Vector3(-1.15 * snap, 0.35 * snap, 0.75 * snap))
	_add("arm_r", Vector3(-0.65 * snap, -0.25 * snap, -0.45 * snap))
	_add("body", Vector3(-0.18 * snap, -0.28 * snap, 0.08 * snap))
	_add("head", Vector3(0.12 * snap, 0, 0))
	_add("leg_l", Vector3(0.2 * snap, 0, 0))
	_add("leg_r", Vector3(-0.18 * snap, 0, 0))

func _pose_bow_draw() -> void:
	var draw := 0.65 + sin(_clock * 1.2) * 0.025
	_add("arm_l", Vector3(-0.22, 0.0, 0.92))
	_add("arm_r", Vector3(-1.15 * draw, -0.15, -0.82))
	_add("body", Vector3(0.04, -0.2, 0.0))
	_add("head", Vector3(-0.06, -0.12, 0.0))
	_add("hips", Vector3(0, -0.08, 0))

func _pose_eat() -> void:
	var t := clampf(_state_time / float(ONE_SHOT_TIME["eat"]), 0.0, 1.0)
	var lift := sin(clampf(t / 0.62, 0.0, 1.0) * PI * 0.5)
	var chew := sin(_clock * 16.0) * 0.045 * _phase(t, 0.38, 0.82)
	_add("arm_r", Vector3(-1.15 * lift, 0, -0.18 * lift))
	_add("head", Vector3(0.28 * lift + chew, 0, 0))
	_add("jaw", Vector3(chew * 2.0, 0, 0))
	_add("body", Vector3(-0.08 * lift, 0, 0))

func _pose_drink() -> void:
	var t := clampf(_state_time / float(ONE_SHOT_TIME["drink"]), 0.0, 1.0)
	var lift := _phase(t, 0.08, 0.42) * (1.0 - _phase(t, 0.78, 1.0))
	_add("arm_r", Vector3(-1.45 * lift, 0.08, -0.2 * lift))
	_add("head", Vector3(-0.32 * lift, 0, 0))
	_add("body", Vector3(-0.06 * lift, 0, 0))
	_add("jaw", Vector3(sin(_clock * 5.0) * 0.02 * lift, 0, 0))

func _pose_fish() -> void:
	var t := clampf(_state_time / float(ONE_SHOT_TIME["fish"]), 0.0, 1.0)
	var cast := sin(t * PI)
	_add("arm_r", Vector3(-0.8 * cast, 0.15 * cast, -0.65 * cast))
	_add("arm_l", Vector3(-0.35 * cast, 0, 0.3 * cast))
	_add("body", Vector3(0.08 * cast, 0, -0.12 * cast))
	_add("head", Vector3(0.12 * cast, 0, 0))

func _pose_sit() -> void:
	var pulse := sin(_clock * 1.8) * 0.018
	_add("body", Vector3(-0.28 + pulse, 0, 0))
	_add("hips", Vector3(0.18, 0, 0))
	_add("leg_l", Vector3(1.05, 0, 0.08))
	_add("leg_r", Vector3(1.05, 0, -0.08))
	_add("arm_l", Vector3(-0.18, 0, 0.22))
	_add("arm_r", Vector3(-0.18, 0, -0.22))
	_add("head", Vector3(-0.02 + pulse, 0, 0))

func _pose_sleep() -> void:
	var breath := sin(_clock * 1.25) * 0.035
	_add("root", Vector3(-PI * 0.5, 0, 0))
	_add("body", Vector3(breath, 0, 0))
	_add("head", Vector3(0.08 + breath * 0.4, 0, 0.08))
	_add("arm_l", Vector3(0.25, 0, 0.38))
	_add("arm_r", Vector3(0.25, 0, -0.38))
	_add("leg_l", Vector3(0.12, 0, 0.1))
	_add("leg_r", Vector3(0.12, 0, -0.1))

func _pose_cheer() -> void:
	var t := clampf(_state_time / float(ONE_SHOT_TIME["cheer"]), 0.0, 1.0)
	var lift := sin(t * PI)
	var bounce := absf(sin(t * TAU * 1.5))
	_add("arm_l", Vector3(-2.25 * lift, 0, 0.55 * lift))
	_add("arm_r", Vector3(-2.25 * lift, 0, -0.55 * lift))
	_add("body", Vector3(-0.12 * lift - 0.08 * bounce, 0, 0))
	_add("head", Vector3(-0.18 * lift, 0, 0))
	_add("leg_l", Vector3(-0.18 * bounce, 0, 0.08))
	_add("leg_r", Vector3(0.18 * bounce, 0, -0.08))

func _pose_dance() -> void:
	var beat := sin(_clock * 7.2)
	var sway := sin(_clock * 3.6)
	_add("body", Vector3(0.04 + absf(beat) * 0.07, sway * 0.18, beat * 0.12))
	_add("head", Vector3(-0.04 + sin(_clock * 5.4) * 0.08, -sway * 0.12, 0))
	_add("arm_l", Vector3(-0.85 + beat * 0.5, 0, 0.55 + sway * 0.35))
	_add("arm_r", Vector3(-0.85 - beat * 0.5, 0, -0.55 - sway * 0.35))
	_add("leg_l", Vector3(beat * 0.32, 0, sway * 0.15))
	_add("leg_r", Vector3(-beat * 0.32, 0, -sway * 0.15))
	_add("hips", Vector3(0, sway * 0.16, beat * 0.08))

func _pose_climb() -> void:
	var s := sin(_clock * 5.4)
	var c := cos(_clock * 5.4)
	_add("arm_l", Vector3(-1.2 - s * 0.45, 0, 0.22))
	_add("arm_r", Vector3(-1.2 + s * 0.45, 0, -0.22))
	_add("leg_l", Vector3(s * 0.55, 0, 0))
	_add("leg_r", Vector3(-s * 0.55, 0, 0))
	_add("body", Vector3(0.18 + absf(c) * 0.05, 0, 0))
	_add("head", Vector3(-0.1, 0, 0))

func _pose_swim(_dt: float) -> void:
	var s := sin(_clock * 4.2)
	var c := cos(_clock * 4.2)
	var depth := 0.65 + _swim_depth * 0.35
	_add("body", Vector3(0.95 * depth, 0, s * 0.05))
	_add("head", Vector3(-0.55 * depth, 0, -s * 0.04))
	_add("arm_l", Vector3(-0.95 + s * 0.72, 0, 0.55))
	_add("arm_r", Vector3(-0.95 - s * 0.72, 0, -0.55))
	_add("leg_l", Vector3(s * 0.48, 0, 0.12))
	_add("leg_r", Vector3(-s * 0.48, 0, -0.12))
	_add("foot_l", Vector3(c * 0.35, 0, 0))
	_add("foot_r", Vector3(-c * 0.35, 0, 0))
	_add("tail", Vector3(0, s * 0.25, c * 0.08))
	_add("tail_1", Vector3(0, s * 0.16, 0))
	_add("tail_2", Vector3(0, -s * 0.18, 0))
	_add("tail_tip", Vector3(0, s * 0.24, 0))
	_add("fin_l", Vector3(0, 0, s * 0.32))
	_add("fin_r", Vector3(0, 0, -s * 0.32))

func _pose_glide() -> void:
	var ripple := sin(_clock * 2.4) * 0.035
	_add("body", Vector3(0.2 + ripple, 0, 0))
	_add("arm_l", Vector3(-0.28, 0, 1.1))
	_add("arm_r", Vector3(-0.28, 0, -1.1))
	_add("wing_l", Vector3(0.02, 0, 0.12 + ripple * _profile_wing_rate))
	_add("wing_r", Vector3(0.02, 0, -0.12 - ripple * _profile_wing_rate))
	_add("leg_l", Vector3(0.32, 0, 0.08))
	_add("leg_r", Vector3(0.32, 0, -0.08))
	_add("tail", Vector3(0.12, 0, 0))
	_add("wing_l", Vector3(sin(_clock * 2.0) * 0.08, 0, 0.16))
	_add("wing_r", Vector3(sin(_clock * 2.0) * 0.08, 0, -0.16))

func _pose_ride() -> void:
	var bounce := sin(_clock * 8.0) * 0.035
	_add("body", Vector3(-0.18 + bounce, 0, 0))
	_add("hips", Vector3(0.2, 0, 0))
	_add("leg_l", Vector3(0.9, 0, 0.12))
	_add("leg_r", Vector3(0.9, 0, -0.12))
	_add("arm_l", Vector3(-0.5, 0, 0.2))
	_add("arm_r", Vector3(-0.5, 0, -0.2))
	_add("head", Vector3(-0.05 + bounce, 0, 0))

func _pose_land() -> void:
	var t := clampf(_state_time / float(ONE_SHOT_TIME["land"]), 0.0, 1.0)
	var impact := sin(t * PI)
	_add("body", Vector3(0.45 * impact, 0, 0))
	_add("head", Vector3(-0.2 * impact, 0, 0))
	_add("arm_l", Vector3(-0.55 * impact, 0, 0.4 * impact))
	_add("arm_r", Vector3(-0.55 * impact, 0, -0.4 * impact))
	_add("leg_l", Vector3(0.55 * impact, 0, 0.12))
	_add("leg_r", Vector3(0.55 * impact, 0, -0.12))

func _pose_interact() -> void:
	var t := clampf(_state_time / float(ONE_SHOT_TIME["interact"]), 0.0, 1.0)
	var reach := sin(t * PI)
	_add("arm_r", Vector3(-0.75 * reach, 0, -0.25 * reach))
	_add("body", Vector3(-0.12 * reach, 0, 0))
	_add("head", Vector3(0.18 * reach, 0, 0))

func _pose_craft() -> void:
	var t := clampf(_state_time / float(ONE_SHOT_TIME["craft"]), 0.0, 1.0)
	var work := sin(_clock * 12.0) * _phase(t, 0.1, 0.9)
	_add("arm_l", Vector3(-0.82 + work * 0.15, 0, 0.45))
	_add("arm_r", Vector3(-0.9 - work * 0.15, 0, -0.45))
	_add("body", Vector3(0.12, 0, 0))
	_add("head", Vector3(0.25, 0, 0))

func _pose_pet() -> void:
	var t := clampf(_state_time / float(ONE_SHOT_TIME["pet"]), 0.0, 1.0)
	var reach := sin(t * PI)
	_add("arm_r", Vector3(-1.35 * reach, 0, -0.35 * reach))
	_add("body", Vector3(-0.25 * reach, 0, 0.04 * reach))
	_add("head", Vector3(0.22 * reach, 0, 0.08 * reach))

func _pose_salute() -> void:
	var t := clampf(_state_time / float(ONE_SHOT_TIME["salute"]), 0.0, 1.0)
	var up := _phase(t, 0.0, 0.24) * (1.0 - _phase(t, 0.78, 1.0))
	_add("arm_r", Vector3(-2.1 * up, 0, -0.7 * up))
	_add("head", Vector3(0.08 * up, 0, 0.06 * up))
	_add("body", Vector3(0, 0, -0.04 * up))

func _pose_sneak(dt: float) -> void:
	_phase += dt * (3.6 + speed * 0.2)
	var s := sin(_phase)
	_add("body", Vector3(0.32, 0, 0))
	_add("head", Vector3(-0.18, 0, 0))
	_add("leg_l", Vector3(s * 0.34, 0, 0))
	_add("leg_r", Vector3(-s * 0.34, 0, 0))
	_add("arm_l", Vector3(0.45 - s * 0.18, 0, 0.32))
	_add("arm_r", Vector3(0.45 + s * 0.18, 0, -0.32))

func _pose_stagger() -> void:
	var t := clampf(_state_time / float(ONE_SHOT_TIME["stagger"]), 0.0, 1.0)
	var sway := sin(t * PI * 2.0) * (1.0 - t)
	_add("body", Vector3(0.18, 0, sway * 0.5))
	_add("head", Vector3(-0.22, 0, -sway * 0.7))
	_add("arm_l", Vector3(0.25, 0, 0.65))
	_add("arm_r", Vector3(0.25, 0, -0.65))
	_add("leg_l", Vector3(-0.18, 0, 0))
	_add("leg_r", Vector3(0.18, 0, 0))

func _pose_throw() -> void:
	var t := clampf(_state_time / float(ONE_SHOT_TIME["throw"]), 0.0, 1.0)
	var wind := _phase(t, 0.0, 0.35)
	var release := sin(_phase(t, 0.35, 0.8) * PI)
	_add("arm_r", Vector3(-1.3 * wind + 1.8 * release, 0.2 * release, -0.6 * wind))
	_add("arm_l", Vector3(-0.3 * release, 0, 0.2 * release))
	_add("body", Vector3(-0.12 * wind + 0.18 * release, -0.3 * release, 0))
	_add("head", Vector3(0.12 * release, 0, 0))

func _pose_mount() -> void:
	var t := clampf(_state_time / float(ONE_SHOT_TIME["mount"]), 0.0, 1.0)
	var lift := sin(t * PI)
	_add("body", Vector3(-0.35 * lift, 0, 0.18 * lift))
	_add("arm_l", Vector3(-0.8 * lift, 0, 0.45 * lift))
	_add("arm_r", Vector3(-0.8 * lift, 0, -0.45 * lift))
	_add("leg_l", Vector3(0.8 * lift, 0, 0.1))
	_add("leg_r", Vector3(0.8 * lift, 0, -0.1))

func _pose_dismount() -> void:
	var t := clampf(_state_time / float(ONE_SHOT_TIME["dismount"]), 0.0, 1.0)
	var drop := sin(t * PI)
	_add("body", Vector3(0.32 * drop, 0, 0.12 * drop))
	_add("arm_l", Vector3(-0.6 * drop, 0, 0.35 * drop))
	_add("arm_r", Vector3(-0.6 * drop, 0, -0.35 * drop))
	_add("leg_l", Vector3(0.55 * drop, 0, 0))
	_add("leg_r", Vector3(0.35 * drop, 0, 0))

## Cross-fade from the previous pose and remember this frame's pose for the next transition.
func _apply_blend(dt: float) -> void:
	if _blend < 1.0:
		_blend = minf(_blend + dt / BLEND_TIME, 1.0)
		var w := _blend * _blend * (3.0 - 2.0 * _blend)
		for k in _rest:
			var n := parts[k] as Node3D
			if n == null or not _from_pose.has(k): continue
			n.rotation = (_from_pose[k] as Vector3).lerp(n.rotation, w)
	for k in _rest:
		var n2 := parts[k] as Node3D
		if n2 != null: _last_pose[k] = n2.rotation

func _reset_pose() -> void:
	for k in _rest:
		var n := parts[k] as Node3D
		if n != null:
			n.rotation = _rest[k]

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
	_add("neck", Vector3(sin(_clock * 1.1) * 0.025, 0, 0))
	_add("jaw", Vector3(sin(_clock * 1.6) * 0.012, 0, 0))
	_add("ear_l", Vector3(0, 0, sin(_clock * 2.1) * 0.04))
	_add("ear_r", Vector3(0, 0, -sin(_clock * 2.1 + 0.5) * 0.04))
	_add("tail_1", Vector3(0, sin(_clock * 1.8) * 0.12, 0))
	_add("tail_2", Vector3(0, sin(_clock * 2.2 + 0.4) * 0.16, 0))
	_add("tail_tip", Vector3(0, sin(_clock * 2.8 + 0.8) * 0.2, 0))
	_add("fin_l", Vector3(0, 0, sin(_clock * 2.0) * 0.05))
	_add("fin_r", Vector3(0, 0, -sin(_clock * 2.0) * 0.05))
	if _creature_profile in ["avian", "dragon"]:
		var idle_flap := sin(_clock * 1.7) * 0.035
		_add("wing_l", Vector3(0, 0, idle_flap))
		_add("wing_r", Vector3(0, 0, -idle_flap))

func _pose_locomotion(dt: float, amplitude: float, base_freq: float) -> void:
	if _travel_active:
		var stride := stride_for_speed(_travel_speed) * _profile_stride_scale
		_phase += TAU * _travel_dist / stride
		amplitude = swing_for_stride(stride)
	else:
		_phase += dt * (base_freq + clampf(speed, 0.0, 12.0) * 0.45)
	var s := sin(_phase)
	var c := cos(_phase)
	var step_index := int(floor(_phase / PI))
	if step_index != _last_footstep_index:
		if _last_footstep_index >= 0 and step_index > _last_footstep_index:
			var count := mini(step_index - _last_footstep_index, 3)
			for step in count:
				var side := "left" if (step_index - count + step) % 2 == 0 else "right"
				footstep.emit(side, clampf(amplitude, 0.25, 1.5))
		_last_footstep_index = step_index
	var bounce := absf(s) * amplitude * 0.10 * _profile_bounce
	var run_boost := 1.35 if amplitude > 0.85 else 1.0
	# Biped alternation and quadruped diagonal/two-beat gallop share one distance-driven cycle.
	if _creature_profile in ["quadruped", "dragon", "golem"]:
		var gallop := _gait_style == "gallop" or (_gait_style == "auto" and amplitude > 0.85)
		if gallop:
			var front := s
			var hind := sin(_phase - 0.82)
			_add("leg_l", Vector3(front * amplitude, 0, front * 0.05))
			_add("leg_r", Vector3(front * amplitude * 0.92, 0, -front * 0.05))
			_add("leg_bl", Vector3(hind * amplitude * 0.95, 0, 0))
			_add("leg_br", Vector3(hind * amplitude * 0.9, 0, 0))
		else:
			_add("leg_l", Vector3(s * amplitude, 0, s * 0.05))
			_add("leg_r", Vector3(-s * amplitude, 0, -s * 0.05))
			_add("leg_bl", Vector3(-s * amplitude * 0.95, 0, 0))
			_add("leg_br", Vector3(s * amplitude * 0.9, 0, 0))
	else:
		_add("leg_l", Vector3(s * amplitude, 0, s * 0.05))
		_add("leg_r", Vector3(-s * amplitude, 0, -s * 0.05))
		_add("leg_br", Vector3(s * amplitude * 0.95, 0, 0))
		_add("leg_bl", Vector3(-s * amplitude * 0.95, 0, 0))
	# arms counter-swing
	_add("arm_l", Vector3(-s * amplitude * 0.85, 0, 0.08))
	_add("arm_r", Vector3(s * amplitude * 0.85, 0, -0.08))
	# torso lean + sway
	_add("body", Vector3(0.06 + bounce + (0.12 if amplitude > 0.85 else 0.0), sin(_phase * 0.5) * 0.05, s * 0.06))
	_add("head", Vector3(-bounce * 0.5 * _profile_head_bob, 0, -s * 0.04 * _profile_head_bob))
	_add("tail", Vector3(0, s * 0.35 * _profile_tail_sway, c * 0.1 * _profile_tail_sway))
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
	# Creature-specific gait accents use the same distance-driven phase as the legs.
	if _creature_profile in ["avian", "dragon"]:
		var flap := sin(_phase * 1.65 * _profile_wing_rate) * (0.22 if _creature_profile == "avian" else 0.34)
		_add("wing_l", Vector3(flap, 0, 0.08 + flap * 0.4))
		_add("wing_r", Vector3(flap, 0, -0.08 - flap * 0.4))
	if _creature_profile == "aquatic":
		_add("tail", Vector3(0, s * 0.48 * _profile_tail_sway, c * 0.12))
		_add("fin_l", Vector3(0, 0, s * 0.18))
		_add("fin_r", Vector3(0, 0, -s * 0.18))
	if _creature_profile in ["quadruped", "dragon", "golem"]:
		_add("neck", Vector3(-s * 0.08, 0, 0))
		_add("jaw", Vector3(absf(s) * 0.025, 0, 0))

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
	if _combat_style == "bow":
		_pose_bow_draw()
		return
	if _combat_style == "magic":
		_pose_cast()
		return
	if _combat_style == "spear":
		_add("arm_r", Vector3(-1.05 * wind + 1.75 * strike, 0.12 * strike, -0.12))
		_add("arm_l", Vector3(-0.82 * strike, 0, 0.16))
		_add("body", Vector3(-0.12 * wind - 0.16 * strike, -0.32 * strike, -0.18 * strike))
		_add("head", Vector3(0.12 * strike, 0, 0))
		_add("leg_l", Vector3(0.2 * strike, 0, 0.08))
		_add("leg_r", Vector3(-0.12 * strike, 0, -0.08))
		return
	if _combat_style == "dual":
		_add("arm_r", Vector3(-swing, 0.12 * strike, -0.38 * strike))
		_add("arm_l", Vector3(0.35 - swing * 0.72, -0.1 * strike, 0.42 * strike))
		_add("body", Vector3(0.08 * wind - 0.22 * strike, -0.42 * strike, 0.16 * strike))
		_add("head", Vector3(0.18 * strike, 0, 0))
		return
	if _combat_style == "unarmed":
		_add("arm_r", Vector3(-swing * 0.82, 0.08 * strike, -0.18 * strike))
		_add("arm_l", Vector3(-0.35 * strike, 0, 0.3 * strike))
		_add("body", Vector3(-0.08 * strike, -0.28 * strike, 0.08 * strike))
		_add("head", Vector3(0.12 * strike, 0, 0))
		return
	if _combat_style == "heavy":
		swing *= 1.28
	_add("arm_r", Vector3(-swing, 0.15 * strike, -0.35 * strike))
	_add("arm_l", Vector3(-0.55 * strike, 0, 0.25 * strike))
	_add("body", Vector3(0.08 * wind - 0.2 * strike, -0.45 * strike, 0.12 * strike))
	_add("head", Vector3(0.15 * wind + 0.25 * strike, 0, 0.08 * strike))
	_add("leg_l", Vector3(0.15 * strike, 0, 0))
	_add("leg_r", Vector3(-0.1 * strike, 0, 0))
	_add("neck", Vector3(-0.24 * strike, 0, 0))
	_add("jaw", Vector3(0.16 * strike, 0, 0))
	_add("tail", Vector3(0, -0.38 * strike, 0.12 * strike))
	_add("wing_l", Vector3(-0.28 * strike, 0, 0.5 * strike))
	_add("wing_r", Vector3(-0.28 * strike, 0, -0.5 * strike))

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

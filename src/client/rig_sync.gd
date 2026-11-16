# STATUS: DONE
# PHASE: 6
# DEPENDS: client/animation_driver.gd
# SPEC: Bridges the AnimationDriver (which rotates plain Node3D "parts") onto a skinned Skeleton3D. Each frame it copies
#   the proxy pivots' rotations onto the matching bones and derives elbow / knee bends from the arm / leg swing so the
#   imported, skinned female model walks, runs, attacks and gathers with bending limbs.
class_name RigSync
extends Node

var skeleton: Skeleton3D
var proxies: Dictionary = {}     # part name -> Node3D pivot driven by AnimationDriver
var leg_scale := 0.7             # skirted imported female damps the leg swing; skinned owner heroes use 1.0
var secondary := false           # also drive foot / hand / hair / skirt bones (owner heroes)
var _t := 0.0
var _bone := {}                  # bone name -> index
var secondary_profile: Dictionary = {}
var _secondary_pose: Dictionary = {}
var _secondary_velocity: Dictionary = {}

func setup(p_skeleton: Skeleton3D, p_proxies: Dictionary) -> void:
	skeleton = p_skeleton
	proxies = p_proxies
	for i in skeleton.get_bone_count(): _bone[skeleton.get_bone_name(i)] = i

func set_secondary_profile(profile: Dictionary) -> void:
	secondary_profile = profile.duplicate(true)
	_secondary_pose.clear()
	_secondary_velocity.clear()

func _rot(part: String) -> Vector3:
	var n := proxies.get(part) as Node3D
	return n.rotation if n != null else Vector3.ZERO

func _pose(bone: String, euler: Vector3) -> void:
	if not _bone.has(bone): return
	skeleton.set_bone_pose_rotation(int(_bone[bone]), Basis.from_euler(euler).get_rotation_quaternion())

func _process(_dt: float) -> void:
	if skeleton == null: return
	_pose("spine", _rot("body"))
	_pose("pelvis", _rot("hips"))
	_pose("chest", _rot("chest"))
	_pose("head", _rot("head"))
	for side in ["l", "r"]:
		var arm := _rot("arm_" + side)
		_pose("arm_" + side, arm)
		# Elbow: use the driver's own fore_* pivot when the rig has one, else derive a bend from the arm swing.
		if proxies.has("fore_" + side):
			_pose("fore_" + side, _rot("fore_" + side))
		else:
			_pose("fore_" + side, Vector3(0.22 + maxf(0.0, arm.x) * 0.7 + absf(arm.z) * 0.2, 0, 0))
		var leg := _rot("leg_" + side) * leg_scale
		_pose("leg_" + side, leg)
		# Knee: use the driver's own shin_* pivot (real gait knee flexion) when present, else derive it from the swing.
		if proxies.has("shin_" + side):
			_pose("shin_" + side, _rot("shin_" + side))
		else:
			_pose("shin_" + side, Vector3(-maxf(0.0, -leg.x) * 1.25 - maxf(0.0, leg.x) * 0.15, 0, 0))

	if secondary: _process_secondary(_dt)

func _spring_pose(bone: String, target: Vector3, dt: float, stiffness: float, damping: float) -> void:
	var current: Vector3 = _secondary_pose.get(bone, Vector3.ZERO)
	var velocity: Vector3 = _secondary_velocity.get(bone, Vector3.ZERO)
	var acceleration := (target - current) * stiffness - velocity * damping
	velocity += acceleration * dt
	current += velocity * dt
	_secondary_pose[bone] = current
	_secondary_velocity[bone] = velocity
	_pose(bone, current)

func _process_secondary(dt: float) -> void:
	var step := clampf(dt, 0.0, 0.05)
	_t += step
	for side in ["l", "r"]:
		_pose("foot_" + side, _rot("foot_" + side))
		_pose("hand_" + side, _rot("hand_" + side))
	var ll := _rot("leg_l").x
	var lr := _rot("leg_r").x
	var fwd := maxf(maxf(ll, lr), 0.0)
	var back := minf(minf(ll, lr), 0.0)
	# Non-owner rigs retain the legacy secondary motion; owner heroes opt into per-character spring profiles.
	if secondary_profile.is_empty():
		_pose("skirt_f", Vector3(fwd * 0.55, 0, 0))
		_pose("skirt_b", Vector3(back * 0.55, 0, 0))
		_pose("skirt_l", Vector3(ll * 0.3, 0, -absf(ll) * 0.06))
		_pose("skirt_r", Vector3(lr * 0.3, 0, absf(lr) * 0.06))
		var legacy_swing := (absf(ll) + absf(lr)) * 0.5
		var legacy_head := _rot("head")
		_pose("hair", Vector3(0.05 * sin(_t * 1.9) + legacy_swing * 0.25, 0.04 * sin(_t * 1.3), -legacy_head.y * 0.3))
		return
	# Independent damped panels lag behind the legs instead of being rigidly pulled along with them.
	var skirt_scale := maxf(0.0, float(secondary_profile.get("skirt_sway", 1.0)))
	var skirt_k := maxf(1.0, float(secondary_profile.get("skirt_spring", 30.0)))
	var skirt_d := maxf(0.0, float(secondary_profile.get("skirt_damping", 9.0)))
	_spring_pose("skirt_f", Vector3(fwd * 0.55 * skirt_scale, 0, 0), step, skirt_k, skirt_d)
	_spring_pose("skirt_b", Vector3(back * 0.55 * skirt_scale, 0, 0), step, skirt_k, skirt_d)
	_spring_pose("skirt_l", Vector3(ll * 0.3 * skirt_scale, 0, -absf(ll) * 0.06 * skirt_scale), step, skirt_k * 0.9, skirt_d)
	_spring_pose("skirt_r", Vector3(lr * 0.3 * skirt_scale, 0, absf(lr) * 0.06 * skirt_scale), step, skirt_k * 0.9, skirt_d)
	# Hair has its own lighter spring; it follows head turns and gait with a small delayed response.
	var swing := (absf(ll) + absf(lr)) * 0.5
	var hr := _rot("head")
	var hair_k := maxf(1.0, float(secondary_profile.get("hair_spring", 34.0)))
	var hair_d := maxf(0.0, float(secondary_profile.get("hair_damping", 9.5)))
	_spring_pose("hair", Vector3(0.05 * sin(_t * 1.9) + swing * 0.25, 0.04 * sin(_t * 1.3), -hr.y * 0.3), step, hair_k, hair_d)

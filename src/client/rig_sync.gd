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
var _bone := {}                  # bone name -> index

func setup(p_skeleton: Skeleton3D, p_proxies: Dictionary) -> void:
	skeleton = p_skeleton
	proxies = p_proxies
	for i in skeleton.get_bone_count(): _bone[skeleton.get_bone_name(i)] = i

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
		var leg := _rot("leg_" + side) * 0.7   # skirted model: damp the leg swing
		_pose("leg_" + side, leg)
		# Knee: use the driver's own shin_* pivot (real gait knee flexion) when present, else derive it from the swing.
		if proxies.has("shin_" + side):
			_pose("shin_" + side, _rot("shin_" + side))
		else:
			_pose("shin_" + side, Vector3(-maxf(0.0, -leg.x) * 1.25 - maxf(0.0, leg.x) * 0.15, 0, 0))

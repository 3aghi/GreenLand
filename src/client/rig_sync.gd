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
		_pose("fore_" + side, Vector3(0.22 + maxf(0.0, arm.x) * 0.7 + absf(arm.z) * 0.2, 0, 0))
		var leg := _rot("leg_" + side) * 0.7   # skirted model: damp the leg swing
		_pose("leg_" + side, leg)
		_pose("shin_" + side, Vector3(-maxf(0.0, -leg.x) * 1.25 - maxf(0.0, leg.x) * 0.15, 0, 0))
		_pose("fore_" + side, _rot("fore_" + side))
		_pose("shoulder_" + side, _rot("shoulder_" + side))
		_pose("foot_" + side, _rot("foot_" + side))
		_pose("hand_" + side, _rot("hand_" + side))
		_pose("finger_" + side, _rot("finger_" + side))
	_pose("neck", _rot("neck"))
	_pose("jaw", _rot("jaw"))
	_pose("tail", _rot("tail"))
	_pose("tail_1", _rot("tail_1"))
	_pose("tail_2", _rot("tail_2"))
	_pose("tail_tip", _rot("tail_tip"))
	_pose("wing_l", _rot("wing_l"))
	_pose("wing_r", _rot("wing_r"))
	_pose("ear_l", _rot("ear_l"))
	_pose("ear_r", _rot("ear_r"))
	_pose("fin_l", _rot("fin_l"))
	_pose("fin_r", _rot("fin_r"))

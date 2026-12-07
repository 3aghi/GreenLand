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
var retarget: Dictionary = {}    # VRM rigs: contract bone -> {i, rest, a, h} (see OwnerHeroes._vrm_retarget); empty = contract skeleton
var sway_bones: Array = []       # VRM hair strands: {i, rest, ph}; swung gently + with the walking speed
var springs: Array = []          # J_Sec_* jiggle bones: {i, rest, kind, x:Vector2, v:Vector2, k, c, g, lim, lag}
var _hip_idx := -1
var _hip_last := Vector3.ZERO
var _vel_last := Vector3.ZERO
var _acc := Vector3.ZERO
var _t := 0.0
var _bone := {}                  # bone name -> index

func setup(p_skeleton: Skeleton3D, p_proxies: Dictionary) -> void:
	skeleton = p_skeleton
	proxies = p_proxies
	for i in skeleton.get_bone_count(): _bone[skeleton.get_bone_name(i)] = i

## Finds the breast / glute / ponytail bones of a model that has them and prepares their damped springs.
func setup_springs() -> void:
	springs.clear()
	_hip_idx = int(_bone.get("J_Bip_C_Hips", -1))
	for n in _bone:
		var nm := str(n)
		if not nm.begins_with("J_Sec_"): continue
		var d := {"i": int(_bone[nm]), "rest": skeleton.get_bone_rest(int(_bone[nm])).basis.get_rotation_quaternion(), "x": Vector2.ZERO, "v": Vector2.ZERO}
		if nm.begins_with("J_Sec_Breast"):   # heavy and soft: slow wobble that overshoots
			d.merge({"kind": "breast", "k": 120.0, "c": 5.5, "g": 0.020, "lim": 0.40, "lag": 0.0})
		elif nm.begins_with("J_Sec_Butt"):
			d.merge({"kind": "butt", "k": 150.0, "c": 7.5, "g": 0.012, "lim": 0.26, "lag": 0.0})
		elif nm.begins_with("J_Sec_Hair") or nm.begins_with("J_Sec_Lock"):   # chain: every link a little softer and later than the previous
			var li := int(nm.substr(nm.length() - 1))
			d.merge({"kind": "hair", "k": 70.0 - 9.0 * float(li), "c": 3.2, "g": 0.020 + 0.004 * float(li), "lim": 0.55, "lag": float(li)})
		else: continue
		springs.append(d)

func _step_springs(dt: float) -> void:
	if springs.is_empty() or skeleton == null or dt <= 0.0: return
	dt = minf(dt, 0.033)
	var basis := skeleton.global_transform.basis.orthonormalized()
	var pos := skeleton.global_transform * skeleton.get_bone_global_pose(_hip_idx).origin if _hip_idx >= 0 else skeleton.global_position
	var vel := (pos - _hip_last) / dt
	var acc := (vel - _vel_last) / dt
	_hip_last = pos; _vel_last = vel
	_acc = _acc.lerp(acc, clampf(dt * 28.0, 0.0, 1.0))
	var a: Vector3 = basis.inverse() * _acc                  # in the character's own frame (x right, y up, z back/forward per model)
	a = Vector3(clampf(a.x, -60.0, 60.0), clampf(a.y, -60.0, 60.0), clampf(a.z, -60.0, 60.0))
	var run := clampf(vel.length() / 6.0, 0.0, 1.0)
	for sp in springs:
		var force := Vector2(-a.y, a.z)                      # drive: vertical -> pitch, forward/back -> pitch, lateral -> roll
		var kind: String = sp["kind"]
		var g: float = sp["g"]
		var f := Vector2(force.x + force.y, -a.x)
		if kind == "hair": f = Vector2(force.y, -a.x * 0.8) + Vector2(0.0, 0.0)
		var x: Vector2 = sp["x"]; var v: Vector2 = sp["v"]
		var acc2 := f * g * float(sp["k"]) - x * float(sp["k"]) - v * float(sp["c"])
		v += acc2 * dt; x += v * dt
		var lim: float = sp["lim"]
		x = Vector2(clampf(x.x, -lim, lim), clampf(x.y, -lim, lim))
		sp["x"] = x; sp["v"] = v
		var idle := 0.012 * sin(_t * 1.4 + float(sp["i"])) * (1.0 + run)   # breathing / slight life when standing
		skeleton.set_bone_pose_rotation(int(sp["i"]), (sp["rest"] as Quaternion) * Quaternion.from_euler(Vector3(x.x + idle, 0.0, x.y)))

func _rot(part: String) -> Vector3:
	var n := proxies.get(part) as Node3D
	return n.rotation if n != null else Vector3.ZERO

func _pose(bone: String, euler: Vector3) -> void:
	if not retarget.is_empty():
		if retarget.has(bone):
			var r: Dictionary = retarget[bone]
			var b: Basis = (r["a"] as Basis) * Basis.from_euler(euler) * (r["h"] as Basis)
			var q := b.get_rotation_quaternion()
			skeleton.set_bone_pose_rotation(int(r["i"]), (r["rest"] as Quaternion) * q)
			for f in r.get("follow", []):
				skeleton.set_bone_pose_rotation(int(f["i"]), (f["rest"] as Quaternion) * q)
		return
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

func _process_secondary(dt: float) -> void:
	_t += dt
	_step_springs(dt)
	if not sway_bones.is_empty():
		var sp := (absf(_rot("leg_l").x) + absf(_rot("leg_r").x)) * 0.5
		for sb in sway_bones:
			var a := 0.05 * sin(_t * 1.7 + float(sb["ph"])) + sp * 0.07
			var b := 0.035 * sin(_t * 1.1 + float(sb["ph"]) * 1.3)
			skeleton.set_bone_pose_rotation(int(sb["i"]), (sb["rest"] as Quaternion) * Quaternion.from_euler(Vector3(a, 0.0, b)))
	for side in ["l", "r"]:
		_pose("foot_" + side, _rot("foot_" + side))
		_pose("hand_" + side, _rot("hand_" + side))
	var ll := _rot("leg_l").x
	var lr := _rot("leg_r").x
	var fwd := maxf(maxf(ll, lr), 0.0)
	var back := minf(minf(ll, lr), 0.0)
	# Skirt panels: the front lifts with the forward leg, the back with the trailing leg, the sides follow their leg.
	_pose("skirt_f", Vector3(fwd * 0.55, 0, 0))
	_pose("skirt_b", Vector3(back * 0.55, 0, 0))
	_pose("skirt_l", Vector3(ll * 0.3, 0, -absf(ll) * 0.06))
	_pose("skirt_r", Vector3(lr * 0.3, 0, absf(lr) * 0.06))
	# Hair streams back with speed (leg swing amplitude) and breathes a little at rest.
	var swing := (absf(ll) + absf(lr)) * 0.5
	var hr := _rot("head")
	_pose("hair", Vector3(0.05 * sin(_t * 1.9) + swing * 0.25, 0.04 * sin(_t * 1.3), -hr.y * 0.3))

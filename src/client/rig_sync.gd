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
var _chest := -1
var _col_groups: Array = []      # hair / lock chains that must not sink into the body: {sp:[indices into springs], m:[margin per sample]}
var _hip_last := Vector3.ZERO
var _vel_last := Vector3.ZERO
var _acc := Vector3.ZERO
var _t := 0.0
var breast_support := 0.0        # 0..1: a push-up bra holds the breasts up and together (set via set_breast_support)
const SUPPORT_LIFT := 0.22      # extra pitch of each breast bone at full support (rad)
const SUPPORT_CENTER := 0.10    # extra roll toward the chest centre at full support (rad)
const SUPPORT_UP := 0.032       # a push-up bra lifts each breast this far (m, skeleton space)
const SUPPORT_IN := 0.028       # ... and squeezes it toward the centre line (cleavage)
const SUPPORT_FWD := 0.006
var _bone := {}                  # bone name -> index

func setup(p_skeleton: Skeleton3D, p_proxies: Dictionary) -> void:
	skeleton = p_skeleton
	proxies = p_proxies
	for i in skeleton.get_bone_count(): _bone[skeleton.get_bone_name(i)] = i

## Finds the breast / glute / ponytail bones of a model that has them and prepares their damped springs.
func set_breast_support(v: float) -> void:
	breast_support = clampf(v, 0.0, 1.0)

## Rest-pose offset of a spring from a worn garment (breast lift + squeeze); zero for everything else.
func _support_offset(sp: Dictionary) -> Vector2:
	if breast_support <= 0.0 or str(sp["kind"]) != "breast": return Vector2.ZERO
	var side := 1.0 if str(sp["name"]).ends_with("_L") else -1.0
	return Vector2(SUPPORT_LIFT, SUPPORT_CENTER * side) * breast_support

## Translation of a breast bone held by a worn bra (the bone moves, the soft mesh follows it): up and toward the centre line.
func _write_support_pos(sp: Dictionary) -> void:
	if str(sp["kind"]) != "breast": return
	var i := int(sp["i"])
	var rp: Vector3 = sp.get("rest_pos", Vector3.ZERO)
	var side := 1.0 if str(sp["name"]).ends_with("_L") else -1.0
	var d := Vector3(-side * SUPPORT_IN, SUPPORT_UP, SUPPORT_FWD) * breast_support
	var par := skeleton.get_bone_parent(i)
	var pb := skeleton.get_bone_global_rest(par).basis if par >= 0 else Basis.IDENTITY
	skeleton.set_bone_pose_position(i, rp + pb.inverse() * d)

func setup_springs() -> void:
	springs.clear()
	_hip_idx = int(_bone.get("J_Bip_C_Hips", -1))
	for n in _bone:
		var nm := str(n)
		if not nm.begins_with("J_Sec_"): continue
		var d := {"name": nm, "i": int(_bone[nm]), "rest": skeleton.get_bone_rest(int(_bone[nm])).basis.get_rotation_quaternion(), "rest_pos": skeleton.get_bone_rest(int(_bone[nm])).origin, "x": Vector2.ZERO, "v": Vector2.ZERO}
		if nm.begins_with("J_Sec_Breast"):   # heavy and soft: slow wobble that overshoots
			d.merge({"kind": "breast", "k": 120.0, "c": 5.5, "g": 0.020, "lim": 0.40, "lag": 0.0})
		elif nm.begins_with("J_Sec_Butt"):
			d.merge({"kind": "butt", "k": 150.0, "c": 7.5, "g": 0.012, "lim": 0.26, "lag": 0.0})
		elif nm.begins_with("J_Sec_Hair") or nm.begins_with("J_Sec_Lock"):   # chain: every link a little softer and later than the previous
			var li := int(nm.substr(nm.length() - 1))
			d.merge({"kind": "hair", "k": 70.0 - 9.0 * float(li), "c": 3.2, "g": 0.020 + 0.004 * float(li), "lim": 0.55, "lag": float(li)})
		else: continue
		springs.append(d)
	_build_collision_groups()

func _build_collision_groups() -> void:
	_col_groups.clear()
	_chest = int(_bone.get("J_Bip_C_Chest", -1))
	if _chest < 0: return
	# ponytail links hang behind the head/back (wide, so a bigger margin); face locks are thin
	for spec in [["J_Sec_Hair_", [0.0, 0.025, 0.038, 0.042, 0.04]], ["J_Sec_LockL_", [0.0, 0.012, 0.016, 0.016]], ["J_Sec_LockR_", [0.0, 0.012, 0.016, 0.016]]]:
		var idxs: Array = []
		for k in springs.size():
			if str(springs[k]["name"]).begins_with(str(spec[0])): idxs.append(k)
		idxs.sort_custom(func(a, b): return str(springs[a]["name"]) < str(springs[b]["name"]))
		if idxs.size() >= 2: _col_groups.append({"sp": idxs, "m": spec[1]})

## Occupancy of the torso / neck / head in the chest's rest frame (generated table, see lyra_collision.gd).
func _body_inside(q: Vector3, margin: float) -> bool:
	var fx := absf(q.x) / LyraCollision.DX
	var fy := (q.y - LyraCollision.Y0) / LyraCollision.DY
	var x0 := int(floorf(fx)); var y0 := int(floorf(fy))
	var tx := fx - float(x0); var ty := fy - float(y0)
	var lo := 0.0; var hi := 0.0; var all := true
	var wsum := 0.0
	for dx in 2:
		for dy in 2:
			var ix := x0 + dx; var iy := y0 + dy
			var w := (tx if dx == 1 else 1.0 - tx) * (ty if dy == 1 else 1.0 - ty)
			if ix < 0 or ix >= LyraCollision.NX or iy < 0 or iy >= LyraCollision.NY: all = false; continue
			var c := ix * LyraCollision.NY + iy
			var l: float = LyraCollision.ZMIN[c]; var h: float = LyraCollision.ZMAX[c]
			if l > h: all = false; continue
			lo += l * w; hi += h * w; wsum += w
	if not all:                       # an empty neighbour: only trust a nearby occupied cell
		if wsum < 0.55: return false
		lo /= wsum; hi /= wsum
	return q.z > lo - margin and q.z < hi + margin

func _chain_hits(g: Dictionary) -> bool:
	var grest := skeleton.get_bone_global_rest(_chest)
	var inv := skeleton.get_bone_global_pose(_chest).affine_inverse()
	var pts: Array = []
	for k in g["sp"]: pts.append(skeleton.get_bone_global_pose(int(springs[k]["i"])).origin)
	pts.append((pts[pts.size() - 1] as Vector3) + ((pts[pts.size() - 1] as Vector3) - (pts[pts.size() - 2] as Vector3)) * 0.9)      # tip of the last link
	var ms: Array = g["m"]
	for i in range(1, pts.size()):
		var q: Vector3 = grest * (inv * (pts[i] as Vector3))
		var q2: Vector3 = grest * (inv * ((pts[i] as Vector3).lerp(pts[i - 1] as Vector3, 0.5)))
		var m := float(ms[mini(i, ms.size() - 1)])
		if _body_inside(q, m) or _body_inside(q2, m): return true
	return false

func _apply_spring(sp: Dictionary) -> void:
	var x: Vector2 = sp["x"]
	_write_support_pos(sp)
	skeleton.set_bone_pose_rotation(int(sp["i"]), (sp["rest"] as Quaternion) * Quaternion.from_euler(Vector3(x.x + float(sp.get("idle", 0.0)) + _support_offset(sp).x, 0.0, x.y + _support_offset(sp).y)))

func _resolve_collisions() -> void:
	for g in _col_groups:
		for _it in 6:
			if not _chain_hits(g): break
			for k in g["sp"]:
				var sp: Dictionary = springs[k]
				sp["x"] = (sp["x"] as Vector2) * 0.55; sp["v"] = (sp["v"] as Vector2) * 0.3
				_apply_spring(sp)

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
		# hanging hair must never swing into the head/body: ponytail pitch x<0 and lock pitch x>0 go into the body
		var nm2: String = str(sp.get("name", ""))
		if nm2.begins_with("J_Sec_Hair"):
			x = Vector2(clampf(x.x, -0.05, lim), clampf(x.y, -0.25, 0.25))
		elif nm2.begins_with("J_Sec_Lock"):
			x = Vector2(clampf(x.x, -lim, 0.02), clampf(x.y, -0.08, 0.08))
		if (nm2.begins_with("J_Sec_Hair") and x.x <= -0.05) or (nm2.begins_with("J_Sec_Lock") and x.x >= 0.02): v.x *= 0.3
		sp["x"] = x; sp["v"] = v
		var idle := 0.012 * sin(_t * 1.4 + float(sp["i"])) * (1.0 + run)   # breathing / slight life when standing
		sp["idle"] = idle
		_write_support_pos(sp)
		skeleton.set_bone_pose_rotation(int(sp["i"]), (sp["rest"] as Quaternion) * Quaternion.from_euler(Vector3(x.x + idle + _support_offset(sp).x, 0.0, x.y + _support_offset(sp).y)))
	_resolve_collisions()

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

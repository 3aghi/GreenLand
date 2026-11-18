# STATUS: DONE
# PHASE: 9
# DEPENDS: client/animation_driver.gd
# SPEC: Hand-keyed action animations for humanoid rigs (owner heroes + the procedural main character): sword combo,
#   spear thrust, club / great-axe smash, axe chop, pickaxe mine, punch combo, bow draw + release, crossbow / gun shot,
#   fishing (cast, wait, reel, catch), sickle, hammer, gather, eat, spell cast. Every move is a set of key-framed
#   channels (time 0..1 of the one-shot, smooth easing between keys) applied to the driver's pivots.
#   Conventions (verified by render): arm_r outward = +z, arm_l outward = -z; arm / leg +x = forward; fore +x = elbow
#   bend; body +x = lean back (forward lean negative); body yaw + = turn left (right shoulder forward).
#   The weapon is held in the RIGHT hand (fore_r), so the bow is held by the right arm and drawn with the left.
class_name HumanoidMoves
extends RefCounted

const DURATION := {
	"slash": 0.58, "thrust": 0.58, "smash": 0.78, "chop": 0.78, "mine": 0.82, "punch": 0.42, "bow": 1.15, "shoot": 0.6,
	"fish_cast": 1.0, "fish_catch": 1.1, "sickle": 0.6, "hammer": 0.68, "gather": 0.85, "eat": 1.5, "cast": 0.9,
	"jump": 0.75, "look": 2.6, "stretch": 2.2, "climb": 1.6, "cheer": 1.7, "flex": 1.9, "curtsy": 2.1, "dance": 3.2, "handshake": 2.0,
}
const LOOPS := ["fish_wait", "fish_reel", "swim", "sit", "sleep"]
## Emote wheel: generic ones first, then the hero's own (OwnerHeroes `emote`), then sitting down.
const EMOTES := ["wave", "cheer", "dance"]

## Key-frames of an oscillation: base + amp * sin(2*pi*(cycles*t + phase)), sampled `steps` times over 0..1.
static func osc(base: float, amp: float, cycles: float, phase: float = 0.0, steps: int = 24) -> Array:
	var out := []
	for i in steps + 1:
		var t := float(i) / float(steps)
		out.append([t, base + amp * sin(TAU * (cycles * t + phase))])
	return out

static func handles(state: String) -> bool:
	return DURATION.has(state) or state in LOOPS

## Smooth key-frame evaluation: keys = [[t0, v0], [t1, v1], ...] sorted by time; eased between keys, held outside.
static func ev(t: float, keys: Array) -> float:
	if keys.is_empty(): return 0.0
	if t <= float(keys[0][0]): return float(keys[0][1])
	for i in range(1, keys.size()):
		var t1: float = keys[i][0]
		if t <= t1:
			var t0: float = keys[i - 1][0]
			var a: float = keys[i - 1][1]
			var b: float = keys[i][1]
			var u := clampf((t - t0) / maxf(t1 - t0, 0.0001), 0.0, 1.0)
			u = u * u * (3.0 - 2.0 * u)
			return lerpf(a, b, u)
	return float(keys[keys.size() - 1][1])

static func _channels(name: String, combo: int) -> Dictionary:
	match name:
		"look":      # idle fidget: glances left, then right, shifts weight
			return {
				"head_y": [[0, 0], [0.2, 0.7], [0.4, 0.7], [0.55, -0.7], [0.75, -0.7], [1, 0]],
				"head_x": [[0, 0], [0.2, 0.05], [0.55, 0.05], [1, 0]],
				"body_y": [[0, 0], [0.2, 0.2], [0.4, 0.2], [0.55, -0.2], [0.75, -0.2], [1, 0]],
				"hips_y": [[0, 0], [0.2, 0.1], [0.55, -0.1], [1, 0]]}
		"stretch":   # idle fidget: both arms up and back, a lean back, then relax
			return {
				"ar_x": [[0, 0.1], [0.3, 2.6], [0.65, 2.6], [1, 0.1]], "al_x": [[0, 0.1], [0.3, 2.6], [0.65, 2.6], [1, 0.1]],
				"ar_z": [[0, 0.1], [0.3, 0.4], [0.65, 0.4], [1, 0.1]], "al_z": [[0, -0.1], [0.3, -0.4], [0.65, -0.4], [1, -0.1]],
				"fr_x": [[0, 0.3], [0.3, 0.1], [1, 0.3]], "fl_x": [[0, 0.2], [0.3, 0.1], [1, 0.2]],
				"body_x": [[0, 0], [0.3, 0.2], [0.65, 0.2], [1, 0]], "head_x": [[0.3, 0.3], [0.65, 0.3], [1, 0]]}
		"climb":     # hugging a trunk: hands and feet alternate, body close to the tree
			return {
				"ar_x": osc(2.5, 0.45, 2.0), "al_x": osc(2.5, 0.45, 2.0, 0.5), "ar_z": [[0, 0.25]], "al_z": [[0, -0.25]],
				"fr_x": osc(0.6, 0.35, 2.0, 0.25), "fl_x": osc(0.6, 0.35, 2.0, 0.75),
				"lhip": osc(0.85, 0.45, 2.0), "rhip": osc(0.85, 0.45, 2.0, 0.5),
				"lknee": osc(1.3, 0.4, 2.0, 0.25), "rknee": osc(1.3, 0.4, 2.0, 0.75),
				"body_x": [[0, -0.1]], "head_x": [[0, -0.35]], "root_y": osc(-0.06, 0.04, 4.0)}
		"cheer":     # both arms up, two small hops
			return {
				"ar_x": [[0, 0.3], [0.15, 2.9], [0.4, 2.55], [0.6, 2.9], [0.8, 2.55], [1, 0.3]],
				"al_x": [[0, 0.3], [0.15, 2.9], [0.4, 2.55], [0.6, 2.9], [0.8, 2.55], [1, 0.3]],
				"ar_z": [[0, 0.1], [0.15, 0.35], [1, 0.1]], "al_z": [[0, -0.1], [0.15, -0.35], [1, -0.1]],
				"fr_x": [[0, 0.3], [0.15, 0.2], [1, 0.3]], "fl_x": [[0, 0.2], [0.15, 0.2], [1, 0.2]],
				"body_x": [[0, 0], [0.15, 0.12], [0.8, 0.12], [1, 0]], "head_x": [[0.15, 0.2], [0.8, 0.2], [1, 0]],
				"lhip": [[0, 0], [0.3, 0.0], [0.38, 0.35], [0.5, 0], [0.6, 0.0], [0.68, 0.35], [0.8, 0]],
				"rhip": [[0, 0], [0.3, 0.0], [0.38, 0.1], [0.5, 0], [0.6, 0.0], [0.68, 0.1], [0.8, 0]],
				"lknee": [[0, 0], [0.38, 0.6], [0.5, 0], [0.68, 0.6], [0.8, 0]],
				"rknee": [[0, 0], [0.38, 0.7], [0.5, 0], [0.68, 0.7], [0.8, 0]],
				"root_y": [[0, 0], [0.3, 0], [0.38, 0.14], [0.5, 0], [0.6, 0], [0.68, 0.14], [0.8, 0]]}
		"handshake": # right hand out, firm pump, a nod at the end (the partner plays its own copy)
			return {
				"ar_x": [[0, 0.1], [0.2, 1.2], [0.8, 1.2], [1, 0.1]], "ar_z": [[0, 0.1], [0.2, 0.05], [1, 0.1]],
				"fr_x": [[0, 0.3], [0.2, 0.55], [0.3, 0.8], [0.4, 0.5], [0.5, 0.8], [0.6, 0.5], [0.7, 0.8], [0.8, 0.55], [1, 0.3]],
				"al_x": [[0, 0.1], [1, 0.1]], "body_x": [[0, 0], [0.2, 0.06], [0.8, 0.06], [1, 0]],
				"head_x": [[0, 0], [0.75, 0.0], [0.85, 0.3], [1, 0]]}
		"flex":      # strongman double-biceps pose (the boy's own emote)
			return {
				"ar_x": [[0, 0.1], [0.25, 0.15], [0.8, 0.15], [1, 0.1]], "al_x": [[0, 0.1], [0.25, 0.15], [0.8, 0.15], [1, 0.1]],
				"ar_z": [[0, 0.1], [0.25, 1.45], [0.8, 1.45], [1, 0.1]], "al_z": [[0, -0.1], [0.25, -1.45], [0.8, -1.45], [1, -0.1]],
				"fr_x": [[0, 0.3], [0.25, 2.3], [0.5, 2.45], [0.8, 2.3], [1, 0.3]],
				"fl_x": [[0, 0.2], [0.25, 2.3], [0.5, 2.45], [0.8, 2.3], [1, 0.2]],
				"body_x": [[0, 0], [0.25, 0.06], [0.8, 0.06], [1, 0]], "head_x": [[0.25, 0.1], [0.8, 0.1], [1, 0]],
				"lunge": [[0, 0], [0.25, 0.1], [0.8, 0.1], [1, 0]], "crouch": [[0, 0], [0.25, 0.08], [0.8, 0.08], [1, 0]]}
		"curtsy":    # polite dip, skirt held with both hands (the girls' own emote)
			return {
				"ar_x": [[0, 0.1], [0.3, 0.45], [0.7, 0.45], [1, 0.1]], "al_x": [[0, 0.1], [0.3, 0.45], [0.7, 0.45], [1, 0.1]],
				"ar_z": [[0, 0.1], [0.3, 0.5], [0.7, 0.5], [1, 0.1]], "al_z": [[0, -0.1], [0.3, -0.5], [0.7, -0.5], [1, -0.1]],
				"fr_x": [[0, 0.3], [0.3, 0.7], [0.7, 0.7], [1, 0.3]], "fl_x": [[0, 0.2], [0.3, 0.7], [0.7, 0.7], [1, 0.2]],
				"body_x": [[0, 0], [0.3, -0.18], [0.7, -0.18], [1, 0]], "head_x": [[0.3, -0.25], [0.7, -0.25], [1, 0]],
				"head_y": [[0, 0], [0.3, 0.12], [0.7, 0.12], [1, 0]],
				"lunge": [[0, 0], [0.3, 0.25], [0.7, 0.25], [1, 0]], "crouch": [[0, 0], [0.3, 0.5], [0.7, 0.5], [1, 0]]}
		"dance":     # freestyle: arms sway overhead, hips swing, small steps
			return {
				"ar_x": osc(1.5, 0.7, 2.0), "al_x": osc(1.5, 0.7, 2.0, 0.5),
				"ar_z": osc(0.5, 0.2, 4.0), "al_z": osc(-0.5, 0.2, 4.0, 0.5),
				"fr_x": osc(0.9, 0.4, 2.0, 0.25), "fl_x": osc(0.9, 0.4, 2.0, 0.75),
				"hips_y": osc(0, 0.4, 2.0), "body_y": osc(0, 0.25, 2.0, 0.5), "body_z": osc(0, 0.1, 2.0),
				"head_y": osc(0, 0.25, 2.0, 0.25),
				"lhip": osc(0.1, 0.2, 4.0).map(func(k): return [k[0], maxf(float(k[1]), 0.0)]),
				"rhip": osc(0.1, 0.2, 4.0, 0.5).map(func(k): return [k[0], maxf(float(k[1]), 0.0)]),
				"lknee": osc(0.1, 0.35, 4.0, 0.0).map(func(k): return [k[0], maxf(float(k[1]), 0.0)]),
				"rknee": osc(0.1, 0.35, 4.0, 0.5).map(func(k): return [k[0], maxf(float(k[1]), 0.0)]),
				"root_y": osc(0.0, 0.04, 4.0, 0.25).map(func(k): return [k[0], absf(float(k[1]))])}
		"slash":
			match combo % 3:
				0: return {       # horizontal sweep, right to left
					"ar_x": [[0, 0.25], [0.22, 0.4], [0.42, 1.35], [0.7, 1.1], [1, 0.25]],
					"ar_z": [[0, 0.1], [0.22, 1.4], [0.42, -0.25], [0.7, -0.1], [1, 0.1]],
					"fr_x": [[0, 0.3], [0.22, 1.0], [0.42, 0.25], [1, 0.3]],
					"al_x": [[0, 0.05], [0.22, 0.5], [0.42, 0.3], [1, 0.05]],
					"al_z": [[0.22, -0.55], [0.42, -0.7], [1, 0]],
					"body_y": [[0, 0], [0.22, -0.65], [0.42, 0.75], [0.7, 0.55], [1, 0]],
					"body_x": [[0.22, 0.05], [0.42, -0.12], [1, 0]],
					"hips_y": [[0.22, -0.3], [0.42, 0.4], [1, 0]],
					"lunge": [[0, 0], [0.22, 0.2], [0.42, 1.0], [0.8, 0.5], [1, 0]]}
				1: return {       # backhand, left to right
					"ar_x": [[0, 0.25], [0.22, 1.2], [0.42, 1.25], [0.7, 0.9], [1, 0.25]],
					"ar_z": [[0, 0.1], [0.22, -0.35], [0.42, 1.3], [0.7, 0.7], [1, 0.1]],
					"fr_x": [[0, 0.3], [0.22, 0.7], [0.42, 0.2], [1, 0.3]],
					"al_x": [[0.22, 0.3], [0.42, 0.7], [1, 0.05]],
					"al_z": [[0.22, -0.2], [0.42, -0.9], [1, 0]],
					"body_y": [[0, 0], [0.22, 0.65], [0.42, -0.75], [0.7, -0.55], [1, 0]],
					"body_x": [[0.42, -0.1], [1, 0]],
					"hips_y": [[0.22, 0.3], [0.42, -0.4], [1, 0]],
					"lunge": [[0, 0], [0.22, 0.25], [0.42, 0.9], [0.8, 0.45], [1, 0]]}
				_: return {       # overhead cleave
					"ar_x": [[0, 0.25], [0.28, 2.65], [0.48, 0.85], [0.75, 0.6], [1, 0.25]],
					"ar_z": [[0.28, 0.25], [0.48, 0.0]],
					"fr_x": [[0, 0.3], [0.28, 1.2], [0.48, 0.15], [1, 0.3]],
					"al_x": [[0, 0.05], [0.28, 2.2], [0.48, 0.9], [1, 0.05]],
					"al_z": [[0.28, -0.2], [0.48, -0.1], [1, 0]],
					"fl_x": [[0.28, 1.0], [0.48, 0.3], [1, 0.2]],
					"body_x": [[0.28, 0.3], [0.48, -0.5], [0.8, -0.2], [1, 0]],
					"lunge": [[0.28, 0.3], [0.48, 1.0], [0.85, 0.6], [1, 0]],
					"crouch": [[0.48, 0.25], [1, 0]]}
		"thrust":
			return {
				"ar_x": [[0, 0.3], [0.3, 0.55], [0.5, 1.55], [0.75, 1.45], [1, 0.3]],
				"ar_z": [[0.3, 0.3], [0.5, -0.05], [1, 0.1]],
				"fr_x": [[0, 0.3], [0.3, 1.9], [0.5, 0.12], [0.75, 0.15], [1, 0.3]],
				"al_x": [[0, 0.05], [0.3, 0.9], [0.5, 1.4], [0.75, 1.3], [1, 0.05]],
				"al_z": [[0.3, -0.25], [0.5, -0.1], [1, 0]],
				"fl_x": [[0.3, 1.2], [0.5, 0.4], [1, 0.2]],
				"body_y": [[0, 0], [0.3, -0.4], [0.5, 0.3], [0.8, 0.2], [1, 0]],
				"body_x": [[0.3, 0.15], [0.5, -0.3], [1, 0]],
				"lunge": [[0, 0], [0.3, 0.2], [0.5, 1.25], [0.8, 0.9], [1, 0]],
				"root_z": [[0.3, 0.0], [0.5, -0.16], [0.8, -0.1], [1, 0]]}
		"smash", "mine":
			var peak := 2.7 if name == "smash" else 2.55
			return {
				"ar_x": [[0, 0.3], [0.34, peak], [0.54, 0.7], [0.82, 0.5], [1, 0.3]],
				"ar_z": [[0.34, 0.15], [0.54, 0.0], [1, 0.1]],
				"fr_x": [[0, 0.3], [0.34, 0.9], [0.54, 0.15], [1, 0.3]],
				"al_x": [[0, 0.05], [0.34, peak * 0.95], [0.54, 0.75], [0.82, 0.5], [1, 0.05]],
				"al_z": [[0.34, -0.12], [0.54, -0.05], [1, 0]],
				"fl_x": [[0, 0.2], [0.34, 0.9], [0.54, 0.2], [1, 0.2]],
				"body_x": [[0.34, 0.32], [0.54, -0.55], [0.85, -0.2], [1, 0]],
				"body_y": [[0.34, -0.12], [0.54, 0.12], [1, 0]],
				"head_x": [[0.34, 0.1], [0.54, -0.25], [1, 0]],
				"lunge": [[0, 0], [0.34, 0.3], [0.54, 0.9], [0.85, 0.5], [1, 0]],
				"crouch": [[0.34, 0.0], [0.54, 0.3], [1, 0]]}
		"chop":
			return {
				"ar_x": [[0, 0.3], [0.34, 2.3], [0.54, 0.6], [0.8, 0.4], [1, 0.3]],
				"ar_z": [[0.34, 0.8], [0.54, -0.15], [1, 0.1]],
				"fr_x": [[0, 0.3], [0.34, 1.0], [0.54, 0.2], [1, 0.3]],
				"al_x": [[0, 0.05], [0.34, 1.8], [0.54, 0.7], [1, 0.05]],
				"al_z": [[0.34, -0.3], [0.54, -0.15], [1, 0]],
				"fl_x": [[0.34, 0.9], [0.54, 0.25], [1, 0.2]],
				"body_y": [[0, 0], [0.34, -0.5], [0.54, 0.55], [0.85, 0.2], [1, 0]],
				"body_z": [[0.34, -0.1], [0.54, 0.12], [1, 0]],
				"body_x": [[0.34, 0.15], [0.54, -0.45], [1, 0]],
				"lunge": [[0, 0], [0.34, 0.4], [0.54, 1.0], [0.85, 0.5], [1, 0]],
				"crouch": [[0.54, 0.25], [1, 0]]}
		"punch":
			if combo % 2 == 0:
				return {      # right cross
					"ar_x": [[0, 0.5], [0.2, 0.3], [0.42, 1.55], [0.7, 0.9], [1, 0.5]],
					"ar_z": [[0, 0.1], [0.2, 0.4], [0.42, -0.1], [1, 0.1]],
					"fr_x": [[0, 1.8], [0.2, 2.1], [0.42, 0.1], [0.7, 1.5], [1, 1.8]],
					"al_x": [[0, 0.6], [1, 0.6]], "al_z": [[0, -0.15], [1, -0.15]],
					"fl_x": [[0, 1.9], [1, 1.9]],
					"body_y": [[0, 0], [0.2, -0.3], [0.42, 0.55], [1, 0]],
					"lunge": [[0, 0.2], [0.42, 0.8], [1, 0.2]]}
			return {          # left jab
				"al_x": [[0, 0.6], [0.2, 0.4], [0.42, 1.5], [0.7, 0.9], [1, 0.6]],
				"al_z": [[0, -0.15], [0.42, 0.0], [1, -0.15]],
				"fl_x": [[0, 1.9], [0.2, 2.1], [0.42, 0.1], [0.7, 1.5], [1, 1.9]],
				"ar_x": [[0, 0.5], [1, 0.5]], "ar_z": [[0, 0.1], [1, 0.1]],
				"fr_x": [[0, 1.8], [1, 1.8]],
				"body_y": [[0, 0], [0.2, 0.2], [0.42, -0.3], [1, 0]],
				"lunge": [[0, 0.2], [0.42, 0.6], [1, 0.2]]}
		"bow":
			return {          # right arm holds the bow forward, left hand draws to the cheek, release snaps back
			"ar_x": [[0, 0.3], [0.22, 1.5], [0.83, 1.5], [0.9, 1.56], [1, 0.3]],
			"ar_z": [[0.22, 0.12], [1, 0.1]],
			"fr_x": [[0, 0.3], [0.22, 0.08], [1, 0.3]],
			"al_x": [[0, 0.05], [0.22, 1.25], [0.7, 1.0], [0.8, 1.0], [0.88, 0.85], [1, 0.05]],
			"al_z": [[0.22, -0.2], [0.7, -1.15], [0.8, -1.15], [0.88, -1.5], [1, 0]],
			"fl_x": [[0, 0.2], [0.22, 0.45], [0.7, 2.15], [0.8, 2.15], [0.88, 1.4], [1, 0.2]],
			"body_y": [[0, 0], [0.22, 0.55], [0.88, 0.55], [1, 0]],
			"body_x": [[0.7, 0.04], [0.88, 0.1], [1, 0]],
			"head_y": [[0, 0], [0.22, -0.55], [0.88, -0.55], [1, 0]],
			"lunge": [[0, 0], [0.22, 0.35], [0.88, 0.35], [1, 0]],
			"crouch": [[0.22, 0.06], [0.88, 0.06], [1, 0]]}
		"shoot":
			return {
			"ar_x": [[0, 0.3], [0.25, 1.45], [0.32, 1.6], [0.5, 1.45], [1, 0.3]],
			"ar_z": [[0.25, -0.1], [1, 0.1]],
			"fr_x": [[0, 0.3], [0.25, 0.5], [0.32, 0.7], [0.5, 0.5], [1, 0.3]],
			"al_x": [[0, 0.05], [0.25, 1.35], [0.32, 1.45], [0.5, 1.35], [1, 0.05]],
			"al_z": [[0.25, -0.1], [1, 0]],
			"fl_x": [[0, 0.2], [0.25, 0.9], [1, 0.2]],
			"body_y": [[0, 0], [0.25, 0.25], [0.7, 0.25], [1, 0]],
			"body_x": [[0.25, -0.04], [0.32, 0.1], [0.55, 0.0], [1, 0]],
			"head_x": [[0.25, -0.1], [0.32, 0.1], [1, 0]],
			"lunge": [[0, 0], [0.25, 0.35], [0.7, 0.35], [1, 0]]}
		"fish_cast":
			return {
			"ar_x": [[0, 0.3], [0.32, 2.35], [0.5, 0.95], [0.7, 0.9], [1, 0.9]],
			"ar_z": [[0.32, 0.15], [1, 0.1]],
			"fr_x": [[0, 0.3], [0.32, 1.0], [0.5, 0.35], [0.7, 0.7], [1, 0.75]],
			"al_x": [[0, 0.05], [0.3, 0.6], [1, 0.6]],
			"al_z": [[0.3, -0.15], [1, -0.15]],
			"fl_x": [[0, 0.2], [0.3, 1.3], [1, 1.3]],
			"body_x": [[0.32, 0.25], [0.5, -0.28], [0.75, -0.05], [1, -0.05]],
			"head_x": [[0.5, -0.1], [1, -0.2]],
			"lunge": [[0.32, 0.1], [0.5, 0.4], [1, 0.15]]}
		"fish_catch":
			return {
			"ar_x": [[0, 0.95], [0.25, 2.0], [0.5, 1.4], [0.8, 1.3], [1, 0.4]],
			"ar_z": [[0.25, 0.2], [0.6, 0.35], [1, 0.1]],
			"fr_x": [[0, 0.75], [0.25, 1.4], [0.55, 1.9], [0.8, 1.9], [1, 0.4]],
			"al_x": [[0, 0.6], [0.5, 0.8], [1, 0.1]],
			"al_z": [[0, -0.15], [0.6, -0.4], [1, 0]],
			"fl_x": [[0, 1.3], [0.5, 1.5], [1, 0.3]],
			"body_x": [[0, -0.05], [0.25, 0.38], [0.55, 0.0], [1, 0]],
			"head_x": [[0, -0.2], [0.55, 0.0], [1, 0]],
			"lunge": [[0, 0.15], [0.25, 0.45], [1, 0]]}
		"sickle":
			return {
			"ar_x": [[0, 0.8], [0.2, 1.15], [0.5, 1.15], [1, 0.3]],
			"ar_z": [[0, 0.9], [0.5, -0.4], [1, 0.1]],
			"fr_x": [[0, 0.6], [0.5, 0.5], [1, 0.3]],
			"al_x": [[0, 0.9], [0.5, 1.1], [1, 0.05]],
			"al_z": [[0, -0.2], [0.5, -0.3], [1, 0]],
			"fl_x": [[0, 0.7], [0.5, 0.5], [1, 0.2]],
			"body_y": [[0, -0.45], [0.5, 0.5], [1, 0]],
			"body_x": [[0, -0.35], [0.5, -0.4], [1, 0]],
			"head_x": [[0, -0.25], [0.5, -0.3], [1, 0]],
			"crouch": [[0, 0.3], [0.5, 0.5], [1, 0]]}
		"hammer":
			return {
			"ar_x": [[0, 0.5], [0.3, 2.1], [0.46, 0.7], [0.62, 0.5], [1, 0.4]],
			"ar_z": [[0.3, 0.15], [1, 0.1]],
			"fr_x": [[0, 0.5], [0.3, 1.4], [0.46, 0.3], [1, 0.4]],
			"al_x": [[0, 0.5], [1, 0.5]], "al_z": [[0, -0.1], [1, -0.1]],
			"fl_x": [[0, 1.2], [1, 1.2]],
			"body_x": [[0.3, 0.1], [0.46, -0.32], [1, 0]],
			"head_x": [[0.46, -0.25], [1, 0]],
			"crouch": [[0, 0.25], [0.46, 0.3], [1, 0.1]]}
		"gather":
			return {
			"ar_x": [[0, 0.3], [0.3, 1.5], [0.5, 1.5], [0.8, 0.9], [1, 0.3]],
			"ar_z": [[0.3, 0.12], [1, 0.1]],
			"fr_x": [[0, 0.3], [0.3, 0.4], [0.5, 0.4], [0.8, 1.7], [1, 0.3]],
			"al_x": [[0.3, 0.7], [0.5, 0.7], [1, 0.05]],
			"al_z": [[0.3, -0.25], [1, 0]],
			"fl_x": [[0.3, 0.7], [1, 0.2]],
			"body_x": [[0.3, -0.55], [0.5, -0.5], [0.8, -0.1], [1, 0]],
			"head_x": [[0.3, -0.25], [0.5, -0.25], [0.8, 0.0], [1, 0]],
			"crouch": [[0, 0], [0.3, 0.9], [0.5, 0.9], [0.8, 0.2], [1, 0]]}
		"eat":
			return {
			"ar_x": [[0, 0.3], [0.2, 1.0], [0.8, 0.9], [1, 0.3]],
			"ar_z": [[0.2, 0.0], [1, 0.1]],
			"fr_x": [[0, 0.3], [0.2, 2.45], [0.8, 2.4], [1, 0.3]],
			"head_x": [[0.2, 0.18], [0.8, 0.12], [1, 0]]}
		"jump":
			return {          # crouch, spring up with the arms, tuck the knees in the air, absorb the landing
			"ar_x": [[0, 0.3], [0.12, -0.5], [0.3, 1.7], [0.6, 0.9], [0.82, -0.4], [1, 0.3]],
			"ar_z": [[0.3, 0.45], [0.6, 0.5], [1, 0.1]],
			"fr_x": [[0, 0.3], [0.3, 0.5], [0.6, 0.9], [1, 0.3]],
			"al_x": [[0, 0.05], [0.12, -0.5], [0.3, 1.7], [0.6, 0.9], [0.82, -0.4], [1, 0.05]],
			"al_z": [[0.3, -0.45], [0.6, -0.5], [1, 0]],
			"fl_x": [[0, 0.2], [0.3, 0.5], [0.6, 0.9], [1, 0.2]],
			"body_x": [[0.12, -0.25], [0.3, 0.08], [0.6, -0.1], [0.82, -0.3], [1, 0]],
			"head_x": [[0.12, -0.1], [0.3, 0.1], [0.82, -0.12], [1, 0]],
			"crouch": [[0, 0], [0.12, 0.55], [0.3, 0.0], [0.5, 0.0], [0.78, 0.0], [0.88, 0.65], [1, 0]],
			"lunge": [[0.3, 0.0], [0.5, 0.5], [0.78, 0.2], [1, 0]],
			"air": [[0, 0], [0.26, 0], [0.34, 1], [0.7, 1], [0.78, 0], [1, 0]]}
		"cast":
			return {
			"ar_x": [[0, 0.3], [0.3, 1.9], [0.65, 1.9], [0.78, 1.45], [1, 0.3]],
			"ar_z": [[0.3, 0.55], [0.65, 0.6], [0.78, 0.1], [1, 0.1]],
			"fr_x": [[0, 0.3], [0.3, 0.35], [0.78, 0.1], [1, 0.3]],
			"al_x": [[0, 0.05], [0.3, 1.9], [0.65, 1.9], [0.78, 1.45], [1, 0.05]],
			"al_z": [[0.3, -0.55], [0.65, -0.6], [0.78, -0.1], [1, 0]],
			"fl_x": [[0, 0.2], [0.3, 0.35], [0.78, 0.1], [1, 0.2]],
			"body_x": [[0.3, 0.12], [0.65, 0.14], [0.78, -0.2], [1, 0]],
			"head_x": [[0.3, 0.2], [0.65, 0.2], [0.78, -0.1], [1, 0]],
			"crouch": [[0.3, 0.1], [0.65, 0.1], [1, 0]]}
	return {}

## Loop states (fishing): `clock` is the driver's running time.
static func _loop_channels(name: String, clock: float) -> Dictionary:
	var out := {}
	if name == "fish_wait":
		var twitch := pow(maxf(0.0, sin(clock * 1.7)), 12.0)             # an occasional nibble on the line
		out = {"ar_x": 0.9 + 0.012 * sin(clock * 1.3) + 0.14 * twitch, "ar_z": 0.1, "fr_x": 0.75 - 0.1 * twitch,
			"al_x": 0.6, "al_z": -0.15, "fl_x": 1.3, "body_x": -0.05, "head_x": -0.2 + 0.02 * sin(clock * 0.8),
			"head_y": 0.04 * sin(clock * 0.45), "lunge": 0.15}
	elif name == "swim":     # front crawl: arms windmill, legs flutter, body flat on the surface
		var w := clock * 4.2
		out = {"ar_x": w, "al_x": w + PI, "ar_z": 0.12, "al_z": -0.12, "fr_x": 0.25, "fl_x": 0.25,
			"body_x": -1.15, "head_x": 0.95 + 0.06 * sin(w * 0.5), "body_y": 0.2 * sin(w * 0.5),
			"lhip": -1.15 + 0.3 * sin(w * 3.0), "rhip": -1.15 - 0.3 * sin(w * 3.0), "lknee": 0.25, "rknee": 0.25,
			"root_y": -0.5}
	elif name == "sit":      # on the ground, legs out in front, hands resting on the thighs, slow breathing
		var br := sin(clock * 1.6)
		out = {"ar_x": 0.75, "al_x": 0.75, "ar_z": 0.12, "al_z": -0.12, "fr_x": 0.8, "fl_x": 0.8,
			"body_x": -0.04 - 0.012 * br, "head_x": 0.02 * br, "head_y": 0.12 * sin(clock * 0.4),
			"lhip": 1.5, "rhip": 1.45, "lknee": 0.3, "rknee": 0.4, "ground": 1.0}
	elif name == "sleep":    # dozing sitting up: slumped forward, head dropped, deep slow breathing
		var sb := sin(clock * 1.0)
		out = {"ar_x": 0.9, "al_x": 0.9, "ar_z": 0.1, "al_z": -0.1, "fr_x": 1.2, "fl_x": 1.2,
			"body_x": -0.42 - 0.02 * sb, "head_x": -0.7 - 0.03 * sb, "head_y": 0.15,
			"lhip": 1.5, "rhip": 1.45, "lknee": 0.3, "rknee": 0.4, "ground": 1.0}
	else:   # fish_reel: the left hand cranks, the rod bends and the body leans back with each pull
		var w := clock * 7.0
		var pull := 0.5 + 0.5 * sin(w * 0.5)
		out = {"ar_x": 1.05 + 0.06 * pull, "ar_z": 0.1, "fr_x": 0.9, "al_x": 0.8, "al_z": -0.2,
			"fl_x": 1.35 + 0.4 * sin(w), "al_y": 0.25 * cos(w), "body_x": 0.02 + 0.1 * pull, "head_x": -0.15, "lunge": 0.3}
	return out

## Apply a move to the driver at normalised time t (0..1; loops ignore t and use clock).
static func apply(d, name: String, t: float, combo: int, clock: float, amp: float = 1.0) -> void:
	var c := {}
	if name in LOOPS:
		var lc := _loop_channels(name, clock)
		for k in lc: c[k] = lc[k]
	else:
		var ch := _channels(name, combo)
		for k in ch: c[k] = ev(t, ch[k])
	var g := func(k: String, def: float = 0.0) -> float: return float(c.get(k, def))
	var body_y: float = g.call("body_y") * amp
	d._add("arm_r", Vector3(g.call("ar_x"), g.call("ar_y"), g.call("ar_z")))
	d._add("fore_r", Vector3(g.call("fr_x", 0.3), 0, 0))
	d._add("arm_l", Vector3(g.call("al_x"), g.call("al_y"), g.call("al_z")))
	d._add("fore_l", Vector3(g.call("fl_x", 0.2), 0, 0))
	d._pose_core(g.call("hips_y") * amp, 0.0, body_y, g.call("body_z"), g.call("body_x"))
	d._add("head", Vector3(g.call("head_x"), g.call("head_y") - body_y * 0.7, 0))
	var lunge: float = g.call("lunge") * amp
	var crouch: float = g.call("crouch") * amp
	# Front foot (left) steps forward and takes the load, the back foot pushes; crouch bends both knees.
	if c.has("lhip") or c.has("rhip"):
		# Explicit legs (climb, swim, sit, cheer, dance): hip/knee per side; the root either follows `root_y` or is
		# dropped until the longest leg reaches the floor (`ground`, used when sitting).
		var ra: float = d._set_leg(0, g.call("lhip"), g.call("lknee"))
		var rb: float = d._set_leg(1, g.call("rhip"), g.call("rknee"))
		if g.call("ground") > 0.5:
			d._root_target.y += maxf(maxf(ra, rb) - (d._thigh + d._shin), -1.2)
		else:
			d._root_target.y += g.call("root_y")
		d._add("hair", Vector3(-0.1, 0, 0))
		return
	var air: float = g.call("air")
	if air > 0.01:
		# Off the ground: the legs tuck (front knee up, back leg trailing) and the root is not pinned to the floor.
		d._set_leg(0, 0.2 + 0.7 * air * lunge * 2.0, 0.5 + 0.9 * air)
		d._set_leg(1, -0.1 * air, 0.4 + 0.7 * air)
		d._add("hair", Vector3(-0.12 * air, 0, 0))
		d._root_target = Vector3.ZERO
		return
	var r_a: float = d._set_leg(0, 0.4 * lunge + 0.5 * crouch, 0.45 * lunge + 1.0 * crouch)
	var r_b: float = d._set_leg(1, -0.26 * lunge + 0.5 * crouch, 0.2 * lunge + 1.0 * crouch)
	d._ground_root(r_a, r_b)
	d._root_target.z += g.call("root_z")
	d._add("hair", Vector3(-0.08 - 0.1 * absf(body_y), 0, 0))

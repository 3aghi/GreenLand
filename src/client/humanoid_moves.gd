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
	"jump": 0.75,
}
const LOOPS := ["fish_wait", "fish_reel"]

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

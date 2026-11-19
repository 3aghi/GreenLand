# STATUS: PARTIAL
## Quill code: compiles, not yet wired into the game.
# STATUS: QUILL EXPANSION
# SPEC: Central action timing and semantic phase profiles for procedural and imported animations.
# The library contains no gameplay authority; it only standardises visual timing and events.
class_name AnimationActionProfiles
extends RefCounted

const DEFAULT_PHASES := {"start": 0.18, "action": 0.34, "impact": 0.58, "finish": 0.82, "recover": 1.0}

const ACTIONS := {
	"attack": {"duration": 0.52, "style": "melee", "trail": true, "camera": "attack", "phases": DEFAULT_PHASES},
	"chop": {"duration": 0.50, "style": "heavy", "trail": true, "camera": "attack", "phases": DEFAULT_PHASES},
	"mine": {"duration": 0.48, "style": "heavy", "trail": true, "camera": "attack", "phases": DEFAULT_PHASES},
	"cast": {"duration": 0.70, "style": "magic", "trail": true, "camera": "attack", "phases": {"start": 0.18, "action": 0.4, "impact": 0.72, "finish": 0.9, "recover": 1.0}},
	"throw": {"duration": 0.58, "style": "ranged", "trail": true, "camera": "attack", "phases": DEFAULT_PHASES},
	"bow_draw": {"duration": 0.56, "style": "bow", "trail": false, "camera": "", "phases": DEFAULT_PHASES},
	"jump": {"duration": 0.66, "style": "movement", "trail": false, "camera": "jump", "phases": {"start": 0.12, "action": 0.35, "impact": 0.78, "recover": 0.92, "finish": 1.0}},
	"land": {"duration": 0.38, "style": "movement", "trail": false, "camera": "land", "phases": DEFAULT_PHASES},
	"dodge": {"duration": 0.42, "style": "movement", "trail": false, "camera": "step", "phases": DEFAULT_PHASES},
	"roll": {"duration": 0.72, "style": "movement", "trail": false, "camera": "land", "phases": DEFAULT_PHASES},
	"block": {"duration": 0.38, "style": "defense", "trail": false, "camera": "", "phases": DEFAULT_PHASES},
	"parry": {"duration": 0.48, "style": "defense", "trail": false, "camera": "impact", "phases": DEFAULT_PHASES},
	"stagger": {"duration": 0.36, "style": "hurt", "trail": false, "camera": "hurt", "phases": DEFAULT_PHASES},
	"mount": {"duration": 0.72, "style": "movement", "trail": false, "camera": "", "phases": DEFAULT_PHASES},
	"dismount": {"duration": 0.62, "style": "movement", "trail": false, "camera": "", "phases": DEFAULT_PHASES},
	"gather": {"duration": 0.42, "style": "tool", "trail": false, "camera": "", "phases": DEFAULT_PHASES},
	"interact": {"duration": 0.42, "style": "social", "trail": false, "camera": "", "phases": DEFAULT_PHASES},
	"craft": {"duration": 1.05, "style": "tool", "trail": false, "camera": "", "phases": DEFAULT_PHASES},
	"pet": {"duration": 0.68, "style": "social", "trail": false, "camera": "", "phases": DEFAULT_PHASES},
	"eat": {"duration": 0.92, "style": "social", "trail": false, "camera": "", "phases": DEFAULT_PHASES},
	"drink": {"duration": 0.82, "style": "social", "trail": false, "camera": "", "phases": DEFAULT_PHASES},
	"fish": {"duration": 0.78, "style": "tool", "trail": false, "camera": "", "phases": DEFAULT_PHASES},
	"wave": {"duration": 1.25, "style": "emote", "trail": false, "camera": "", "phases": DEFAULT_PHASES},
	"cheer": {"duration": 1.15, "style": "emote", "trail": false, "camera": "", "phases": DEFAULT_PHASES},
	"dance": {"duration": 1.2, "style": "emote", "trail": false, "camera": "", "phases": DEFAULT_PHASES},
	"salute": {"duration": 0.86, "style": "emote", "trail": false, "camera": "", "phases": DEFAULT_PHASES},
	"sit": {"duration": 0.48, "style": "emote", "trail": false, "camera": "", "phases": DEFAULT_PHASES},
	"clap": {"duration": 0.9, "style": "emote", "trail": false, "camera": "", "phases": DEFAULT_PHASES},
	"laugh": {"duration": 1.15, "style": "emote", "trail": false, "camera": "", "phases": DEFAULT_PHASES},
	"cry": {"duration": 1.1, "style": "emote", "trail": false, "camera": "", "phases": DEFAULT_PHASES},
	"kneel": {"duration": 0.72, "style": "emote", "trail": false, "camera": "", "phases": DEFAULT_PHASES},
	"pray": {"duration": 1.0, "style": "emote", "trail": false, "camera": "", "phases": DEFAULT_PHASES},
	"push": {"duration": 0.72, "style": "utility", "trail": false, "camera": "", "phases": DEFAULT_PHASES},
	"pull": {"duration": 0.72, "style": "utility", "trail": false, "camera": "", "phases": DEFAULT_PHASES},
	"dig": {"duration": 0.58, "style": "tool", "trail": false, "camera": "", "phases": DEFAULT_PHASES},
	"point": {"duration": 0.68, "style": "emote", "trail": false, "camera": "", "phases": DEFAULT_PHASES},
	"carry": {"duration": 0.62, "style": "utility", "trail": false, "camera": "", "phases": DEFAULT_PHASES},
	"climb": {"duration": 0.64, "style": "movement", "trail": false, "camera": "", "phases": DEFAULT_PHASES},
	"hurt": {"duration": 0.32, "style": "hurt", "trail": false, "camera": "hurt", "phases": DEFAULT_PHASES},
}

const ALIASES := {
	"swing": "attack", "strike": "attack", "hit": "attack", "slash": "attack",
	"hello": "wave", "wave_hello": "wave", "celebrate": "cheer", "applause": "clap",
	"laughing": "laugh", "praying": "pray", "digging": "dig", "point_at": "point",
	"roll_dodge": "roll", "evade": "dodge", "guard": "block", "defend": "block",
	"drink_potion": "drink", "eat_food": "eat", "mount_up": "mount", "get_off": "dismount",
}

static func resolve(action: String) -> String:
	var key := action.to_lower()
	return str(ALIASES.get(key, key))

static func get_profile(action: String) -> Dictionary:
	var key := resolve(action)
	return (ACTIONS.get(key, {"duration": 0.55, "style": "generic", "trail": false, "camera": "", "phases": DEFAULT_PHASES}) as Dictionary).duplicate(true)

static func duration(action: String, fallback: float = 0.55) -> float:
	return maxf(0.05, float(get_profile(action).get("duration", fallback)))

static func style_for(action: String) -> String:
	return str(get_profile(action).get("style", "generic"))

static func trail_enabled(action: String) -> bool:
	return bool(get_profile(action).get("trail", false))

static func camera_feedback(action: String) -> String:
	return str(get_profile(action).get("camera", ""))

static func phase_for(action: String, progress: float) -> String:
	var phases: Dictionary = get_profile(action).get("phases", DEFAULT_PHASES)
	var p := clampf(progress, 0.0, 1.0)
	if p < float(phases.get("start", 0.12)): return "start"
	if p < float(phases.get("action", 0.32)): return "action"
	if p < float(phases.get("impact", 0.58)): return "impact"
	if p < float(phases.get("finish", 0.84)): return "finish"
	return "recover"

static func weapon_style(item_kind: String) -> String:
	match item_kind.to_lower():
		"axe", "pickaxe", "hammer", "mace": return "heavy"
		"bow", "crossbow": return "bow"
		"spear", "lance": return "spear"
		"staff", "wand", "orb": return "magic"
		"dagger", "dual": return "dual"
		"sword": return "melee"
		_: return "melee"

static func is_emote(action: String) -> bool:
	return style_for(action) == "emote"

static func is_combat(action: String) -> bool:
	return style_for(action) in ["melee", "heavy", "magic", "bow", "spear", "dual", "defense"]

static func label_for(action: String) -> String:
	return resolve(action).replace("_", " ").capitalize()

static func action_ids() -> Array[String]:
	var result: Array[String] = []
	for key in ACTIONS: result.append(str(key))
	result.sort()
	return result

static func validate_profiles() -> Array[String]:
	var errors: Array[String] = []
	for key in ACTIONS:
		var profile: Dictionary = ACTIONS[key]
		if float(profile.get("duration", 0.0)) <= 0.0: errors.append("%s: invalid duration" % key)
		var phases: Dictionary = profile.get("phases", {})
		var previous := 0.0
		for phase in ["start", "action", "impact", "finish", "recover"]:
			var value := float(phases.get(phase, -1.0))
			if value < previous or value < 0.0 or value > 1.0:
				errors.append("%s: invalid %s phase" % [key, phase])
			previous = value
	return errors

static func summary() -> Dictionary:
	var styles: Dictionary = {}
	var trails := 0
	for key in ACTIONS:
		var style := str((ACTIONS[key] as Dictionary).get("style", "generic"))
		styles[style] = int(styles.get(style, 0)) + 1
		if bool((ACTIONS[key] as Dictionary).get("trail", false)): trails += 1
	return {"actions": ACTIONS.size(), "styles": styles, "trail_actions": trails, "validation_errors": validate_profiles()}

# STATUS: PARTIAL
## Quill code: compiles, not yet wired into the game.
# STATUS: QUILL EXPANSION
# SPEC: Data-driven motion tuning for the current creature catalogue.
# Profiles alter only presentation cadence and spring response, never creature stats or server movement.
class_name CreatureMotionProfiles
extends RefCounted

const DEFAULT_PROFILE := {
	"archetype": "quadruped",
	"travel_mode": "ground",
	"gait": "auto",
	"gait_multiplier": 1.0,
	"stride_scale": 1.0,
	"body_bob": 1.0,
	"head_bob": 1.0,
	"tail_sway": 1.0,
	"wing_rate": 1.0,
	"secondary_strength": 1.0,
	"swim_depth": 0.25,
	"animation_speed": 1.0,
}

const PROFILES := {
	"woolpuff": {"archetype": "quadruped", "gait": "trot", "gait_multiplier": 0.78, "stride_scale": 0.82, "body_bob": 0.72, "head_bob": 0.65, "tail_sway": 0.55, "secondary_strength": 1.15},
	"sheep": {"archetype": "quadruped", "gait": "trot", "gait_multiplier": 0.82, "stride_scale": 0.86, "body_bob": 0.72, "head_bob": 0.7, "tail_sway": 0.5, "secondary_strength": 1.2},
	"tusk_boar": {"archetype": "quadruped", "gait": "gallop", "gait_multiplier": 1.08, "stride_scale": 1.12, "body_bob": 1.25, "head_bob": 0.75, "tail_sway": 0.85, "secondary_strength": 0.9},
	"gl_forest_boar": {"archetype": "quadruped", "gait": "gallop", "gait_multiplier": 1.05, "stride_scale": 1.08, "body_bob": 1.18, "head_bob": 0.8, "tail_sway": 0.8},
	"boar": {"archetype": "quadruped", "gait": "gallop", "gait_multiplier": 1.05, "stride_scale": 1.08, "body_bob": 1.15, "head_bob": 0.8, "tail_sway": 0.8},
	"shadow_wolf": {"archetype": "quadruped", "gait": "gallop", "gait_multiplier": 1.22, "stride_scale": 1.16, "body_bob": 1.0, "head_bob": 0.85, "tail_sway": 1.25, "secondary_strength": 1.2},
	"grey_wolf": {"archetype": "quadruped", "gait": "gallop", "gait_multiplier": 1.16, "stride_scale": 1.12, "body_bob": 0.95, "head_bob": 0.85, "tail_sway": 1.2, "secondary_strength": 1.2},
	"wolf": {"archetype": "quadruped", "gait": "gallop", "gait_multiplier": 1.15, "stride_scale": 1.1, "body_bob": 0.95, "head_bob": 0.85, "tail_sway": 1.15},
	"sky_stag": {"archetype": "quadruped", "gait": "gallop", "gait_multiplier": 1.12, "stride_scale": 1.18, "body_bob": 1.05, "head_bob": 0.75, "tail_sway": 0.9, "secondary_strength": 1.3},
	"gl_deer": {"archetype": "quadruped", "gait": "gallop", "gait_multiplier": 1.12, "stride_scale": 1.16, "body_bob": 1.0, "head_bob": 0.72, "tail_sway": 0.95},
	"gl_moose": {"archetype": "quadruped", "gait": "gallop", "gait_multiplier": 0.96, "stride_scale": 1.1, "body_bob": 1.25, "head_bob": 0.6, "tail_sway": 0.7},
	"brown_horse": {"archetype": "quadruped", "gait": "gallop", "gait_multiplier": 1.18, "stride_scale": 1.2, "body_bob": 1.2, "head_bob": 0.9, "tail_sway": 1.2, "secondary_strength": 1.25},
	"white_horse": {"archetype": "quadruped", "gait": "gallop", "gait_multiplier": 1.2, "stride_scale": 1.22, "body_bob": 1.15, "head_bob": 0.85, "tail_sway": 1.25, "secondary_strength": 1.3},
	"horse": {"archetype": "quadruped", "gait": "gallop", "gait_multiplier": 1.18, "stride_scale": 1.2, "body_bob": 1.15, "head_bob": 0.85, "tail_sway": 1.2},
	"bull": {"archetype": "quadruped", "gait": "gallop", "gait_multiplier": 0.92, "stride_scale": 1.05, "body_bob": 1.3, "head_bob": 0.6, "tail_sway": 0.7},
	"cow": {"archetype": "quadruped", "gait": "trot", "gait_multiplier": 0.78, "stride_scale": 0.9, "body_bob": 0.8, "head_bob": 0.65, "tail_sway": 0.75},
	"pig": {"archetype": "quadruped", "gait": "trot", "gait_multiplier": 0.86, "stride_scale": 0.84, "body_bob": 1.05, "head_bob": 0.8, "tail_sway": 1.3},
	"gl_fox": {"archetype": "quadruped", "gait": "trot", "gait_multiplier": 1.12, "stride_scale": 0.95, "body_bob": 0.85, "head_bob": 0.95, "tail_sway": 1.5, "secondary_strength": 1.35},
	"rabbit": {"archetype": "quadruped", "gait": "trot", "gait_multiplier": 1.25, "stride_scale": 0.82, "body_bob": 1.5, "head_bob": 1.15, "tail_sway": 0.8},
	"gl_goat": {"archetype": "quadruped", "gait": "trot", "gait_multiplier": 0.92, "stride_scale": 0.9, "body_bob": 0.95, "head_bob": 0.8, "tail_sway": 0.7},
	"brown_bear": {"archetype": "quadruped", "gait": "trot", "gait_multiplier": 0.8, "stride_scale": 1.08, "body_bob": 1.35, "head_bob": 0.7, "tail_sway": 0.45},
	"frost_lynx": {"archetype": "quadruped", "gait": "gallop", "gait_multiplier": 1.12, "stride_scale": 1.05, "body_bob": 0.95, "head_bob": 1.05, "tail_sway": 1.25, "secondary_strength": 1.2},
	"chicken": {"archetype": "avian", "gait": "trot", "gait_multiplier": 0.88, "stride_scale": 0.72, "body_bob": 1.3, "head_bob": 1.45, "wing_rate": 1.8, "secondary_strength": 1.1},
	"gl_owl": {"archetype": "avian", "gait": "walk", "gait_multiplier": 0.65, "stride_scale": 0.8, "body_bob": 0.55, "head_bob": 1.2, "wing_rate": 0.65, "travel_mode": "glide", "secondary_strength": 1.4},
	"gl_swan": {"archetype": "avian", "gait": "walk", "gait_multiplier": 0.72, "stride_scale": 0.86, "body_bob": 0.5, "head_bob": 0.9, "wing_rate": 0.8, "travel_mode": "glide", "secondary_strength": 1.3},
	"cinder_hawk": {"archetype": "avian", "gait": "gallop", "gait_multiplier": 1.2, "stride_scale": 1.0, "body_bob": 0.6, "head_bob": 0.8, "wing_rate": 1.9, "travel_mode": "glide", "secondary_strength": 1.2},
	"clownfish": {"archetype": "aquatic", "gait": "auto", "stride_scale": 1.3, "body_bob": 0.3, "head_bob": 0.25, "tail_sway": 1.9, "wing_rate": 1.0, "travel_mode": "swim", "swim_depth": 0.6, "secondary_strength": 1.2},
	"blue_tang": {"archetype": "aquatic", "gait": "auto", "stride_scale": 1.2, "body_bob": 0.3, "head_bob": 0.25, "tail_sway": 1.8, "wing_rate": 1.0, "travel_mode": "swim", "swim_depth": 0.6, "secondary_strength": 1.2},
	"butterfly_fish": {"archetype": "aquatic", "gait": "auto", "stride_scale": 1.25, "body_bob": 0.3, "head_bob": 0.25, "tail_sway": 1.7, "wing_rate": 1.0, "travel_mode": "swim", "swim_depth": 0.6, "secondary_strength": 1.2},
	"reef_ray": {"archetype": "aquatic", "gait": "auto", "stride_scale": 1.1, "body_bob": 0.45, "head_bob": 0.4, "tail_sway": 1.65, "wing_rate": 1.35, "travel_mode": "swim", "swim_depth": 0.8, "secondary_strength": 1.45},
	"gl_turtle": {"archetype": "quadruped", "gait": "walk", "gait_multiplier": 0.6, "stride_scale": 0.68, "body_bob": 0.35, "head_bob": 0.5, "tail_sway": 0.25},
	"mossback_turtle": {"archetype": "aquatic", "gait": "walk", "gait_multiplier": 0.62, "stride_scale": 0.7, "body_bob": 0.4, "head_bob": 0.55, "tail_sway": 0.35, "travel_mode": "swim", "swim_depth": 0.45, "secondary_strength": 1.2},
	"night_slime": {"archetype": "slime", "gait": "auto", "stride_scale": 0.72, "body_bob": 1.6, "head_bob": 0.0, "tail_sway": 0.0, "travel_mode": "hover", "secondary_strength": 0.3},
	"rock_golem": {"archetype": "golem", "gait": "walk", "gait_multiplier": 0.58, "stride_scale": 1.15, "body_bob": 0.45, "head_bob": 0.4, "tail_sway": 0.0, "secondary_strength": 0.55},
	"gl_crystal_golem": {"archetype": "golem", "gait": "walk", "gait_multiplier": 0.64, "stride_scale": 1.18, "body_bob": 0.4, "head_bob": 0.35, "tail_sway": 0.0, "secondary_strength": 0.6},
	"ancient_golem": {"archetype": "golem", "gait": "walk", "gait_multiplier": 0.52, "stride_scale": 1.25, "body_bob": 0.32, "head_bob": 0.3, "tail_sway": 0.0, "secondary_strength": 0.5},
	"imp": {"archetype": "biped", "gait": "run", "gait_multiplier": 1.2, "stride_scale": 0.86, "body_bob": 1.2, "head_bob": 1.1, "wing_rate": 1.7, "secondary_strength": 1.2},
	"hearth_valkyrie": {"archetype": "biped", "gait": "run", "gait_multiplier": 1.0, "stride_scale": 1.0, "body_bob": 0.85, "head_bob": 0.8, "tail_sway": 0.0, "secondary_strength": 0.7},
	"skeleton": {"archetype": "biped", "gait": "run", "gait_multiplier": 1.0, "stride_scale": 0.95, "body_bob": 0.85, "head_bob": 0.8, "tail_sway": 0.0, "secondary_strength": 0.6},
	"giant_scorpion": {"archetype": "quadruped", "gait": "gallop", "gait_multiplier": 0.9, "stride_scale": 0.95, "body_bob": 0.7, "head_bob": 0.5, "tail_sway": 1.6, "secondary_strength": 1.35},
	"pirate_skiff": {"archetype": "quadruped", "gait": "trot", "gait_multiplier": 0.5, "stride_scale": 0.3, "body_bob": 1.2, "head_bob": 0.6, "tail_sway": 0.2},
	"pirate_cutter": {"archetype": "quadruped", "gait": "trot", "gait_multiplier": 0.45, "stride_scale": 0.3, "body_bob": 1.0, "head_bob": 0.5, "tail_sway": 0.2},
	"chimera": {"archetype": "quadruped", "gait": "gallop", "gait_multiplier": 0.9, "stride_scale": 1.2, "body_bob": 0.8, "head_bob": 0.7, "tail_sway": 1.3},
	"juvenile_chimera": {"archetype": "quadruped", "gait": "gallop", "gait_multiplier": 1.1, "stride_scale": 1.0, "body_bob": 0.9, "head_bob": 0.8, "tail_sway": 1.3},
	"lava_hound": {"archetype": "quadruped", "gait": "gallop", "gait_multiplier": 1.2, "stride_scale": 1.1, "body_bob": 0.95, "head_bob": 0.85, "tail_sway": 1.15},
	"gl_scorpion": {"archetype": "quadruped", "gait": "gallop", "gait_multiplier": 0.92, "stride_scale": 0.92, "body_bob": 0.7, "head_bob": 0.5, "tail_sway": 1.6, "secondary_strength": 1.35},
	"ember_drake": {"archetype": "dragon", "gait": "gallop", "gait_multiplier": 1.08, "stride_scale": 1.1, "body_bob": 0.95, "head_bob": 0.85, "tail_sway": 1.45, "wing_rate": 1.5, "travel_mode": "glide", "secondary_strength": 1.25},
	"glacial_wyrm": {"archetype": "dragon", "gait": "gallop", "gait_multiplier": 1.0, "stride_scale": 1.15, "body_bob": 0.9, "head_bob": 0.8, "tail_sway": 1.55, "wing_rate": 1.3, "travel_mode": "glide", "secondary_strength": 1.3},
}

static func get_profile(creature_id: String, definition: Dictionary = {}) -> Dictionary:
	var profile := DEFAULT_PROFILE.duplicate(true)
	var key := creature_id.to_lower()
	if PROFILES.has(key):
		profile.merge(PROFILES[key], true)
	else:
		if bool(definition.get("underwater", false)):
			profile.merge({"archetype": "aquatic", "travel_mode": "swim", "gait": "auto", "tail_sway": 1.4}, true)
		elif bool(definition.get("can_fly", false)):
			profile.merge({"archetype": "avian", "travel_mode": "glide", "wing_rate": 1.4}, true)
		elif bool(definition.get("rideable", false)):
			profile.merge({"archetype": "quadruped", "gait": "gallop", "stride_scale": 1.12}, true)
		elif str(definition.get("behavior", "")) == "hostile":
			profile.merge({"gait": "run", "secondary_strength": 0.85}, true)
	if bool(definition.get("underwater", false)):
		profile["travel_mode"] = "swim"
	if bool(definition.get("can_fly", false)):
		profile["travel_mode"] = "glide"
	return profile

static func known_ids() -> Array[String]:
	var ids: Array[String] = []
	for key in PROFILES: ids.append(str(key))
	ids.sort()
	return ids

static func has_profile(creature_id: String) -> bool:
	return PROFILES.has(creature_id.to_lower())

static func archetype_for(creature_id: String, definition: Dictionary = {}) -> String:
	return str(get_profile(creature_id, definition).get("archetype", "quadruped"))

static func travel_mode_for(creature_id: String, definition: Dictionary = {}) -> String:
	return str(get_profile(creature_id, definition).get("travel_mode", "ground"))

static func summary() -> Dictionary:
	var counts: Dictionary = {}
	for key in PROFILES:
		var archetype := str((PROFILES[key] as Dictionary).get("archetype", "unknown"))
		counts[archetype] = int(counts.get(archetype, 0)) + 1
	return {"profiles": PROFILES.size(), "archetypes": counts}

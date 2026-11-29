# STATUS: PARTIAL
## Quill code: compiles, not yet wired into the game.
# STATUS: QUILL EXPANSION
# SPEC: Shared presentation profiles for the current building catalogue.
# This file only describes visual motion; building recipes, ownership and state stay authoritative elsewhere.
class_name StructureMotionProfiles
extends RefCounted

const PROFILES := {
	"campfire": {"effect": "fire", "speed": 5.0, "amplitude": 0.16, "light": "#FF9B54", "interactive": true},
	"hearth_cornerstone": {"effect": "fire", "speed": 4.2, "amplitude": 0.12, "light": "#FFB66D", "interactive": true},
	"furnace": {"effect": "furnace", "speed": 4.8, "amplitude": 0.14, "light": "#F18B52", "interactive": true},
	"workbench": {"effect": "workbench", "speed": 1.4, "amplitude": 0.22, "interactive": true},
	"anvil": {"effect": "forge", "speed": 2.0, "amplitude": 0.12, "interactive": true},
	"mill": {"effect": "windmill", "speed": 1.25, "amplitude": 1.0, "interactive": true},
	"garden": {"effect": "foliage", "speed": 0.7, "amplitude": 0.05},
	"crop_field": {"effect": "foliage", "speed": 0.8, "amplitude": 0.06},
	"well": {"effect": "well", "speed": 0.8, "amplitude": 0.2, "interactive": true},
	"storage_chest": {"effect": "chest", "speed": 1.0, "amplitude": 0.45, "interactive": true},
	"animal_pen": {"effect": "banner", "speed": 1.2, "amplitude": 0.16},
	"dock": {"effect": "dock", "speed": 0.7, "amplitude": 0.08},
	"boat_dock": {"effect": "dock", "speed": 0.7, "amplitude": 0.08},
	"aquarium": {"effect": "aquarium", "speed": 2.4, "amplitude": 0.16},
	"alchemy_table": {"effect": "alchemy", "speed": 1.6, "amplitude": 0.12, "interactive": true},
	"beacon": {"effect": "beacon", "speed": 0.5, "amplitude": 0.14, "light": "#A3E8FF", "interactive": true},
	"portal_shop": {"effect": "portal", "speed": 0.7, "amplitude": 0.2, "light": "#B8A0FF", "interactive": true},
	"map_portal": {"effect": "portal", "speed": 0.9, "amplitude": 0.24, "light": "#80E7D0", "interactive": true},
	"boss_altar": {"effect": "altar", "speed": 0.8, "amplitude": 0.18, "light": "#E48BFF", "interactive": true},
	"cave_mouth": {"effect": "dungeon", "speed": 1.2, "amplitude": 0.1, "light": "#8E86C8", "interactive": true},
	"dungeon_entrance": {"effect": "dungeon", "speed": 1.2, "amplitude": 0.1, "light": "#A58BE0", "interactive": true},
	"production_basket": {"effect": "basket", "speed": 0.6, "amplitude": 0.06, "interactive": true},
	"hut": {"effect": "lantern", "speed": 1.0, "amplitude": 0.04},
	"home_sign": {"effect": "none", "speed": 1.0, "amplitude": 0.0},
	"wood_door": {"effect": "door", "speed": 1.0, "amplitude": 0.8, "interactive": true},
	"door_wood": {"effect": "door", "speed": 1.0, "amplitude": 0.8, "interactive": true},
	"window_wood": {"effect": "none", "speed": 1.0, "amplitude": 0.0},
	"portal": {"effect": "portal", "speed": 0.7, "amplitude": 0.2, "light": "#A58BE0"},
}

static func get_profile(building_id: String) -> Dictionary:
	var key := building_id.to_lower()
	if PROFILES.has(key): return (PROFILES[key] as Dictionary).duplicate(true)
	return {"effect": "none", "speed": 1.0, "amplitude": 0.04, "interactive": false}

static func has_profile(building_id: String) -> bool:
	return PROFILES.has(building_id.to_lower())

static func all_ids() -> Array[String]:
	var ids: Array[String] = []
	for key in PROFILES: ids.append(str(key))
	ids.sort()
	return ids

static func interaction_supported(building_id: String) -> bool:
	return bool(get_profile(building_id).get("interactive", false))

static func effect_for(building_id: String) -> String:
	return str(get_profile(building_id).get("effect", "none"))

static func quality_budget(building_id: String, quality: String) -> int:
	var normalized := GraphicsQuality.normalise(quality)
	var effect := effect_for(building_id)
	if effect in ["none", "foliage"]: return 4 if normalized == "low" else 16
	if normalized == "low": return 4
	if normalized == "medium": return 12
	return 32

static func profile_summary() -> Dictionary:
	var counts: Dictionary = {}
	for key in PROFILES:
		var effect := str((PROFILES[key] as Dictionary).get("effect", "none"))
		counts[effect] = int(counts.get(effect, 0)) + 1
	return {"building_profiles": PROFILES.size(), "effect_families": counts}

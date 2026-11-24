# STATUS: EXPERIMENTAL
# PURPOSE: Fifty deterministic, code-driven GreenLand player identities.
class_name AiPopulationProfiles
extends RefCounted

const TRAIT_KEYS := [
	"intelligence", "accuracy", "perception", "memory", "learning", "adaptability",
	"creativity", "curiosity", "patience", "discipline", "courage", "caution",
	"aggression", "empathy", "sociability", "cooperation", "loyalty", "honesty",
	"generosity", "greed", "ambition", "competitiveness", "risk_tolerance",
	"resilience", "stamina_management", "negotiation", "market_awareness",
	"survival_instinct", "combat_skill", "gathering_skill", "crafting_skill",
	"exploration_skill", "teamwork", "resourcefulness", "attention",
	"stress_control", "confidence"
]

const FOCUS_BY_ROLE := {
	"woodcutter": ["wood", "plank", "stick"],
	"miner": ["copper_ore", "iron_ore", "stone"],
	"hunter": ["raw_meat", "hide", "fang"],
	"boss_raider": ["iron_ingot", "steel_ingot", "golem_core"],
	"trader": ["wood", "iron_ore", "copper_ingot"],
	"shopper": ["wood", "berry", "raw_meat"],
	"crafter": ["stone_axe", "stone_pickaxe", "bandage"],
	"farmer": ["wheat_seed", "carrot_seed", "potato_seed", "pumpkin_seed", "sunpetal_seed", "corn_seed", "soybean_seed"],
	"fisher": ["fishing_rod", "rope", "bread"],
	"builder": ["wood", "stone", "plank"],
	"explorer": ["weathered_map", "treasure_compass", "rope"],
	"social_helper": ["bread", "bandage", "wood"]
}

const DESIRED_BY_ROLE := {
	"woodcutter": ["stone_axe", "bandage"],
	"miner": ["stone_pickaxe", "iron_pickaxe", "health_potion"],
	"hunter": ["iron_sword", "health_potion", "bandage"],
	"boss_raider": ["health_potion", "iron_sword", "bandage"],
	"trader": ["fishing_rod", "repair_kit", "health_potion"],
	"shopper": ["bread", "health_potion", "stone_pickaxe"],
	"crafter": ["repair_kit", "health_potion", "torch"],
	"farmer": ["bread", "bandage", "health_potion"],
	"fisher": ["ornamental_bait", "repair_kit", "bread"],
	"builder": ["repair_kit", "torch", "bandage"],
	"explorer": ["bread", "bandage", "health_potion"],
	"social_helper": ["health_potion", "bread", "repair_kit"]
}


const QUIRKS := [
	"bargain_hunter", "wanderer", "homebody", "night_owl", "early_bird",
	"helpful", "collector", "risk_taker", "careful_planner", "social_butterfly",
	"independent", "patient_worker"
]

const ROLE_BIASES := {
	"woodcutter": {"gathering_skill": 24, "patience": 8, "discipline": 8, "resourcefulness": 8},
	"miner": {"gathering_skill": 25, "patience": 15, "caution": 8, "attention": 10},
	"hunter": {"combat_skill": 25, "accuracy": 15, "courage": 12, "perception": 10},
	"boss_raider": {"combat_skill": 30, "teamwork": 22, "courage": 15, "risk_tolerance": 12, "accuracy": 14},
	"trader": {"market_awareness": 30, "negotiation": 22, "patience": 12, "intelligence": 12, "greed": 8},
	"shopper": {"market_awareness": 22, "caution": 15, "patience": 10, "intelligence": 10},
	"crafter": {"crafting_skill": 30, "intelligence": 15, "patience": 12, "discipline": 12},
	"farmer": {"patience": 25, "gathering_skill": 10, "resilience": 12, "discipline": 12},
	"fisher": {"patience": 25, "perception": 15, "gathering_skill": 10, "stress_control": 8},
	"builder": {"creativity": 20, "crafting_skill": 18, "discipline": 15, "resourcefulness": 12},
	"explorer": {"curiosity": 25, "exploration_skill": 30, "courage": 10, "perception": 10},
	"social_helper": {"empathy": 25, "sociability": 25, "cooperation": 20, "teamwork": 15}
}

# id, display name, gender, profession. Every row gets its own saved 0..100 trait vector.
const ROWS := [
	["wood_01","Aria","female","woodcutter"],["wood_02","Kian","male","woodcutter"],["wood_03","Mina","female","woodcutter"],["wood_04","Rook","male","woodcutter"],["wood_05","Elara","female","woodcutter"],
	["mine_01","Dara","male","miner"],["mine_02","Sora","female","miner"],["mine_03","Taro","male","miner"],["mine_04","Yuki","female","miner"],["mine_05","Bram","male","miner"],
	["hunt_01","Freya","female","hunter"],["hunt_02","Ash","male","hunter"],["hunt_03","Nora","female","hunter"],["hunt_04","Finn","male","hunter"],["hunt_05","Iris","female","hunter"],
	["raid_01","Kael","male","boss_raider"],["raid_02","Vera","female","boss_raider"],["raid_03","Orin","male","boss_raider"],["raid_04","Juno","female","boss_raider"],
	["trade_01","Ezra","male","trader"],["trade_02","Lina","female","trader"],["trade_03","Marek","male","trader"],["trade_04","Selene","female","trader"],["trade_05","Theo","male","trader"],
	["shop_01","Mira","female","shopper"],["shop_02","Niko","male","shopper"],["shop_03","Luna","female","shopper"],["shop_04","Owen","male","shopper"],
	["craft_01","Rhea","female","crafter"],["craft_02","Dax","male","crafter"],["craft_03","Eli","male","crafter"],["craft_04","Talia","female","crafter"],["craft_05","Remy","male","crafter"],
	["farm_01","Pia","female","farmer"],["farm_02","Hugo","male","farmer"],["farm_03","Ayla","female","farmer"],["farm_04","Leon","male","farmer"],
	["fish_01","Nami","female","fisher"],["fish_02","Kai","male","fisher"],["fish_03","Coral","female","fisher"],
	["build_01","Galen","male","builder"],["build_02","Esme","female","builder"],["build_03","Ronan","male","builder"],
	["explore_01","Zara","female","explorer"],["explore_02","Silas","male","explorer"],["explore_03","Eira","female","explorer"],["explore_04","Jett","male","explorer"],
	["social_01","Noel","male","social_helper"],["social_02","Maya","female","social_helper"],["social_03","Rin","female","social_helper"]
]

static func count() -> int:
	return ROWS.size()

static func get_profile(index: int) -> Dictionary:
	if index < 0 or index >= ROWS.size():
		return {}
	var row: Array = ROWS[index]
	var role := str(row[3])
	return {
		"id": str(row[0]), "name": str(row[1]), "gender": str(row[2]), "role": role,
		"focus_items": (FOCUS_BY_ROLE.get(role, []) as Array).duplicate(),
		"desired_items": (DESIRED_BY_ROLE.get(role, []) as Array).duplicate(),
		"quirks": _quirks(index),
		"traits": make_traits(index, role)
	}

static func _quirks(index: int) -> Array:
	var result: Array = []
	var first := posmod(index, QUIRKS.size())
	var second := posmod(int(index / QUIRKS.size()) * 3 + posmod(index * 7, QUIRKS.size()), QUIRKS.size())
	if second == first: second = (second + 1) % QUIRKS.size()
	result.append(QUIRKS[first])
	result.append(QUIRKS[second])
	return result

static func make_traits(index: int, role: String) -> Dictionary:
	var result: Dictionary = {}
	var bias: Dictionary = ROLE_BIASES.get(role, {})
	var profile_id := str(ROWS[index][0])
	var social_base := posmod(("%s:social" % profile_id).hash(), 101)
	var discipline_base := posmod(("%s:discipline" % profile_id).hash(), 101)
	var openness_base := posmod(("%s:openness" % profile_id).hash(), 101)
	var stability_base := posmod(("%s:stability" % profile_id).hash(), 101)
	var risk_base := posmod(("%s:risk" % profile_id).hash(), 101)
	for i in TRAIT_KEYS.size():
		var key := str(TRAIT_KEYS[i])
		var raw := posmod(("%s:%s" % [profile_id, key]).hash(), 101)
		var cluster := raw
		if key in ["empathy", "sociability", "cooperation", "loyalty", "generosity", "teamwork"]:
			cluster = int((raw + social_base) / 2)
		elif key in ["patience", "discipline", "attention", "stamina_management", "resourcefulness"]:
			cluster = int((raw + discipline_base) / 2)
		elif key in ["creativity", "curiosity", "learning", "adaptability", "exploration_skill"]:
			cluster = int((raw + openness_base) / 2)
		elif key in ["resilience", "stress_control", "confidence", "survival_instinct"]:
			cluster = int((raw + stability_base) / 2)
		elif key in ["courage", "risk_tolerance", "aggression", "competitiveness"]:
			cluster = int((raw + risk_base) / 2)
		var minimum := 1 if key in ["intelligence", "accuracy"] else 0
		result[key] = clampi(cluster + int(bias.get(key, 0)), minimum, 100)
	return result

# STATUS: DONE
# PHASE: 2
# DEPENDS: sim/simulation.gd
# SPEC: Shared skill XP and level progression helper; each level needs XP_PER_LEVEL * current level XP.
# BALANCE 2026-11-20 (Cedar, from the first-session bot): was 100. With 100, crafting level 10 (iron ingots) took ~900 crafts;
# 25 puts it at ~200 crafts. Owner can retune this one constant.
class_name SkillSystem
extends SimSystem

const XP_PER_LEVEL := 25

static func add_xp(player: Dictionary, skill_id: String, amount: int) -> int:
	if amount <= 0 or skill_id.is_empty(): return int(player.get("skills", {}).get(skill_id, 1))
	var skills: Dictionary = player.get("skills", {})
	var xp_table: Dictionary = player.get("skill_xp", {})
	var level := maxi(1, int(skills.get(skill_id, 1)))
	var xp := int(xp_table.get(skill_id, 0)) + amount
	while xp >= level * XP_PER_LEVEL:
		xp -= level * XP_PER_LEVEL
		level += 1
	skills[skill_id] = level
	xp_table[skill_id] = xp
	player["skills"] = skills
	player["skill_xp"] = xp_table
	return level

# Rocks, ore clusters and decorations stop walking; underwater coral and small plants do not.
extends RefCounted

func run(t: TestCtx) -> void:
	for id in ["snow_boulder", "gl_copper_cluster", "gl_obsidian_cluster", "star_shard_node", "prism_geode_node", "rune_stone", "gl_ancient_tree", "iron_vein"]:
		t.check(SolidObstacles.node_radius(id) > 0.0, "%s blocks walking" % id)
	for id in ["coral_cluster", "berry_bush", "wheat_patch", "red_lily_patch"]:
		t.eq(SolidObstacles.node_radius(id), 0.0, "%s does not block" % id)
	for id in ["stone_fountain", "boss_altar", "flower_planter"]:
		t.check(float(SolidObstacles.STRUCTURE_RADIUS.get(id, 0.0)) > 0.0, "%s is solid" % id)

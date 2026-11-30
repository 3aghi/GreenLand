extends RefCounted
## The pickaxe/axe ladder: each tier is crafted at its own player level and mines the next rock up.
const LADDER := [["stone", 1, 1], ["iron", 2, 10], ["silver", 3, 20], ["gold", 4, 30], ["crystal", 5, 40], ["obsidian", 6, 50], ["mythril", 7, 60]]

func run(t: TestCtx) -> void:
	run_gear(t)
	var data := GameData.new()
	data.load_all()
	var prev_power := 0
	for row in LADDER:
		for kind in ["pickaxe", "axe"]:
			var id := "%s_%s" % [row[0], kind]
			var d: Dictionary = data.get_def("items", id)
			t.check(not d.is_empty(), "%s exists" % id)
			t.eq(int(d.get("tier", 0)), int(row[1]), "%s tier" % id)
			t.eq(str(d.get("tool", "")), kind, "%s tool kind" % id)
			var rec: Dictionary = data.get_def("recipes", id)
			t.check(not rec.is_empty(), "%s has a recipe" % id)
			t.check(int(rec.get("player_level", 1)) >= int(row[2]) or str(row[0]) == "stone", "%s needs player level %d" % [id, int(row[2])])
			t.check(str(Localization.tr_key("item." + id)) != "item." + id, "%s has a name" % id)
		var pw := int(data.get_def("items", "%s_pickaxe" % row[0]).get("power", 0))
		t.check(pw >= prev_power, "%s digs at least as fast as the tier below" % row[0])
		prev_power = pw
	# every ore tier must be minable by a tool the player can reach before it
	var ore := {"gl_silver_cluster": 2, "gold_vein": 3, "crystal_node": 4, "gl_obsidian_cluster": 5, "origin_core_node": 6}
	for nid in ore: t.eq(int(data.get_def("resource_nodes", nid).get("tool_tier", -1)), int(ore[nid]), "%s tier" % nid)

func run_gear(t: TestCtx) -> void:
	var data := GameData.new()
	data.load_all()
	# armour value and sword damage must rise with every rung; craft levels must not go down
	var rungs := ["copper", "iron", "steel", "silver", "gold", "crystal", "obsidian", "mythril"]
	for part in ["plate", "helm", "greaves", "sabatons"]:
		var prev_a := -1
		var prev_l := -1
		for m in rungs:
			var id := "%s_%s" % [m, part if not (m == "iron" and part == "helm") else "helmet"]
			if m == "copper" and part == "helm": id = "copper_helm"
			var d: Dictionary = data.get_def("items", id)
			if d.is_empty(): t.check(false, "%s missing" % id); continue
			t.check(int(d.get("armor", 0)) >= prev_a, "%s armour %d is not below the previous rung" % [id, int(d.get("armor", 0))])
			var lv := int(data.get_def("recipes", id).get("player_level", 0))
			t.check(lv >= prev_l, "%s craft level %d is not below the previous rung" % [id, lv])
			prev_a = int(d.get("armor", 0)); prev_l = lv
	var prev_d := 0
	for m in ["copper", "iron", "steel", "silver", "gold", "crystal", "obsidian", "mythril"]:
		var dmg := int(data.get_def("items", "%s_sword" % m).get("damage", 0))
		t.check(dmg > prev_d, "%s_sword damage %d beats the previous rung" % [m, dmg])
		prev_d = dmg

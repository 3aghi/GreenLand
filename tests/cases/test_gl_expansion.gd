extends RefCounted
## GreenLand 011 expansion data integrity checks.

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "GreenLand expansion data loads without errors")
	t.check(data.table("items").size() >= 160, "expanded item catalogue is present")
	t.check(data.table("recipes").has("gl_fish_stew"), "new cooking recipe is available")
	t.check(data.table("crops").has("gl_pumpkin_seed"), "new crop seed is available")
	t.check(data.table("creatures").has("gl_crystal_golem"), "new tameable boss creature is available")
	t.check(data.table("resource_nodes").has("gl_ancient_tree"), "new resource node is available")
	t.check(data.table("buildings").has("gl_greenhouse"), "greenhouse building is available")
	Localization.language = "fa"
	Localization._loaded_lang = ""
	t.eq(Localization.tr_key("item.gl_berry_pie"), "پای میوه‌های جنگلی", "new item has Persian localization")
	t.eq(Localization.tr_key("ui.inventory_weight"), "وزن کوله", "inventory weight label has Persian localization")

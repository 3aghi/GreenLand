extends RefCounted
## Module loading: data/modules/*.json, data/localization/modules, src/sim/modules/*.gd.

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "game data with modules loads without errors")
	t.check(data.has_def("items", "example_berry_jam"), "module item is merged into items table")
	Localization.language = "en"
	Localization._loaded_lang = ""
	t.eq(Localization.tr_key("item.example_berry_jam"), "Berry jam", "module localization string is merged")
	var sim := Simulation.new(data)
	t.check(sim._systems.size() > 32, "module system is auto-registered")

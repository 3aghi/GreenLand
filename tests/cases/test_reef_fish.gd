# STATUS: DONE
# PHASE: 9
# DEPENDS: data/creatures.json, data/biomes.json
# SPEC: The three prepared reef fish (clownfish, blue_tang, butterfly_fish) are registered, aquatic, lootable, localized, and live on the coral reef.
extends RefCounted

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "data loads")
	var reef: Dictionary = data.get_def("biomes", "coral_reef").get("creatures", {})
	for id in ["clownfish", "blue_tang", "butterfly_fish"]:
		var c := data.get_def("creatures", id)
		t.check(not c.is_empty(), id + " registered")
		t.check(bool(c.get("underwater", false)), id + " is underwater")
		t.check(reef.has(id), id + " spawns on the coral reef")
		t.check(not data.get_def("loot_tables", str(c.get("loot_table", ""))).is_empty(), id + " has loot")
		t.check(ResourceLoader.exists("res://assets/models/creatures/%s.glb" % id), id + " model present")
		t.check(Localization.tr_key("creature." + id) != "creature." + id, id + " has a name")

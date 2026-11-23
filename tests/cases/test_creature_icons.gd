# STATUS: DONE
# PHASE: 9
# DEPENDS: ui/creature_icons.gd, ui/pets_ui.gd
# SPEC: Every creature gets a silhouette family and its own tint; the pet list draws per-creature icons.
extends RefCounted

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "data loads")
	var known := ["quad", "horned", "wool", "tusk", "horse", "rabbit", "cat", "hound", "fish", "ray", "bird", "wyrm", "turtle", "humanoid", "slime", "scorpion", "chimera"]
	var seen := {}
	for id in data.table("creatures"):
		var fam := CreatureIcons.family(str(id))
		t.check(known.has(fam), "%s has a known family (%s)" % [id, fam])
		var sig: String = fam + (CreatureIcons.colours(str(id))[0] as Color).to_html()
		if not str(id).ends_with("_maiden"): seen[sig] = int(seen.get(sig, 0)) + 1
	t.check(seen.size() >= 40, "creature icons are varied (%d distinct looks)" % seen.size())
	t.check(FileAccess.get_file_as_string("res://src/ui/pets_ui.gd").contains('"creature:" + str(pet.get("type"'), "pet list uses per-creature icons")

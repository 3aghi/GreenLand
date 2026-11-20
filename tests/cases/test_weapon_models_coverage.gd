# STATUS: DONE
extends RefCounted
## Every held weapon / tool has a dedicated model except ammo, placed traps and pet gear (those are drawn elsewhere).

const EXEMPT := ["arrow", "iron_arrow", "frost_arrow", "ember_arrow", "storm_bolt", "explosive_arrow", "sniper_arrow", "hunter_trap", "snare", "collar", "petui_snare", "petui_collar", "crystal_lens"]

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "game data loads")
	var missing := []
	for id in data.tables["items"]:
		var def: Dictionary = data.tables["items"][id]
		if not (str(def.get("category", "")) in ["weapon", "tool"]) or str(id) in EXEMPT: continue
		if not WeaponModels.has_model(str(id), def): missing.append(id)
		else:
			var m := WeaponModels.make(str(id), def)
			t.check(m != null and m.get_child_count() >= 3, "%s model has parts" % id)
			if m != null: m.free()
	t.check(missing.is_empty(), "weapons/tools without a dedicated model: %s" % str(missing))

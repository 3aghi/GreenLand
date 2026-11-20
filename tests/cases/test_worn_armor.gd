# STATUS: DONE
extends RefCounted
## Worn armour is drawn on the avatar for every slot, both rigs (procedural male, imported female), and refreshes cleanly.

func _worn_count(parts: Dictionary) -> int:
	var root := parts.get("root") as Node
	var n := 0
	for c in root.find_children("Worn_*", "MeshInstance3D", true, false): n += 1
	return n

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "game data loads")
	var full := {"head": "iron_helmet", "chest": "iron_plate", "legs": "iron_greaves", "feet": "iron_sabatons", "hands": "mythril_gauntlets", "back": "shadow_cloak", "offhand": "reinforced_shield", "neck": "golden_amulet"}
	for g in ["male", "female"]:
		var av := PlaceholderFactory.make_player("w_" + g, g, "starter")
		var parts := PlaceholderFactory.parts_of(av)
		t.eq(_worn_count(parts), 0, "%s: nothing worn at first" % g)
		WornArmor.apply(parts, full, data)
		var n1 := _worn_count(parts)
		t.check(n1 > 12, "%s: a full set adds many pieces (%d)" % [g, n1])
		WornArmor.apply(parts, full, data)
		t.eq(_worn_count(parts), n1, "%s: re-applying does not stack pieces" % g)
		WornArmor.apply(parts, {"head": "leather_cap"}, data)
		t.check(_worn_count(parts) < n1 and _worn_count(parts) > 0, "%s: removing items removes their pieces" % g)
		WornArmor.apply(parts, {}, data)
		t.eq(_worn_count(parts), 0, "%s: unequipping everything clears it" % g)
		av.free()
	# every armour item in the game builds without errors
	var av2 := PlaceholderFactory.make_player("w_all", "male", "starter")
	var parts2 := PlaceholderFactory.parts_of(av2)
	var built := 0
	for id in data.tables["items"]:
		var def: Dictionary = data.tables["items"][id]
		if str(def.get("category", "")) != "armor": continue
		var slot := str(def.get("slot", ""))
		if not (slot in WornArmor.SLOTS):
			continue
		WornArmor.apply(parts2, {slot: str(id)}, data)
		t.check(_worn_count(parts2) > 0, "%s (%s) is drawn on the avatar" % [id, slot])
		built += 1
	t.check(built >= 40, "all armour pieces covered (%d)" % built)
	av2.free()

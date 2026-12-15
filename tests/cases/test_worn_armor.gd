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
		t.check(n1 > 8, "%s: a full set adds many pieces (%d)" % [g, n1])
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
	_run_visibility(t, data)

## Armour is drawn by default; the backpack toggle (CMD_SHOW_ARMOR) is host state, goes out as a public EVT_LOOK, and PlayerView honours it.
func _run_visibility(t: TestCtx, data: GameData) -> void:
	var sim := Simulation.new(data)
	sim.add_player("vain", "Vain")
	var player: Dictionary = sim.world.players["vain"]
	t.eq(bool(player.get("show_armor", false)), true, "armour is shown by default")
	player["inv"]["iron_plate"] = 1
	sim.submit("vain", {"type": Ids.CMD_EQUIP, "item_id": "iron_plate", "slot": "chest"})
	var looks: Array = []
	for ev in sim.drain_events():
		if str(ev.get("type", "")) == Ids.EVT_LOOK: looks.append(ev)
	t.check(not looks.is_empty(), "equipping emits a public look event (other players see equipment)")
	t.check(not looks.is_empty() and not looks[0].has("to") and bool(looks[0]["show_armor"]), "look event is public and says armour shown")
	var r := sim.submit("vain", {"type": Ids.CMD_SHOW_ARMOR, "value": false})
	t.check(bool(r.get("ok", false)) and not bool(player["show_armor"]), "hide-armour command clears the flag")
	r = sim.submit("vain", {"type": Ids.CMD_SHOW_ARMOR, "value": true})
	t.check(bool(r.get("ok", false)) and bool(player["show_armor"]), "show-armour command sets the flag")
	var seen := false
	for ev in sim.drain_events():
		if str(ev.get("type", "")) == Ids.EVT_LOOK and bool(ev.get("show_armor", false)) and str(ev["equip"].get("chest", "")) == "iron_plate": seen = true
	t.check(seen, "toggle broadcasts EVT_LOOK with the equipment")
	var pv := PlayerView.new()
	pv.setup("vain", "Vain", "male", "starter")
	pv.set_equipment({"chest": "iron_plate", "offhand": "reinforced_shield"}, data)
	var parts := PlaceholderFactory.parts_of(pv.avatar)
	t.check(_worn_count(parts) > 0, "PlayerView draws armour by default")
	pv.set_show_armor(false, data)
	t.eq(_worn_count(parts), 0, "PlayerView draws no armour while hidden")
	pv.set_show_armor(true, data)
	t.check(_worn_count(parts) > 0, "PlayerView draws armour once shown")
	var lib_found := false
	for c in (parts["root"] as Node).find_children("Worn_chest_m", "MeshInstance3D", true, false): lib_found = true
	t.check(lib_found, "chest piece uses the library 3D model")
	pv.set_show_armor(false, data)
	t.eq(_worn_count(parts), 0, "hiding removes the armour again")
	pv.free()

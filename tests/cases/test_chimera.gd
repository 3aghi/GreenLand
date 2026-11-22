extends RefCounted
## Chimera boss: nest spawns a real boss, its hits curse (armour halved), loot and gear exist.

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "data loads")
	var def := data.get_def("creatures", "chimera")
	t.check(bool(def.get("boss", false)) and float(def.get("curse_s", 0.0)) > 0.0, "chimera is a cursing boss")
	t.check(WorldDef.load_default().validate(data).is_empty(), "world validates with the Chimera den")
	var sim := Simulation.new(data)
	sim.add_player("c", "Hunter")
	sim.step()
	var me: Dictionary = sim.world.players["c"]
	var den := WorldDef.shared().find(WorldDef.shared().habitats(), "hab_chimera_den")
	me["pos"] = Vector3(float(den["pos"][0]) + 20.0, 0.0, float(den["pos"][1]))
	for i in 60: sim.step()
	var found := ""
	for cid in sim.world.creatures:
		if str(sim.world.creatures[cid].get("type", "")) == "chimera": found = str(cid)
	t.check(not found.is_empty(), "chimera spawns at its den when a player approaches")
	if not found.is_empty(): t.check(bool(sim.world.creatures[found].get("boss", false)), "den chimera carries the boss flag (3-phase slam applies)")
	StatusEffectSystem.apply(sim, "c", "cursed", 5.0)
	t.eq(StatusEffectSystem.armor_after_curse(me, 10.0), 5.0, "curse halves armour")
	me["effects"] = {}
	t.eq(StatusEffectSystem.armor_after_curse(me, 10.0), 10.0, "no curse, full armour")
	t.check(data.has_def("recipes", "chimera_mantle") and data.has_def("items", "chimera_hide"), "chimera gear chain exists")

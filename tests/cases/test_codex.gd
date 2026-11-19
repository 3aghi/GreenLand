extends RefCounted
## Codex: catalog, first-discovery detection per category, XP, milestone rewards, mirrored state.

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "game data loads")
	var cat := CodexSystem.catalog(data)
	for c in CodexSystem.CATEGORIES: t.check((cat[c] as Array).size() > 0, "catalog has %s (%d)" % [c, (cat[c] as Array).size()])
	t.check((cat["materials"] as Array).has("sky_ore"), "regional materials are in the codex")
	var sim := Simulation.new(data)
	sim.add_player("c", "Codexer")
	sim.step()
	var me: Dictionary = sim.world.players["c"]
	var sys: CodexSystem = null
	for s in sim._systems: if s is CodexSystem: sys = s
	t.check(sys != null, "codex system registered")
	if sys == null: return
	me["kills"] = {"tusk_boar": 2}
	me["gathered"] = {"wood": 5}
	me["discoveries"] = {"biome:meadow": true}
	me["dungeons_cleared"] = {"starter_ruins": 1}
	me["pos"] = Vector3(0, 0, 0)
	sim.drain_events()
	var xp_before := int(me.get("xp", 0))
	var n := sys.scan(sim, "c", me)
	t.check(n >= 4, "first scan finds several entries (%d)" % n)
	t.check(int(me.get("xp", 0)) > xp_before, "discoveries pay xp")
	var seen: Dictionary = me["codex"]["seen"]
	t.check(seen.has("creatures:tusk_boar") and seen.has("materials:wood") and seen.has("biomes:meadow") and seen.has("dungeons:starter_ruins"), "entries recorded per category")
	t.eq(sys.scan(sim, "c", me), 0, "second scan finds nothing new")
	var announced := false
	for ev in sim.drain_events(): if str(ev.get("type", "")) == "codex_entry": announced = true
	t.check(announced, "codex_entry events are emitted")
	# near a landmark -> place discovered
	var lm: Dictionary = {}
	for l in WorldDef.shared().landmarks(): if str(l["kind"]) not in ["beacon", "dungeon"]: lm = l; break
	me["pos"] = Vector3(float(lm["pos"][0]), 0, float(lm["pos"][1]))
	sys.scan(sim, "c", me)
	t.check(me["codex"]["seen"].has("places:" + str(lm["id"])), "standing at a landmark discovers the place")
	# milestone: discover every biome -> 100 % reward
	var coins := InventoryOps.count(me["inv"], "coin")
	for b in cat["biomes"]: me["discoveries"]["biome:" + str(b)] = true
	sys.scan(sim, "c", me)
	t.check(me["codex"]["milestones"].has("biomes:100"), "completing a category pays the 100% milestone")
	t.check(InventoryOps.count(me["inv"], "coin") > coins, "milestone reward is paid")
	# starting kit is not a discovery; later arrivals are
	sim.add_player("d", "Kit")
	sim.step()
	var kit: Dictionary = sim.world.players["d"]
	var mats: Array = cat["materials"]
	var a := str(mats[0])
	var b := str(mats[1])
	kit["inv"] = {a: 4}
	sys.scan(sim, "d", kit)
	t.check(not kit["codex"]["seen"].has("materials:" + a), "starting-kit item is not an instant discovery")
	kit["inv"][b] = 1
	sys.scan(sim, "d", kit)
	t.check(kit["codex"]["seen"].has("materials:" + b), "an item that arrives later is discovered")
	kit["gathered"] = {a: 1}
	sys.scan(sim, "d", kit)
	t.check(kit["codex"]["seen"].has("materials:" + a), "starting-kit item counts once gathered")

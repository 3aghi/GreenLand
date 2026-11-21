extends RefCounted
## Permanent attribute elixirs: lasting bonus per bottle, capped, survives a level recalculation.

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "elixirs: data loads")
	var sim := Simulation.new(data)
	sim.add_player("a", "Alchemist")
	var p: Dictionary = sim.world.players["a"]
	for i in 20: sim.step()
	p["inv"] = {"elixir_vigor": 11, "elixir_might": 2}
	var hp0 := float(p["max_hp"])
	var dmg0 := ProgressionSystem.damage_bonus(sim, p)
	t.check(bool(sim.submit("a", {"type": Ids.CMD_USE_ITEM, "item_id": "elixir_vigor"}).get("ok", false)), "vigor elixir is absorbed")
	t.eq(float(p["max_hp"]), hp0 + 10.0, "vigor adds 10 max health")
	for i in 9: sim.submit("a", {"type": Ids.CMD_USE_ITEM, "item_id": "elixir_vigor"})
	t.eq(float(p["max_hp"]), hp0 + 100.0, "ten vigor elixirs add 100 max health")
	t.eq(str(sim.submit("a", {"type": Ids.CMD_USE_ITEM, "item_id": "elixir_vigor"}).get("error", "")), "elixir_max", "the eleventh is refused")
	t.eq(int(p["inv"].get("elixir_vigor", 0)), 1, "a refused elixir is not consumed")
	sim.submit("a", {"type": Ids.CMD_USE_ITEM, "item_id": "elixir_might"})
	t.check(ProgressionSystem.damage_bonus(sim, p) > dmg0 * 1.039, "might raises damage ~4%")
	p["xp"] = int(p.get("xp", 0)) + 5000
	for i in 30: sim.step()
	t.check(float(p["max_hp"]) >= hp0 + 100.0, "elixir health survives levelling up")

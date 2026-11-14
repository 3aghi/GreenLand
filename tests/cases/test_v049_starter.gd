extends RefCounted
## v049: a new player starts with a small survival kit so the first minutes are not empty-handed.

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "data loads")
	var sim := Simulation.new(data)
	sim.add_player("s", "Starter")
	var inv: Dictionary = sim.world.players["s"]["inv"]
	for id in ["bread", "bandage", "torch", "apple", "wooden_club"]:
		t.check(int(inv.get(id, 0)) > 0, "starter kit has %s" % id)

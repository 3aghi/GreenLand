extends RefCounted
## Ecology-first placement: dragon chain lives only in its habitats, separated, leashed, and refilled.

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "game data loads")
	# Chain items must no longer come from biome weights.
	for biome in data.tables["biomes"]:
		var b: Dictionary = data.tables["biomes"][biome]
		t.check(not (b.get("nodes", {}) as Dictionary).has("dragon_grass_patch"), "%s does not scatter dragon grass" % biome)
		t.check(not (b.get("creatures", {}) as Dictionary).has("ember_drake"), "%s does not spawn drakes randomly" % biome)

	var world := WorldDef.load_default()
	var nest := world.find(world.habitats(), "hab_ember_drake_nest")
	var sim := Simulation.new(data)
	sim.add_player("h", "Hunter")
	var me: Dictionary = sim.world.players["h"]
	# Far from the nest: nothing spawned.
	for n in 25: sim.step()
	var drakes := 0
	for cid in sim.world.creatures:
		if str(sim.world.creatures[cid].get("type", "")) == "ember_drake": drakes += 1
	t.eq(drakes, 0, "no drake near the starter area")

	# Walk (teleport) next to the nest: habitat activates once.
	me["pos"] = Vector3(float(nest["pos"][0]) - 300.0, 5.0, float(nest["pos"][1]))
	for n in 45: sim.step()
	t.eq(HabitatSystem.count_alive(sim, "hab_ember_drake_nest", 1), int(nest["spawn_cap"]), "nest filled to its cap")
	var grass := 0
	var min_gap := INF
	var nest_pos := Vector2(float(nest["pos"][0]), float(nest["pos"][1]))
	for nid in sim.world.nodes:
		var node: Dictionary = sim.world.nodes[nid]
		if str(node.get("type", "")) != "dragon_grass_patch": continue
		grass += 1
		var np: Vector3 = node["pos"]
		min_gap = minf(min_gap, Vector2(np.x, np.z).distance_to(nest_pos))
	t.check(grass >= 10, "dragon grass patches spawned (%d)" % grass)
	t.check(min_gap > float(nest["radius"]) + float(nest["safe_gap_m"]) - 10.0, "dragon grass keeps its distance from the nest (%.0f m)" % min_gap)
	# Activation is one-shot.
	var count_before := sim.world.nodes.size()
	for n in 45: sim.step()
	t.eq(sim.world.nodes.size(), count_before, "habitat does not respawn nodes by itself")
	# Leash: dragging a drake away makes it walk home.
	var drake: Dictionary = {}
	for cid in sim.world.creatures:
		if str(sim.world.creatures[cid].get("habitat", "")) == "hab_ember_drake_nest": drake = sim.world.creatures[cid]; break
	t.check(not drake.is_empty() and drake.has("home"), "drake has a home")
	var far := nest_pos + Vector2(float(nest["roam_radius"]) * 1.3, 0.0)
	drake["pos"] = Vector3(far.x, TerrainSampler.height_at(sim.world.world_seed, far.x, far.y), far.y)
	me["pos"] = Vector3(far.x + 400.0, 5.0, far.y)
	var before := Vector2(drake["pos"].x, drake["pos"].z).distance_to(nest_pos)
	for n in 80: sim.step()
	var after := Vector2(drake["pos"].x, drake["pos"].z).distance_to(nest_pos)
	t.check(after < before, "leashed drake returns toward the nest (%.0f -> %.0f)" % [before, after])
	# Death -> refill after respawn_s.
	for cid in sim.world.creatures:
		var c: Dictionary = sim.world.creatures[cid]
		if str(c.get("habitat", "")) == "hab_ember_drake_nest": c["alive"] = false
	me["pos"] = Vector3(float(nest["pos"][0]) - 300.0, 5.0, float(nest["pos"][1]))
	for n in 25: sim.step()   # the system notices the deficit and starts the respawn timer
	sim.world.tick += int(float(nest["respawn_s"]) * Simulation.TICK_RATE) + 40
	for n in 45: sim.step()
	t.check(HabitatSystem.count_alive(sim, "hab_ember_drake_nest", 1) >= 1, "nest refills after the respawn interval")

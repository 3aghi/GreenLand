extends RefCounted
## Covers the phase-1 client helpers that can run without a scene tree:
## SkyView.compute, InteractionFinder.pick, PlaceholderFactory, AnimationDriver.

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "game data loads")
	_test_sky(t)
	_test_finder(t, data)
	_test_factory(t, data)
	_test_animation(t)

func _test_sky(t: TestCtx) -> void:
	var noon := SkyView.compute(12.0)
	var midnight := SkyView.compute(0.0)
	t.check(float(noon["night"]) < 0.01, "noon is day")
	t.check(float(midnight["night"]) > 0.99, "midnight is night")
	t.check(float(noon["sun_energy"]) > float(midnight["sun_energy"]), "sun is brighter at noon than at midnight")
	t.check((noon["light_from"] as Vector3).y > 0.5, "noon light comes from above")
	t.check((midnight["light_from"] as Vector3).y > 0.0, "night light (moon) also comes from above")
	var wrapped := SkyView.compute(24.0)
	t.check((wrapped["sky_top"] as Color).is_equal_approx(midnight["sky_top"] as Color), "hour 24 wraps to hour 0")
	for h in [0.0, 5.5, 6.0, 12.0, 18.0, 19.5, 23.9]:
		var v := SkyView.compute(h)
		t.check(v.has("sky_top") and v.has("fog") and v.has("ambient_energy"), "compute(%s) has all keys" % h)

func _test_finder(t: TestCtx, data: GameData) -> void:
	var w := WorldState.new()
	# yaw 0 faces -Z.
	w.players["p_1"] = {"pos": Vector3(0, 0, 0), "yaw": 0.0}
	w.nodes["n_1"] = {"type": "oak_tree", "pos": Vector3(0, 0, -2), "alive": true}
	w.nodes["n_2"] = {"type": "boulder", "pos": Vector3(0, 0, 3), "alive": true}      # behind
	w.nodes["n_3"] = {"type": "oak_tree", "pos": Vector3(0, 0, -1), "alive": false}   # depleted
	var r := InteractionFinder.pick(w, "p_1", data)
	t.eq(str(r.get("id", "")), "n_1", "finder picks the live node in front")
	t.eq(str(r.get("action", "")), "gather", "node action is gather")
	t.eq(str(r.get("name_key", "")), "node.oak_tree", "name_key comes from data")
	w.nodes["n_1"]["pos"] = Vector3(0, 0, -10)
	t.check(InteractionFinder.pick(w, "p_1", data).is_empty(), "nothing in reach gives an empty target")
	t.check(InteractionFinder.pick(w, "nobody", data).is_empty(), "unknown player gives an empty target")
	w.creatures["c_1"] = {"type": "woolpuff", "pos": Vector3(1, 0, -1), "alive": true}
	t.eq(str(InteractionFinder.pick(w, "p_1", data).get("action", "")), "attack", "creature in reach gives attack")
	w.creatures.clear()
	var sea := func(_x: float, _z: float) -> float: return -2.0
	t.eq(str(InteractionFinder.pick(w, "p_1", data, sea).get("kind", "")), "water", "water ahead gives a water target")

func _test_factory(t: TestCtx, data: GameData) -> void:
	var kinds := {"node": "resource_nodes", "creature": "creatures", "structure": "buildings"}
	for kind in kinds:
		for id in data.table(str(kinds[kind])):
			var n := PlaceholderFactory.make(str(kind), str(id))
			t.check(n != null and n.get_child_count() > 0, "placeholder for %s %s has geometry" % [kind, id])
			n.free()
	var unknown := PlaceholderFactory.make("node", "does_not_exist")
	t.check(unknown.get_child_count() > 0, "unknown id still gets a box")
	unknown.free()
	var player := PlaceholderFactory.make("player", "p_1")
	var parts := PlaceholderFactory.parts_of(player)
	for key in ["root", "body", "head", "arm_l", "arm_r", "leg_l", "leg_r"]:
		t.check(parts.has(key), "player has part " + key)
	player.free()

func _test_animation(t: TestCtx) -> void:
	var player := PlaceholderFactory.make("player", "p_1")
	var parts := PlaceholderFactory.parts_of(player)
	var drv := AnimationDriver.new()
	drv.bind(parts)
	var leg := parts["leg_l"] as Node3D
	drv.set_state("walk", 3.0)
	for i in 10:
		drv.update(0.05)
	t.check(absf(leg.rotation.x) > 0.01, "walking swings the legs")
	drv.set_state("idle", 0.0)
	for i in 6:
		drv.update(0.05)   # idle fades in over AnimationDriver.BLEND_TIME
	t.check(absf(leg.rotation.x) < 0.001, "idle leaves the legs at rest")
	drv.set_state("attack", 0.0)
	t.check(drv.is_busy(), "attack is a running one-shot")
	drv.set_state("walk", 3.0)
	t.eq(drv.state, "attack", "locomotion does not interrupt an attack")
	for i in 12:
		drv.update(0.05)
	t.eq(drv.state, "idle", "attack returns to idle by itself")
	drv.set_state("death", 0.0)
	for i in 20:
		drv.update(0.05)
	t.eq(drv.state, "death", "death is sticky")
	t.check(absf((parts["root"] as Node3D).rotation.x) > 1.0, "death lays the avatar down")
	player.free()

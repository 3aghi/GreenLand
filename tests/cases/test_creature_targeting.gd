extends RefCounted
## Wild creatures only hunt players they can really reach; passive ones run away instead of walking into you.

func run(t: TestCtx) -> void:
	var base := {"online": true, "hp": 50.0, "map_id": 1, "dungeon": "", "in_safe_zone": false}
	var wolf := {"map_id": 1}
	t.check(CreatureAISystem.can_target(wolf, base), "a normal player is a valid target")
	t.check(not CreatureAISystem.can_target(wolf, base.merged({"in_safe_zone": true}, true)), "sanctuary protects from creatures")
	t.check(not CreatureAISystem.can_target(wolf, base.merged({"map_id": 2}, true)), "other map is out of reach")
	t.check(not CreatureAISystem.can_target(wolf, base.merged({"dungeon": "ruin_a"}, true)), "overworld creature ignores a player inside a dungeon")
	t.check(CreatureAISystem.can_target({"map_id": 1, "dungeon": "ruin_a"}, base.merged({"dungeon": "ruin_a"}, true)), "dungeon creature hunts players in its dungeon")
	t.check(not CreatureAISystem.can_target({"map_id": 1, "dungeon": "ruin_a"}, base), "dungeon creature stays in the dungeon")
	t.check(not CreatureAISystem.can_target(wolf, base.merged({"hp": 0.0}, true)), "no hunting a player at 0 hp")
	t.check(not CreatureAISystem.can_target(wolf, base.merged({"online": false}, true)), "offline players are not targets")
	# a rabbit next to the player runs away (used to step TOWARD the player at < 1.3 m)
	var data := GameData.new()
	data.load_all()
	var sim := Simulation.new(data)
	sim.add_player("a", "A")
	sim.step()
	var p: Dictionary = sim.world.players["a"]
	p["pos"] = Vector3(50, 0, 50)
	sim.world.creatures["r1"] = {"id": "r1", "type": "rabbit", "pos": Vector3(50.8, 0, 50), "hp": 5, "max_hp": 5, "alive": true, "owner": "", "tamed": false, "map_id": 1}
	var before := Vector2(0.8, 0).length()
	for i in 12: sim.step()
	var rp: Vector3 = sim.world.creatures["r1"]["pos"]
	t.check(Vector2(rp.x - 50.0, rp.z - 50.0).length() >= before - 0.01, "rabbit did not close in on the player (%.2f m)" % Vector2(rp.x - 50.0, rp.z - 50.0).length())

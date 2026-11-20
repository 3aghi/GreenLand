extends RefCounted
## Fuzz: random, malformed and hostile commands must never crash the sim (script errors show in the runner output)
## and never leave the player in an invalid state (negative items, NaN position/health).

const KEYS := ["item_id", "recipe_id", "building_id", "node_id", "structure_id", "creature_id", "target", "target_id", "shop_id", "map_id",
	"beacon_id", "dungeon_id", "ability_id", "id", "bag_id", "pos", "yaw", "count", "amount", "slot", "text", "direction", "command", "enabled",
	"player_id", "vessel_id", "crop_id", "seed_id", "x", "z", "level", "mount_id", "pet_id", "enchant_id"]

func _bogus(rng: RandomNumberGenerator, pool: Array) -> Variant:
	match rng.randi_range(0, 13):
		0: return pool[rng.randi_range(0, pool.size() - 1)]
		1: return pool[rng.randi_range(0, pool.size() - 1)]
		2: return pool[rng.randi_range(0, pool.size() - 1)]
		3: return ""
		4: return -1
		5: return 0
		6: return 2147483647
		7: return -999999.0
		8: return NAN
		9: return Vector3(rng.randf_range(-50000, 50000), rng.randf_range(-500, 500), rng.randf_range(-50000, 50000))
		10: return null
		11: return [1, 2, 3]
		12: return {"a": 1}
		_: return rng.randi_range(1, 20)

func _check_player(t: TestCtx, sim: Simulation, pid: String, label: String) -> bool:
	var p: Dictionary = sim.world.players[pid]
	var pos: Vector3 = p["pos"]
	if not (is_finite(pos.x) and is_finite(pos.y) and is_finite(pos.z)):
		t.check(false, "%s: position became non-finite %s" % [label, pos]); return false
	var hp := float(p.get("hp", 1.0))
	if not is_finite(hp):
		t.check(false, "%s: hp non-finite" % label); return false
	var inv: Dictionary = p["inv"]
	for item in inv:
		if int(inv[item]) < 0:
			t.check(false, "%s: negative stack %s=%s" % [label, item, inv[item]]); return false
	return true

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "data loads")
	var pool: Array = []
	for table in ["items", "recipes", "buildings", "resource_nodes", "creatures", "shops", "crops", "abilities", "dungeons"]:
		for id in data.table(table): pool.append(str(id))
	pool.append_array(["head", "chest", "tool", "weapon", "hold", "sit", "follow", "stay", "stand", "emerald_reach", "frost_peak"])
	var cmds: Array = []
	var consts: Dictionary = (load("res://src/core/ids.gd") as GDScript).get_script_constant_map()
	for c in consts:
		if str(c).begins_with("CMD_"): cmds.append(consts[c])
	t.check(cmds.size() >= 40, "found the command list (%d)" % cmds.size())
	for seed_value in [11, 222, 3333]:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		var sim := Simulation.new(data)
		sim.world.world_seed = seed_value
		sim.rng.seed = seed_value
		WorldGenerator.generate_initial(sim)
		sim.add_player("f1", "Fuzz1")
		sim.add_player("f2", "Fuzz2")
		var ok := true
		for i in 2500:
			var pid := "f1" if rng.randf() < 0.7 else "f2"
			var cmd := {"type": cmds[rng.randi_range(0, cmds.size() - 1)]}
			for k in rng.randi_range(0, 5):
				cmd[KEYS[rng.randi_range(0, KEYS.size() - 1)]] = _bogus(rng, pool)
			sim.submit(pid, cmd)
			if i % 25 == 0:
				sim.advance(0.5)
				ok = _check_player(t, sim, "f1", "seed %d step %d" % [seed_value, i]) and _check_player(t, sim, "f2", "seed %d step %d" % [seed_value, i]) and ok
				if not ok: break
		t.check(ok, "fuzz seed %d keeps players valid" % seed_value)

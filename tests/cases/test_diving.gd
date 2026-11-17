# STATUS: DONE
extends RefCounted
## Swimming / diving: entering from the shore, 3D movement between seabed and surface, breath, drowning, leaving.

var _sim: Simulation

func _shore(seed: int) -> Dictionary:
	# Walk from dry land (TerrainSampler.coast_along) towards the sea until the first water cell, along a line parallel to +x.
	for dir in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		var c := TerrainSampler.coast_along(seed, 0, dir)
		if c.is_empty(): continue
		var land: Vector2 = c["land"]
		var sea: Vector2 = c["sea"]
		var step := (sea - land).normalized()
		var q := land
		var last := land
		for i in 2000:
			if TerrainSampler.is_water(seed, q.x, q.y): return {"land": last, "sea": q, "dir": step}
			last = q
			q += step * 1.0
	return {}

func _start(t: TestCtx) -> Dictionary:
	var data := GameData.new()
	t.check(data.load_all(), "game data loads")
	_sim = Simulation.new(data)
	_sim.add_player("a", "Diver")
	var p: Dictionary = _sim.world.players["a"]
	var shore := _shore(_sim.world.world_seed)
	t.check(not shore.is_empty(), "the world has a shore along +x")
	var land: Vector2 = shore["land"]
	p["pos"] = Vector3(land.x, TerrainSampler.height_at(_sim.world.world_seed, land.x, land.y), land.y)
	p["hp"] = 100.0
	p["max_hp"] = 100.0
	_sim.drain_events()
	return {"p": p, "shore": shore}

func _at(s: Dictionary, d: float, y: float) -> Vector3:
	var q: Vector2 = (s["shore"]["sea"] as Vector2) + (s["shore"]["dir"] as Vector2) * d
	return Vector3(q.x, y, q.y)

func _move(p: Dictionary, to: Vector3) -> Dictionary:
	p["last_move_tick"] = _sim.world.tick - 6
	return _sim.submit("a", {"type": Ids.CMD_MOVE, "pos": to, "yaw": 0.0})

func _swim_out(s: Dictionary, metres: float) -> void:
	# swim out in 1 m steps along the shore line direction (each legal for the swim speed limit)
	var p: Dictionary = s["p"]
	var d := 0.0
	while d < metres:
		d += 1.0
		if not bool(_move(p, _at(s, d, DiveSystem.SURFACE_Y)).get("ok", false)): return

func run(t: TestCtx) -> void:
	_test_entry_rules(t)
	_test_swim_and_depth(t)
	_test_breath_and_drowning(t)
	_test_leaving(t)
	_test_seabed(t)

func _test_entry_rules(t: TestCtx) -> void:
	var s := _start(t)
	var p: Dictionary = s["p"]
	var w := _move(p, _at(s, 3.0, 0.0))
	t.eq(str(w.get("error", "")), "water", "walking into the sea is still refused")
	# far from any water: cannot start diving
	var data_far := Vector3(0, TerrainSampler.height_at(_sim.world.world_seed, 0, 0), 0)
	var near_water_at_origin := DiveSystem.water_nearby(_sim.world.world_seed, 0.0, 0.0)
	if not near_water_at_origin:
		p["pos"] = data_far
		t.eq(str(_sim.submit("a", {"type": Ids.CMD_DIVE, "on": true}).get("error", "")), "no_water", "no diving far from water")
	_start(t)
	p = _sim.world.players["a"]
	var ok := _sim.submit("a", {"type": Ids.CMD_DIVE, "on": true})
	t.check(bool(ok.get("ok", false)) and DiveSystem.is_diving(p), "diving starts at the shore: %s" % str(ok))
	var evs := _sim.drain_events()
	var public_state := false
	for e in evs:
		if str(e.get("type", "")) == Ids.EVT_PLAYER_STATE and bool((e.get("fields", {}) as Dictionary).get("diving", false)) and not e.has("to"): public_state = true
	t.check(public_state, "everybody is told the player is diving (public player_state)")
	p["mount_id"] = "x"
	_sim.submit("a", {"type": Ids.CMD_DIVE, "on": false})
	t.eq(str(_sim.submit("a", {"type": Ids.CMD_MOUNT, "creature_id": "nothing"}).get("error", "")), "no_such_creature", "mount checks still run first")
	p["mount_id"] = ""

func _test_swim_and_depth(t: TestCtx) -> void:
	var s := _start(t)
	var p: Dictionary = s["p"]
	_sim.submit("a", {"type": Ids.CMD_DIVE, "on": true})
	_swim_out(s, 3.0)
	var pos: Vector3 = p["pos"]
	t.check(TerrainSampler.is_water(_sim.world.world_seed, pos.x, pos.z) and pos.distance_to(_at(s, 3.0, pos.y)) < 0.5, "a diver can swim out into the water")
	t.check(pos.y <= DiveSystem.SURFACE_Y + 0.001, "and floats at the surface height")
	var fast := _move(p, pos + (s["shore"]["dir"] as Vector2).x * Vector3(30, 0, 0) + (s["shore"]["dir"] as Vector2).y * Vector3(0, 0, 30))
	t.eq(str(fast.get("error", "")), "too_fast", "swimming is speed-limited")
	var far := _at(s, 250.0, DiveSystem.SURFACE_Y)
	p["pos"] = far
	var floor_y := Seabed.height_at(_sim.world.world_seed, far.x, far.z)
	t.check(floor_y < -6.0, "offshore the seabed is deep (%s m)" % str(floor_y))
	var down := _move(p, Vector3(far.x, -2.5, far.z))
	t.check(bool(down.get("ok", false)) and absf((p["pos"] as Vector3).y + 2.5) < 0.01, "a diver can descend 1.5 m per report: %s" % str(down))
	p["pos"] = Vector3(far.x, floor_y + 5.0, far.z)
	_move(p, Vector3(far.x, floor_y - 20.0, far.z))
	t.check((p["pos"] as Vector3).y >= floor_y - 0.001, "the seabed stops a diver (y=%s, floor=%s)" % [str((p["pos"] as Vector3).y), str(floor_y)])
	t.check(DiveSystem.clamp_target(_sim.world.world_seed, Vector3(far.x, 50.0, far.z)).y == DiveSystem.SURFACE_Y, "cannot rise above the surface")

func _test_breath_and_drowning(t: TestCtx) -> void:
	var s := _start(t)
	var p: Dictionary = s["p"]
	_sim.submit("a", {"type": Ids.CMD_DIVE, "on": true})
	p["pos"] = _at(s, 60.0, DiveSystem.SURFACE_Y)
	for i in 100: _sim.step()
	t.check(float(p["oxygen"]) == DiveSystem.OXY_MAX, "no breath is used at the surface")
	p["pos"] = _at(s, 60.0, -4.0)
	t.check(DiveSystem.submerged(p), "feet 4 m down = submerged")
	_sim.drain_events()
	for i in 20 * 10: _sim.step()
	var o10 := float(p["oxygen"])
	t.check(o10 < DiveSystem.OXY_MAX - 15.0 and o10 > 50.0, "breath drains while submerged (%s after 10 s)" % str(o10))
	var evs := _sim.drain_events()
	var ox := {}
	for e in evs:
		if str(e.get("type", "")) == Ids.EVT_OXYGEN: ox = e
	t.check(not ox.is_empty() and ox.get("to", "") == "a" and bool(ox["submerged"]), "private oxygen events reach the diver")
	# the breath potion slows it
	StatusEffectSystem.apply(_sim, "a", "breath", 120.0)
	var before := float(p["oxygen"])
	for i in 20 * 10: _sim.step()
	t.check(before - float(p["oxygen"]) < 8.0, "the air bubble potion makes the breath last (lost %s in 10 s)" % str(before - float(p["oxygen"])))
	# surfacing refills
	p["pos"] = _at(s, 60.0, DiveSystem.SURFACE_Y)
	for i in 20 * 4: _sim.step()
	t.check(float(p["oxygen"]) == DiveSystem.OXY_MAX, "breath refills quickly at the surface")
	# drowning
	StatusEffectSystem.apply(_sim, "a", "breath", 0.0)
	(p["effects"] as Dictionary).erase("breath")
	p["pos"] = _at(s, 60.0, -4.0)
	p["oxygen"] = 0.0
	var hp0 := float(p["hp"])
	for i in 20 * 3: _sim.step()
	t.check(float(p["hp"]) < hp0 - 8.0 or float(p["hp"]) > hp0, "an empty breath drowns the diver (hp %s -> %s; respawn also counts)" % [str(hp0), str(p["hp"])])

func _test_leaving(t: TestCtx) -> void:
	var s := _start(t)
	var p: Dictionary = s["p"]
	_sim.submit("a", {"type": Ids.CMD_DIVE, "on": true})
	_swim_out(s, 2.0)
	t.eq(str(_sim.submit("a", {"type": Ids.CMD_DIVE, "on": false}).get("error", "")), "in_water", "cannot stop diving while standing in the sea")
	# swim back and step onto land: the dive ends by itself
	var land: Vector2 = s["shore"]["land"]
	var dir: Vector2 = s["shore"]["dir"]
	var d := 2.0
	while d > -3.0 and DiveSystem.is_diving(p):
		d -= 1.0
		var q: Vector2 = (s["shore"]["sea"] as Vector2) + dir * d
		var wet := TerrainSampler.is_water(_sim.world.world_seed, q.x, q.y)
		_move(p, Vector3(q.x, DiveSystem.SURFACE_Y if wet else TerrainSampler.height_at(_sim.world.world_seed, q.x, q.y), q.y))
	t.check(not DiveSystem.is_diving(p), "reaching dry land ends the dive")
	t.check(float(p["oxygen"]) == DiveSystem.OXY_MAX, "and the breath is full again")
	t.eq(str(_sim.submit("a", {"type": Ids.CMD_DIVE, "on": false}).get("error", "")), "not_diving", "stopping again is a no-op error")
	var back := _move(p, _at(s, 6.0, 0.0))
	t.eq(str(back.get("error", "")), "water", "walking into water is refused again")

func _test_seabed(t: TestCtx) -> void:
	var s := _start(t)
	var seed := _sim.world.world_seed
	var land: Vector2 = s["shore"]["land"]
	t.check(Seabed.height_at(seed, land.x, land.y) == TerrainSampler.height_at(seed, land.x, land.y), "land is unchanged")
	var near := _at(s, 2.0, 0.0)
	var far := _at(s, 300.0, 0.0)
	var hn := Seabed.height_at(seed, near.x, near.z)
	var hf := Seabed.height_at(seed, far.x, far.z)
	t.check(hn > hf, "the sea floor shelves away from the coast (%s -> %s)" % [str(hn), str(hf)])
	t.check(hf >= TerrainSampler.OPEN_SEA_HEIGHT - Seabed.MAX_DEPTH - 0.01, "never deeper than the maximum")
	t.eq(Seabed.depth_at(seed, land.x, land.y), 0.0, "no depth on land")

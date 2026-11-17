# STATUS: DONE
extends RefCounted
## Ridden ground mounts: galloping drains stamina, an exhausted mount may only walk, resting/trotting recovers it,
## and client prediction and the host share one speed model (MountStamina).

const DT := Simulation.TICK_DT

func run(t: TestCtx) -> void:
	_test_client_speed_model(t)
	_test_window_math(t)
	_test_exhaustion_hysteresis(t)
	_test_rest_tick(t)
	_test_host_flow(t)

func _test_client_speed_model(t: TestCtx) -> void:
	var base := 6.0
	var trot := MountStamina.client_speed(base, false, false)
	var gallop := MountStamina.client_speed(base, true, false)
	var tired := MountStamina.client_speed(base, true, true)
	t.check(gallop > trot and trot > tired, "gallop > trot > exhausted walk (%s / %s / %s)" % [gallop, trot, tired])
	t.check(is_equal_approx(trot, base * MountStamina.TROT_MULT), "trot keeps the pre-stamina client speed (data speed * 0.95)")
	t.check(gallop < base * 1.15, "client gallop stays under the host's 1.15x mount allowance")
	t.check(trot < base * MountStamina.GALLOP_THRESHOLD and base * MountStamina.GALLOP_THRESHOLD < gallop, "the host's gallop threshold separates trot from gallop")
	t.check(MountStamina.client_speed(base, true, false, true) == trot, "a flying mount ignores gallop (it has its own flight stamina)")
	t.check(MountStamina.client_speed(base, true, true, true) == trot, "flight is not slowed by ground exhaustion")
	t.check(MountStamina.client_speed(50.0, false, false) <= Rules.MAX_MOVE_SPEED, "absurd data speeds stay capped like before")

## Feeds `seconds` of riding at `speed`, reporting every 1 or 2 ticks alternately (the 15 Hz client against the 20 Hz tick).
func _feed(mount: Dictionary, def_speed: float, speed: float, seconds: float, start_tick: int) -> int:
	var tick := start_tick
	var elapsed := 0.0
	var long_report := false
	while elapsed < seconds - 0.0001:
		var ticks := 2 if long_report else 1
		long_report = not long_report
		var dist := speed * float(ticks) * DT
		tick += ticks
		elapsed += float(ticks) * DT
		MountStamina.record_ride(mount, def_speed, dist, ticks, tick)
	return tick

func _test_window_math(t: TestCtx) -> void:
	var def_speed := 6.0
	var gallop := MountStamina.client_speed(def_speed, true, false)
	var trot := MountStamina.client_speed(def_speed, false, false)
	var m := {"pet_stamina": 100.0}
	# Windows are discrete (>= 20 ticks, so ~1.05 s with 1/2-tick reports); 2.2 s of riding completes two of them.
	_feed(m, def_speed, gallop, 2.2, 0)
	var drained := 100.0 - float(m["pet_stamina"])
	t.check(drained > 2.0 * MountStamina.GALLOP_DRAIN_PER_S - 1.0 and drained < 2.3 * MountStamina.GALLOP_DRAIN_PER_S, "about two seconds of galloping drain about 28-32 (got %s)" % str(drained))
	t.check(not MountStamina.is_exhausted(m), "not exhausted yet")
	# Alternating 1/2-tick reports must not read as gallop while trotting (jitter cancels out in the window).
	var trotting := {"pet_stamina": 50.0}
	_feed(trotting, def_speed, trot, 4.0, 0)
	t.check(float(trotting["pet_stamina"]) > 50.0, "trotting never drains, it recovers slowly (got %s)" % str(trotting["pet_stamina"]))
	t.check(float(trotting["pet_stamina"]) < 50.0 + 4.0 * MountStamina.TROT_REGEN_PER_S + 1.0, "trot regeneration is slow")
	# Standing still while still reporting (the client reports every 1/15 s even when idle) = fast rest regeneration.
	var standing := {"pet_stamina": 40.0}
	_feed(standing, def_speed, 0.0, 2.2, 0)
	t.check(float(standing["pet_stamina"]) >= 40.0 + 2.0 * MountStamina.REST_REGEN_PER_S - 1.0, "standing still regenerates fast (got %s)" % str(standing["pet_stamina"]))
	# Short reports below one window change nothing yet (no event spam).
	var tiny := {"pet_stamina": 100.0}
	var changed := MountStamina.record_ride(tiny, def_speed, gallop * DT, 1, 5)
	t.check(not changed and float(tiny["pet_stamina"]) == 100.0, "less than one window is only accumulated")

func _test_exhaustion_hysteresis(t: TestCtx) -> void:
	var def_speed := 6.0
	var gallop := MountStamina.client_speed(def_speed, true, false)
	var m := {"pet_stamina": 10.0}
	var tick := _feed(m, def_speed, gallop, 1.0, 0)
	t.check(MountStamina.is_exhausted(m) and float(m["pet_stamina"]) == 0.0, "draining to zero exhausts the mount")
	# Resting windows add ~12 each. The flag must follow the stamina with hysteresis: exhausted exactly until RECOVER_AT.
	var saw_partial := false
	var recovered_at := -1.0
	for i in 6:
		tick = _feed(m, def_speed, 0.0, 1.1, tick)
		var stamina := float(m["pet_stamina"])
		t.check(MountStamina.is_exhausted(m) == (stamina < MountStamina.RECOVER_AT), "exhausted flag matches the recovery level at %s" % str(stamina))
		if stamina > 0.0 and stamina < MountStamina.RECOVER_AT and MountStamina.is_exhausted(m): saw_partial = true
		if not MountStamina.is_exhausted(m):
			recovered_at = stamina
			break
	t.check(saw_partial, "it stays exhausted while partly recovered (no instant recovery at 1 stamina)")
	t.check(recovered_at >= MountStamina.RECOVER_AT, "recovered only after reaching RECOVER_AT (%s)" % str(recovered_at))
	# Right after recovering, a short gallop must not flip it back: a drain has to reach zero again.
	var before_gallop := float(m["pet_stamina"])
	# (2.3 s: the first window still carries the leftover resting ticks of the previous feed and averages lower.)
	tick = _feed(m, def_speed, MountStamina.client_speed(def_speed, true, false), 2.3, tick)
	t.check(not MountStamina.is_exhausted(m) and float(m["pet_stamina"]) < before_gallop, "a short gallop after recovery drains but does not re-exhaust")

func _test_rest_tick(t: TestCtx) -> void:
	var m := {"pet_stamina": 20.0, "exhausted": true, "ride_last_tick": 100}
	var seconds := float(MountStamina.IDLE_TICKS) * DT
	t.check(not MountStamina.rest_tick(m, 105, seconds), "a mount ridden 5 ticks ago is not resting yet")
	t.eq(float(m["pet_stamina"]), 20.0, "no regeneration while it was just ridden")
	t.check(MountStamina.rest_tick(m, 110, seconds), "an idle mount regenerates")
	t.check(float(m["pet_stamina"]) > 20.0, "rest regeneration adds stamina")
	var full := {"pet_stamina": 100.0, "ride_last_tick": 0}
	t.check(not MountStamina.rest_tick(full, 500, seconds), "a full mount has nothing to report")

func _dry_direction(world_seed: int, origin: Vector3, length: float) -> Vector2:
	for i in 16:
		var a := TAU * float(i) / 16.0
		var d := Vector2(cos(a), sin(a))
		var dry := true
		for s in range(0, int(length) + 1, 3):
			if TerrainSampler.is_water(world_seed, origin.x + d.x * float(s), origin.z + d.y * float(s)):
				dry = false
				break
		if dry: return d
	return Vector2.ZERO

func _test_host_flow(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "game data loads")
	var sim := Simulation.new(data)
	sim.add_player("rider", "Rider")
	var player: Dictionary = sim.world.players["rider"]
	var start := Vector3(0.0, TerrainSampler.height_at(sim.world.world_seed, 0.0, 0.0), 0.0)
	player["pos"] = start
	player["inv"] = {"saddle": 1}
	var dir := _dry_direction(sim.world.world_seed, start, 110.0)
	t.check(dir != Vector2.ZERO, "found 110 m of dry land from the spawn to ride on")
	if dir == Vector2.ZERO: return
	var horse := {"id": "horse", "type": "brown_horse", "pos": start + Vector3(1, 0, 0), "hp": 55.0, "max_hp": 55.0, "alive": true,
		"tamed": true, "owner": "rider", "role": "mount", "tame_progress": 1.0, "stunned": false}
	sim.world.creatures["horse"] = horse
	var def_speed := float(data.get_def("creatures", "brown_horse").get("speed", 0.0))
	t.check(def_speed > 3.0, "brown_horse is a fast ground mount (speed %s)" % str(def_speed))
	var mounted := sim.submit("rider", {"type": Ids.CMD_MOUNT, "creature_id": "horse"})
	t.check(bool(mounted.get("ok", false)), "rider mounts the horse")
	var events := sim.drain_events()
	var start_event := _last_stamina_event(events)
	t.check(not start_event.is_empty() and float(start_event["stamina"]) == 100.0 and not bool(start_event["exhausted"]), "mounting tells the rider the mount's condition")
	t.eq(bool(((start_event.get("player_fields", {}) as Dictionary)).get("mount_exhausted", true)), false, "player_fields carry the state into the client mirror")

	# Gallop with the client's real gallop speed until the mount is exhausted.
	var gallop := MountStamina.client_speed(def_speed, true, false)
	var rejected := 0
	var seconds_ridden := 0.0
	var exhausted_after := -1.0
	while seconds_ridden < 14.0 and exhausted_after < 0.0:
		for k in 2: sim.step()
		seconds_ridden += 2.0 * DT
		var cur: Vector3 = player["pos"]
		var nx := cur.x + dir.x * gallop * 2.0 * DT
		var nz := cur.z + dir.y * gallop * 2.0 * DT
		var r := sim.submit("rider", {"type": Ids.CMD_MOVE, "pos": Vector3(nx, TerrainSampler.height_at(sim.world.world_seed, nx, nz), nz), "yaw": 0.0})
		if not bool(r.get("ok", false)): rejected += 1
		if MountStamina.is_exhausted(horse): exhausted_after = seconds_ridden
	t.eq(rejected, 0, "the host accepts the client's gallop while the mount is fresh")
	t.check(exhausted_after > 5.0 and exhausted_after < 9.0, "a full mount gallops for about 7 s before it is exhausted (%s s)" % str(exhausted_after))
	var tired_event := _last_stamina_event(sim.drain_events())
	t.check(not tired_event.is_empty() and bool(tired_event["exhausted"]) and float(tired_event["stamina"]) <= 1.0, "the rider is told the mount is exhausted")

	# The same single 1 s long report is fine for a fresh mount and too fast for an exhausted one.
	var test_cur: Vector3 = player["pos"]
	var jump := gallop * 1.0
	var far := Vector3(test_cur.x + dir.x * jump, 0.0, test_cur.z + dir.y * jump)
	far.y = TerrainSampler.height_at(sim.world.world_seed, far.x, far.z)
	for k in 20: sim.step()
	player["last_move_tick"] = sim.world.tick - 20
	var tired_move := sim.submit("rider", {"type": Ids.CMD_MOVE, "pos": far, "yaw": 0.0})
	t.eq(str(tired_move.get("error", "")), "too_fast", "an exhausted mount cannot gallop away (host speed limit)")
	horse["exhausted"] = false
	horse["pet_stamina"] = 100.0
	player["pos"] = test_cur
	player["last_move_tick"] = sim.world.tick - 20
	var fresh_move := sim.submit("rider", {"type": Ids.CMD_MOVE, "pos": far, "yaw": 0.0})
	t.check(bool(fresh_move.get("ok", false)), "the same report is accepted for a rested mount (%s)" % str(fresh_move))

	# Standing still on the mount recovers the stamina, and the rider hears about it.
	horse["pet_stamina"] = 0.0
	horse["exhausted"] = true
	horse["ride_last_tick"] = sim.world.tick
	sim.drain_events()
	for k in 80: sim.step()      # 4 s of standing (no move reports at all)
	t.check(not MountStamina.is_exhausted(horse) and float(horse["pet_stamina"]) > MountStamina.RECOVER_AT, "a resting mount recovers (%s)" % str(horse["pet_stamina"]))
	var rested_event := _last_stamina_event(sim.drain_events())
	t.check(not rested_event.is_empty() and not bool(rested_event["exhausted"]), "the rider is told the mount recovered")

	# A flying mount keeps its own flight stamina: ground regeneration must not refill it mid-flight.
	var drake := {"id": "drake", "type": "ember_drake", "pos": player["pos"], "hp": 90.0, "max_hp": 90.0, "alive": true, "tamed": true,
		"owner": "rider", "role": "mount", "tame_progress": 1.0, "stunned": false, "pet_stamina": 50.0}
	sim.world.creatures["drake"] = drake
	sim.submit("rider", {"type": Ids.CMD_DISMOUNT})
	var dismount_event := sim.drain_events()
	var dismounted_fields := {}
	for ev in dismount_event:
		if str(ev.get("type", "")) == Ids.EVT_DISMOUNTED: dismounted_fields = ev.get("player_fields", {})
	t.eq(bool(dismounted_fields.get("mount_exhausted", true)), false, "dismounting clears the rider's mount-exhausted flag")
	var up := sim.submit("rider", {"type": Ids.CMD_MOUNT, "creature_id": "drake"})
	if bool(up.get("ok", false)):
		for i in 10:
			for k in 2: sim.step()
			var c: Vector3 = player["pos"]
			sim.submit("rider", {"type": Ids.CMD_MOVE, "pos": Vector3(c.x + dir.x * 0.5, c.y, c.z + dir.y * 0.5), "yaw": 0.0})
		t.check(float(drake["pet_stamina"]) <= 50.0, "flying drain is not cancelled by ground regeneration (%s)" % str(drake["pet_stamina"]))
	else:
		t.check(false, "could not mount the drake for the flight check: %s" % str(up))

func _last_stamina_event(events: Array) -> Dictionary:
	var found: Dictionary = {}
	for ev in events:
		if str(ev.get("type", "")) == MountStamina.EVT: found = ev
	return found

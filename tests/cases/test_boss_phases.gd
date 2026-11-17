# STATUS: DONE
extends RefCounted
## Boss phases + slam telegraph: warning first, hit only those still inside, dodging works, later phases are faster.

func _setup(t: TestCtx) -> Dictionary:
	var data := GameData.new()
	t.check(data.load_all(), "game data loads")
	var sim := Simulation.new(data)
	sim.add_player("a", "Hero")
	var p: Dictionary = sim.world.players["a"]
	p["pos"] = Vector3(0, TerrainSampler.height_at(sim.world.world_seed, 0, 0), 0)
	p["hp"] = 100.0
	p["max_hp"] = 100.0
	p["in_safe_zone"] = false
	for cid in sim.world.creatures.keys():
		if not bool(sim.world.creatures[cid].get("boss", false)): sim.world.creatures.erase(cid)
		else: sim.world.creatures[cid]["alive"] = false          # park the seeded bosses, we use our own
	var bp := Vector3(8, TerrainSampler.height_at(sim.world.world_seed, 8, 0), 0)
	sim.world.creatures["boss"] = {"id": "boss", "type": "ancient_golem", "pos": bp, "hp": 800.0, "max_hp": 800.0, "alive": true, "boss": true, "map_id": 1, "tamed": false, "owner": ""}
	sim.drain_events()
	return {"sim": sim, "p": p, "boss": sim.world.creatures["boss"]}

func _first(evs: Array, type: String) -> Dictionary:
	for e in evs:
		if str(e.get("type", "")) == type: return e
	return {}

func _run_until(sim: Simulation, type: String, max_ticks: int) -> Array:
	var all := []
	for i in max_ticks:
		sim.step()
		all.append_array(sim.drain_events())
		if not _first(all, type).is_empty(): break
	return all

func run(t: TestCtx) -> void:
	t.eq(BossPhasesSystem.phase_of(800, 800), 1, "full hp = phase 1")
	t.eq(BossPhasesSystem.phase_of(400, 800), 2, "half hp = phase 2")
	t.eq(BossPhasesSystem.phase_of(100, 800), 3, "low hp = enraged phase 3")
	var s := _setup(t)
	var sim: Simulation = s["sim"]
	var p: Dictionary = s["p"]
	var boss: Dictionary = s["boss"]
	# 1. a warning comes first, the damage only after the delay
	var evs := _run_until(sim, Ids.EVT_BOSS_TELEGRAPH, 40)
	var warn := _first(evs, Ids.EVT_BOSS_TELEGRAPH)
	t.check(not warn.is_empty(), "the boss telegraphs a slam at a nearby player")
	t.check(float(p["hp"]) == 100.0, "no damage while the ring is still filling")
	t.check(float(warn.get("delay", 0.0)) >= 1.0 and float(warn.get("radius", 0.0)) > 2.0, "the warning carries a readable delay and radius")
	var after := _run_until(sim, Ids.EVT_BOSS_SLAM, 80)
	var slam := _first(after, Ids.EVT_BOSS_SLAM)
	t.check(not slam.is_empty() and (slam["hit"] as Array).has("a"), "the slam lands and hits the player who stood in the ring")
	t.check(float(p["hp"]) < 100.0, "the hit hurts (%s)" % str(p["hp"]))
	t.check(not _first(after, Ids.EVT_PLAYER_HURT).is_empty(), "players get player_hurt with the boss as cause")
	# 2. dodging: move out of the ring after the telegraph
	var s2 := _setup(t)
	sim = s2["sim"]
	p = s2["p"]
	boss = s2["boss"]
	_run_until(sim, Ids.EVT_BOSS_TELEGRAPH, 40)
	var tp: Vector3 = (boss["slam"] as Dictionary)["pos"]
	var home: Vector3 = p["pos"]
	p["pos"] = tp + Vector3(-9, 0, 0)
	var after2 := _run_until(sim, Ids.EVT_BOSS_SLAM, 80)
	var slam2 := _first(after2, Ids.EVT_BOSS_SLAM)
	t.check(not slam2.is_empty() and not (slam2["hit"] as Array).has("a") and float(p["hp"]) == 100.0, "stepping out of the ring dodges the slam")
	p["pos"] = home
	# 3. cooldown, then a second telegraph; phase change event
	var again := _run_until(sim, Ids.EVT_BOSS_TELEGRAPH, 20 * 10)
	t.check(not _first(again, Ids.EVT_BOSS_TELEGRAPH).is_empty(), "the boss slams again after its cooldown")
	boss["hp"] = 100.0
	var ph := _run_until(sim, Ids.EVT_BOSS_PHASE, 20)
	t.eq(int(_first(ph, Ids.EVT_BOSS_PHASE).get("phase", 0)), 3, "dropping to 12% hp announces phase 3")
	t.check(float(BossPhasesSystem.DELAY_S[2]) < float(BossPhasesSystem.DELAY_S[0]) and float(BossPhasesSystem.RADIUS_M[2]) > float(BossPhasesSystem.RADIUS_M[0]), "later phases warn shorter and hit wider")
	# 4. no living target = no slam
	var s3 := _setup(t)
	(s3["p"] as Dictionary)["online"] = false
	var quiet := _run_until(s3["sim"], Ids.EVT_BOSS_TELEGRAPH, 60)
	t.check(_first(quiet, Ids.EVT_BOSS_TELEGRAPH).is_empty(), "an offline player is not a slam target")
	# 5. client ring
	var ring := BossTelegraph.new()
	ring.setup(4.0, 1.0)
	ring._process(0.5)
	t.check(is_equal_approx(ring.progress(), 0.5), "the ring fills with time")
	ring.land()
	for i in 40: ring._process(0.02)
	t.check(ring.is_landed(), "the ring flashes when the slam lands")
	ring.free()

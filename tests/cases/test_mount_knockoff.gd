# STATUS: DONE
extends RefCounted
## A rider flying on a bird/dragon is shot (bow/crossbow) or hooked (sickle) out of the saddle and falls.

var _sim: Simulation
var _data: GameData

func _setup_pair(t: TestCtx, attacker_items: Dictionary, altitude: float, mount_type: String = "ember_drake", distance: float = 12.0) -> Dictionary:
	_data = GameData.new()
	t.check(_data.load_all(), "game data loads")
	_sim = Simulation.new(_data)
	_sim.add_player("a", "Archer")
	_sim.add_player("b", "Rider")
	_sim.world.flags["npcs"] = {}            # no start-area sanctuary: attackers inside one cannot hit
	_sim.world.structures.clear()
	var a: Dictionary = _sim.world.players["a"]
	var b: Dictionary = _sim.world.players["b"]
	var seed := _sim.world.world_seed
	var ground := TerrainSampler.height_at(seed, 0.0, 0.0)
	var gx := TerrainSampler.height_at(seed, distance, 0.0)
	a["pos"] = Vector3(distance, gx, 0.0)
	b["pos"] = Vector3(0.0, ground + altitude, 0.0)
	a["equip"] = attacker_items
	a["level"] = 10
	b["level"] = 10
	a["pvp"] = true
	b["pvp"] = true
	b["inv"] = {"saddle": 1}
	_sim.world.creatures["mount"] = {"id": "mount", "type": mount_type, "pos": b["pos"], "hp": 90.0, "max_hp": 90.0, "alive": true,
		"tamed": true, "owner": "b", "role": "mount", "tame_progress": 1.0, "stunned": false, "pet_stamina": 100.0, "mounted_by": "b"}
	b["mount_id"] = "mount"
	b["mount_can_fly"] = mount_type in ["ember_drake", "glacial_wyrm", "cinder_hawk"]
	b["hp"] = 120.0
	b["max_hp"] = 120.0
	_sim.drain_events()
	return {"a": a, "b": b, "ground": ground}

func _attack(t: TestCtx) -> Dictionary:
	var a: Dictionary = _sim.world.players["a"]
	var b: Dictionary = _sim.world.players["b"]
	a["level"] = 10
	b["level"] = 10
	a["pvp"] = true
	b["pvp"] = true
	a["attack_next_tick"] = 0
	return _sim.submit("a", {"type": Ids.CMD_ATTACK_PLAYER, "target_player": "b"})

func _event(events: Array, type: String) -> Dictionary:
	for ev in events:
		if str(ev.get("type", "")) == type: return ev
	return {}

func run(t: TestCtx) -> void:
	_test_crossbow_unseats(t)
	_test_sickle_unseats(t)
	_test_things_that_must_not_unseat(t)
	_test_fall_never_kills_and_remount_block(t)
	_test_math(t)
	_test_client_fall(t)

func _test_crossbow_unseats(t: TestCtx) -> void:
	var s := _setup_pair(t, {"weapon": "heavy_crossbow"}, 9.0)
	var b: Dictionary = s["b"]
	var ground: float = s["ground"]
	var r := _attack(t)
	t.check(bool(r.get("ok", false)), "a crossbow bolt reaches a rider 12 m away in the air: %s" % str(r))
	var evs := _sim.drain_events()
	t.eq(str(b.get("mount_id", "x")), "", "the rider is out of the saddle")
	t.check(not (_sim.world.creatures["mount"] as Dictionary).has("mounted_by"), "the mount has no rider any more")
	t.check(is_equal_approx((b["pos"] as Vector3).y, ground), "the host puts the rider on the ground (landing spot)")
	var fell := _event(evs, Ids.EVT_RIDER_UNSEATED)
	t.check(not fell.is_empty() and absf(float(fell["height"]) - 9.0) < 0.01, "a public rider_unseated event carries the fall height")
	t.check(float(fell.get("damage", 0.0)) > 0.0 and float(b["hp"]) < 120.0, "the fall hurts (%s)" % str(fell.get("damage", 0)))
	var dis := _event(evs, Ids.EVT_DISMOUNTED)
	t.check(not dis.is_empty() and not dis.has("to"), "others see the dismount")
	t.check(not _event(evs, Ids.EVT_PLAYER_TELEPORT).is_empty(), "the rider's client is moved to the landing spot")
	# The next grounded step from the landing spot is a legal move (it used to be a 9 m 'too_fast' jump).
	b["last_move_tick"] = _sim.world.tick - 2
	var step := Vector3(0.3, 0.0, 0.0)
	var np: Vector3 = (b["pos"] as Vector3) + step
	np.y = TerrainSampler.height_at(_sim.world.world_seed, np.x, np.z)
	var mv := _sim.submit("b", {"type": Ids.CMD_MOVE, "pos": np, "yaw": 0.0})
	t.check(bool(mv.get("ok", false)), "the fallen rider can walk on right away: %s" % str(mv))

func _test_sickle_unseats(t: TestCtx) -> void:
	var s := _setup_pair(t, {"tool": "stone_sickle"}, 6.0, "cinder_hawk", 5.0)
	var b: Dictionary = s["b"]
	var r := _attack(t)
	t.check(bool(r.get("ok", false)), "a sickle hooks a low rider within 7 m: %s" % str(r))
	t.eq(str(b.get("mount_id", "x")), "", "sickle unseats the hawk rider")
	var far := _setup_pair(t, {"tool": "stone_sickle"}, 6.0, "cinder_hawk", 14.0)
	var r2 := _attack(t)
	t.eq(str(r2.get("error", "")), "too_far", "a sickle cannot reach a rider 14 m away")
	t.eq(str((far["b"] as Dictionary).get("mount_id", "")), "mount", "and he stays in the saddle")

func _test_things_that_must_not_unseat(t: TestCtx) -> void:
	# Melee sword against a flying rider at arm's length: a normal hit, he stays mounted.
	var s := _setup_pair(t, {"weapon": "iron_sword"}, 4.0, "ember_drake", 1.5)
	var b: Dictionary = s["b"]
	var r := _attack(t)
	t.check(bool(r.get("ok", false)), "a sword still hits a flying rider next to it")
	t.eq(str(b.get("mount_id", "")), "mount", "but a sword does not unseat him")
	t.check(_event(_sim.drain_events(), Ids.EVT_RIDER_UNSEATED).is_empty(), "no unseat event for a melee hit")
	# A sword cannot reach 12 m (unchanged rule).
	_setup_pair(t, {"weapon": "iron_sword"}, 4.0, "ember_drake", 12.0)
	t.eq(str(_attack(t).get("error", "")), "too_far", "melee range is unchanged for far targets")
	# A rider on a GROUND mount is not 'in the air': shooting him is a normal hit.
	var g := _setup_pair(t, {"weapon": "heavy_crossbow"}, 0.0, "brown_horse", 10.0)
	var gb: Dictionary = g["b"]
	t.eq(str(_attack(t).get("error", "")), "too_far", "a crossbow still needs its normal reach for a ground rider (no unseat range)")
	t.eq(str(gb.get("mount_id", "")), "mount", "ground riders are not unseated")
	# A flying mount that is on the ground (landed) is not airborne either.
	var l := _setup_pair(t, {"weapon": "heavy_crossbow"}, 0.5, "ember_drake", 12.0)
	t.eq(str(_attack(t).get("error", "")), "too_far", "a landed dragon rider is not 'airborne'")
	t.eq(str((l["b"] as Dictionary).get("mount_id", "")), "mount", "he stays mounted")

func _test_fall_never_kills_and_remount_block(t: TestCtx) -> void:
	var s := _setup_pair(t, {"weapon": "heavy_crossbow"}, 12.0)
	var b: Dictionary = s["b"]
	b["hp"] = 60.0
	_attack(t)
	var hp_after: float = b["hp"]
	t.check(hp_after >= 1.0, "a fall alone does not kill (hp %s)" % str(hp_after))
	# The re-mount block: right after the fall the player cannot climb back on at once.
	var mount: Dictionary = _sim.world.creatures["mount"]
	mount["pos"] = b["pos"]
	var again := _sim.submit("b", {"type": Ids.CMD_MOUNT, "creature_id": "mount"})
	t.eq(str(again.get("error", "")), "mount_startled", "the mount is startled for a few seconds")
	for i in int(MountKnockoff.REMOUNT_BLOCK_S * Simulation.TICK_RATE) + 2: _sim.step()
	b["inv"] = {"saddle": 1}
	var ok_now := _sim.submit("b", {"type": Ids.CMD_MOUNT, "creature_id": "mount"})
	t.check(bool(ok_now.get("ok", false)), "after the block the rider can mount again: %s" % str(ok_now))

func _test_math(t: TestCtx) -> void:
	t.eq(MountKnockoff.fall_damage(1.0), 0.0, "a 1 m hop is free")
	t.check(MountKnockoff.fall_damage(10.0) > MountKnockoff.fall_damage(6.0), "higher falls hurt more")
	t.check(is_equal_approx(MountKnockoff.fall_time(4.9), 1.0), "a 4.9 m drop takes one second at 9.8 m/s^2")

func _test_client_fall(t: TestCtx) -> void:
	var view := PlayerView.new()
	view.setup("p9", "Faller", "female", "starter")
	view.play_fall(5.0)
	t.check(view.is_falling() and is_equal_approx(view.avatar.position.y, 0.0), "falling starts at the start of the animation")
	var landed := [false, false]
	view.landed.connect(func(hard: bool): landed[0] = true; landed[1] = hard)
	var top := 0.0
	var t_fall := 0.0
	var spin := 0.0
	while view.is_falling() and t_fall < 3.0:
		view._process(0.02)
		t_fall += 0.02
		top = maxf(top, view.avatar.position.y)
		spin = maxf(spin, absf(view.avatar.rotation.x))
	t.check(top > 4.0, "the avatar starts the fall high above the landing spot (%s)" % str(top))
	t.check(spin > 1.0, "the avatar tumbles while falling (%s rad)" % str(spin))
	t.check(absf(t_fall - MountKnockoff.fall_time(5.0)) < 0.12, "the fall takes the same time the host computes (%s s)" % str(t_fall))
	t.check(landed[0] and landed[1], "landing from 5 m is a hard impact")
	t.check(is_equal_approx(view.avatar.position.y, 0.0) and view.avatar.rotation == Vector3.ZERO, "the avatar lands upright on the ground")
	view.free()

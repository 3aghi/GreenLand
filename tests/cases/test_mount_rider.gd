# STATUS: DONE
extends RefCounted
## A mounted player sits on the saddle: raised avatar, "ride" pose that survives locomotion updates, and back on foot after dismounting.

func run(t: TestCtx) -> void:
	_test_seat_height(t)
	_test_view_flow(t)
	_test_pose(t)
	_test_events_public(t)

func _test_seat_height(t: TestCtx) -> void:
	var horse := MountRider.seat_height(1.5)
	var drake := MountRider.seat_height(2.8)
	t.check(drake > horse, "a bigger mount carries its rider higher (%s vs %s)" % [str(drake), str(horse)])
	t.check(MountRider.seat_height(0.4) == 0.0, "a tiny mount never sinks the rider below the ground")
	t.check(MountRider.seat_height(50.0) <= MountRider.MAX_SEAT, "absurd sizes are capped")
	t.check(horse >= 0.0 and horse < 1.2, "a horse seat is plausible (%s m)" % str(horse))

func _test_view_flow(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "game data loads")
	var view := PlayerView.new()
	view.setup("p1", "Rider", "female", "starter")
	MountRider.sync(view, "ember_drake", data)
	t.check(view.mounted and view.animation.state == "ride", "mounting starts the ride pose")
	t.check(is_equal_approx(view.avatar.position.y, MountRider.seat_height(2.8)), "the avatar is lifted to the drake's saddle")
	t.check(view.name_tag.position.y > 2.25, "the name tag rises with the rider")
	# Locomotion updates (the view derives walk/run from displacement) must not knock the rider out of the saddle.
	view.position = Vector3(0, 0, 0)
	view._process(0.016)
	view.position = Vector3(0.4, 0, 0)
	view._process(0.016)
	t.eq(view.animation.state, "ride", "moving while mounted keeps the ride pose, not a walk cycle")
	MountRider.sync(view, "", data)
	t.check(not view.mounted and is_equal_approx(view.avatar.position.y, 0.0), "dismounting puts the avatar back on the ground")
	t.eq(view.animation.state, "idle", "dismounting returns to idle")
	t.check(is_equal_approx(view.name_tag.position.y, 2.25), "the name tag drops back")
	view.free()

func _thigh(view: PlayerView, side: String) -> Vector3:
	return (view.animation.parts.get("leg_" + side) as Node3D).rotation

func _test_pose(t: TestCtx) -> void:
	var view := PlayerView.new()
	view.setup("p2", "Rider2", "male", "starter")
	var rest_l := _thigh(view, "l")
	view.animation.set_state("ride", 0.0)
	for i in 30: view.animation.update(0.02)
	var seated := _thigh(view, "l")
	t.check(seated.x - rest_l.x > 0.7, "seated: the thigh points forward (%s)" % str(seated.x - rest_l.x))
	t.check(absf(seated.z - _thigh(view, "r").z) > 0.4, "seated: the knees are apart, mirrored left/right")
	var hand_rest: Vector3 = ((view.animation.parts.get("arm_r") as Node3D).rotation)
	t.check(hand_rest.x > 0.3, "the hands reach forward to the reins")
	view.animation.set_state("ride", 9.0)
	for i in 30: view.animation.update(0.02)
	var body_gallop := ((view.animation.parts.get("body") as Node3D).rotation.x)
	view.animation.set_state("ride", 0.0)
	for i in 30: view.animation.update(0.02)
	var body_still := ((view.animation.parts.get("body") as Node3D).rotation.x)
	t.check(body_gallop < body_still - 0.1, "at a gallop the rider leans forward (%s vs %s)" % [str(body_gallop), str(body_still)])
	view.free()

func _test_events_public(t: TestCtx) -> void:
	var data := GameData.new()
	data.load_all()
	var sim := Simulation.new(data)
	sim.add_player("rider", "Rider")
	var player: Dictionary = sim.world.players["rider"]
	var start := Vector3(0.0, TerrainSampler.height_at(sim.world.world_seed, 0.0, 0.0), 0.0)
	player["pos"] = start
	player["inv"] = {"saddle": 1}
	sim.world.creatures["horse"] = {"id": "horse", "type": "brown_horse", "pos": start + Vector3(1, 0, 0), "hp": 55.0, "max_hp": 55.0,
		"alive": true, "tamed": true, "owner": "rider", "role": "mount", "tame_progress": 1.0, "stunned": false}
	sim.drain_events()
	sim.submit("rider", {"type": Ids.CMD_MOUNT, "creature_id": "horse"})
	var evs := sim.drain_events()
	var mounted_public := false
	var stamina_private := false
	for ev in evs:
		if str(ev.get("type", "")) == Ids.EVT_MOUNTED: mounted_public = not ev.has("to")
		if str(ev.get("type", "")) == MountStamina.EVT: stamina_private = ev.has("to")
	t.check(mounted_public, "the mounted event is public so other players see the rider on the saddle")
	t.check(stamina_private, "the mount's stamina stays private to its rider")
	sim.submit("rider", {"type": Ids.CMD_DISMOUNT})
	var dismounted_public := false
	for ev in sim.drain_events():
		if str(ev.get("type", "")) == Ids.EVT_DISMOUNTED: dismounted_public = not ev.has("to")
	t.check(dismounted_public, "the dismounted event is public too")

extends RefCounted
## Regression checks for runtime transforms and boat movement on the far canonical islands.
## These are deterministic headless checks; they do not replace a real Android motion/render test.

func run(t: TestCtx) -> void:
	_test_player_locomotion_at_world_scale(t)
	_test_camera_follow_at_world_scale(t)
	_test_boat_travel_at_far_island(t)

func _test_player_locomotion_at_world_scale(t: TestCtx) -> void:
	var view := PlayerView.new()
	view.setup("far_walker", "Far Walker", "male", "starter")
	view.position = Vector3(56000.0, 12.0, -8000.0)
	view._process(1.0 / 60.0) # establish the baseline after the large initial placement

	for i in 40:
		view.position += Vector3(0.0, 0.0, -2.4 / 60.0)
		view._process(1.0 / 60.0)

	t.eq(view.animation.state, "walk", "small walking steps remain locomotion at 56 km from origin")
	t.check(view.current_move_speed() > 2.0 and view.current_move_speed() < 2.8,
		"far-world movement preserves the intended 2.4 m/s walk speed (%.3f)" % view.current_move_speed())
	view.free()

func _test_camera_follow_at_world_scale(t: TestCtx) -> void:
	var rig := CameraRig.new()
	var far_start := Vector3(56000.0, 18.0, -8000.0)
	rig.follow(far_start, 0.0, false)
	var far_target := far_start + Vector3(3.0, 0.0, -2.0)
	rig.follow(far_target, 0.0, false)
	rig._process(1.0 / 60.0)

	t.check(rig._smoothed.distance_to(far_start) > 0.0,
		"camera follow advances toward a target at far-world coordinates")
	t.check(rig._smoothed.distance_to(far_target) < far_start.distance_to(far_target),
		"camera smoothing converges without snapping at far-world coordinates")
	rig.free()

func _test_boat_travel_at_far_island(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "game data loads for far-island boat check")
	var sim := Simulation.new(data)
	sim.add_player("far_sailor", "Far Sailor")
	sim.step()

	var far_dock: Dictionary = {}
	var far_distance := -1.0
	for sid in sim.world.structures:
		var st: Dictionary = sim.world.structures[sid]
		if str(st.get("building_id", "")) != "boat_dock" or not bool(st.get("world_dock", false)):
			continue
		var p: Vector3 = st.get("pos", Vector3.ZERO)
		var d := Vector2(p.x, p.z).length()
		if d > far_distance:
			far_distance = d
			far_dock = st

	t.check(not far_dock.is_empty() and far_distance > 30000.0,
		"a world dock exists on a remote island beyond 30 km (%.0f m)" % far_distance)
	if far_dock.is_empty():
		return

	var player: Dictionary = sim.world.players["far_sailor"]
	player["pos"] = far_dock["pos"]
	var boarded := sim.submit("far_sailor", {"type": Ids.CMD_INTERACT, "structure_id": str(far_dock["id"])})
	t.check(bool(boarded.get("ok", false)), "far-island dock interaction boards the boat")
	t.eq(str(player.get("vehicle", "")), "boat", "far-island player enters boat mode")

	var land: Vector3 = far_dock["pos"]
	var sea: Vector3 = far_dock["sea_pos"]
	var direction := Vector3(sea.x - land.x, 0.0, sea.z - land.z).normalized()
	var target := sea + direction * 14.0
	target.y = Rules.BOAT_WATER_Y
	t.check(TerrainSampler.is_water(sim.world.world_seed, target.x, target.z),
		"far-island sailing target remains open water")
	for i in 40:
		sim.step()
	var moved := sim.submit("far_sailor", {"type": Ids.CMD_MOVE, "pos": target, "yaw": 0.0})
	t.check(bool(moved.get("ok", false)), "boat movement is accepted on the far side of the canonical world: %s" % str(moved))
	if bool(moved.get("ok", false)):
		t.check((player["pos"] as Vector3).distance_to(target) < 0.01,
			"authoritative boat position reaches the far-island target")

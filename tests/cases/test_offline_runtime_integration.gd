extends RefCounted
## End-to-end client presentation regression for the offline-first game.
## Exercises the real loopback session and touch/controller/view/camera chain.
## This automated check does not replace Android touch/render verification.

const PUMP_FRAMES := 12
const CONTROL_FRAMES := 12
const FRAME_DT := 1.0 / 60.0
const TEST_FINGER := 71

func run(t: TestCtx) -> void:
	_test_offline_control_view_camera_chain(t)

func _test_offline_control_view_camera_chain(t: TestCtx) -> void:
	var old_slot := Game.current_slot
	var old_blocked := UiKit.blocked
	var test_slot := "quill_runtime_chain"
	Game.stop()
	SaveSystem.delete_slot(test_slot)
	Game.current_slot = test_slot
	UiKit.blocked = false
	Game.start_single_player("Quill Runtime Integration")
	_pump_offline(PUMP_FRAMES)

	if Game.host == null or Game.client == null or not Game.client.connected:
		t.check(false, "offline loopback session connects before runtime integration")
		_restore_game(test_slot, old_slot, old_blocked)
		return

	var sim: Simulation = Game.host.sim
	var pid := Game.client.player_id
	if pid.is_empty() or not sim.world.players.has(pid):
		t.check(false, "offline loopback player exists before runtime integration")
		_restore_game(test_slot, old_slot, old_blocked)
		return

	var far_dock: Dictionary = _farthest_world_dock(sim.world.structures)
	t.check(not far_dock.is_empty(), "offline world contains a generated boat dock on a remote island")
	if far_dock.is_empty():
		_restore_game(test_slot, old_slot, old_blocked)
		return

	var safe_start := _find_safe_inland_position(sim, far_dock)
	t.check(bool(safe_start.get("found", false)), "remote island has a walkable point beyond its dock")
	if not bool(safe_start.get("found", false)):
		_restore_game(test_slot, old_slot, old_blocked)
		return

	var start: Vector3 = safe_start["pos"]
	var inward: Vector3 = safe_start["inward"]
	var seed := sim.world.world_seed
	var player: Dictionary = sim.world.players[pid]
	var facing := atan2(-inward.x, -inward.z)
	player["pos"] = start
	player["yaw"] = facing
	player["inv"] = {}
	player["vehicle"] = ""
	player["mount_id"] = ""
	var mirror_player: Dictionary = Game.client.mirror.players.get(pid, {}).duplicate(true)
	mirror_player["pos"] = start
	mirror_player["yaw"] = facing
	mirror_player["inv"] = {}
	mirror_player["vehicle"] = ""
	mirror_player["mount_id"] = ""
	Game.client.mirror.players[pid] = mirror_player
	Game.client.mirror.world_seed = seed

	var tree := Engine.get_main_loop() as SceneTree
	var root: Node = tree.current_scene if tree.current_scene != null else tree.root      # root itself is busy while the runner scene is _ready
	var view := PlayerView.new()
	root.add_child(view)
	view.setup(pid, "Quill Runtime Integration", str(player.get("gender", "male")), str(player.get("outfit", "starter")))
	view.global_position = start
	view.rotation.y = facing

	var rig := CameraRig.new()
	root.add_child(rig)
	rig.follow(start, facing, false)
	rig.snap_to_target()

	var joystick := TouchJoystick.new()
	root.add_child(joystick)
	joystick.size = root.get_viewport().get_visible_rect().size
	var touch_origin := joystick.base_center()
	var touch_start := InputEventScreenTouch.new()
	touch_start.index = TEST_FINGER
	touch_start.position = touch_origin
	touch_start.pressed = true
	joystick._input(touch_start)
	var touch_drag := InputEventScreenDrag.new()
	touch_drag.index = TEST_FINGER
	touch_drag.position = touch_origin + Vector2(0.0, -64.0)
	touch_drag.relative = Vector2(0.0, -64.0)
	joystick._input(touch_drag)
	t.check(joystick.value.length() > 0.5 and not joystick.sprint_latched,
		"real touch events produce a walking joystick vector without engaging sprint")

	var controller := PlayerController.new()
	root.add_child(controller)
	controller.bind(Game.client, rig, joystick, view)
	view._process(FRAME_DT) # establish the displacement baseline before movement

	for _frame in CONTROL_FRAMES:
		controller._process(FRAME_DT)
		view._process(FRAME_DT)
		rig._process(FRAME_DT)

	var travelled := Vector2(
		controller.predicted_position.x - start.x,
		controller.predicted_position.z - start.z
	).length()
	t.check(travelled > 0.3, "touch input drives real offline PlayerController movement on a far island (%.3f m)" % travelled)
	t.check(view.global_position.distance_to(controller.predicted_position) < 0.001,
		"PlayerView stays synchronized with the controller's predicted position")
	t.check(view.current_move_speed() > PlayerView.MOVE_START_SPEED,
		"real controller displacement activates PlayerView locomotion")
	t.eq(view.animation.state, "walk", "normal walking selects the walk animation, not run")
	t.check(rig._target.distance_to(controller.predicted_position) < 0.001,
		"CameraRig follows the same local prediction target")
	t.check(rig._smoothed.distance_to(controller.predicted_position) < start.distance_to(controller.predicted_position),
		"camera smoothing advances toward the moving far-world player")

	# Release the normal walking touch, then test fine movement through a fresh raw touch gesture.
	# This exercises the joystick's real radial response curve instead of assigning its output directly.
	var touch_end := InputEventScreenTouch.new()
	touch_end.index = TEST_FINGER
	touch_end.position = touch_origin + Vector2(0.0, -64.0)
	touch_end.pressed = false
	joystick._input(touch_end)
	var fine_touch_start := InputEventScreenTouch.new()
	fine_touch_start.index = TEST_FINGER
	fine_touch_start.position = touch_origin
	fine_touch_start.pressed = true
	joystick._input(fine_touch_start)
	var fine_offset := TouchJoystick.MOVE_DEADZONE + (1.0 - TouchJoystick.MOVE_DEADZONE) * 0.05
	var fine_touch_drag := InputEventScreenDrag.new()
	fine_touch_drag.index = TEST_FINGER
	fine_touch_drag.position = touch_origin + Vector2(0.0, -joystick.radius * fine_offset)
	fine_touch_drag.relative = fine_touch_drag.position - touch_origin
	joystick._input(fine_touch_drag)
	t.check(is_equal_approx(joystick.value.length(), 0.05),
		"real fine touch gesture produces five-percent post-deadzone joystick output")
	var fine_start := controller.predicted_position
	for _frame in CONTROL_FRAMES:
		controller._process(FRAME_DT)
	var fine_distance := Vector2(
		controller.predicted_position.x - fine_start.x,
		controller.predicted_position.z - fine_start.z
	).length()
	t.check(controller._moving, "small valid analog input activates the live movement loop")
	# Far-island coordinates (tens of km) have float32 steps of ~8 mm, so a ~3 mm/frame creep can quantise to zero: it must never overshoot.
	t.check(fine_distance < 0.04, "small analog input never produces a brisk displacement (%.4f m)" % fine_distance)

	joystick.cancel_touch()
	controller.free()
	joystick.free()
	rig.free()
	view.free()
	_restore_game(test_slot, old_slot, old_blocked)

func _farthest_world_dock(structures: Dictionary) -> Dictionary:
	var best: Dictionary = {}
	var best_distance := -1.0
	for sid in structures:
		var structure: Dictionary = structures[sid]
		if str(structure.get("building_id", "")) != "boat_dock" or not bool(structure.get("world_dock", false)):
			continue
		var pos: Vector3 = structure.get("pos", Vector3.ZERO)
		var distance := Vector2(pos.x, pos.z).length()
		if distance > best_distance:
			best_distance = distance
			best = structure
	return best

func _find_safe_inland_position(sim: Simulation, dock: Dictionary) -> Dictionary:
	var land: Vector3 = dock.get("pos", Vector3.ZERO)
	var sea: Vector3 = dock.get("sea_pos", land + Vector3.FORWARD)
	var inward := Vector3(land.x - sea.x, 0.0, land.z - sea.z).normalized()
	if inward.length_squared() < 0.5:
		return {"found": false}
	var seed := sim.world.world_seed
	for distance in [12.0, 16.0, 20.0, 24.0, 28.0, 32.0, 36.0, 40.0]:
		var point := land + inward * float(distance)
		if TerrainSampler.is_water(seed, point.x, point.z):
			continue
		if SolidObstacles.blocked(sim.world.structures, sim.world.nodes, point.x, point.z):
			continue
		point.y = TerrainSampler.height_at(seed, point.x, point.z)
		return {"found": true, "pos": point, "inward": inward}
	return {"found": false}

func _pump_offline(frames: int) -> void:
	for _frame in frames:
		if Game.host != null:
			Game.host.update(Simulation.TICK_DT)
		if Game.client != null:
			Game.client.transport.poll()

func _restore_game(test_slot: String, old_slot: String, old_blocked: bool) -> void:
	Game.stop()
	SaveSystem.delete_slot(test_slot)
	Game.current_slot = old_slot
	UiKit.blocked = old_blocked

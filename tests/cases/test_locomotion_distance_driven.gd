extends RefCounted
## Walk/run cycle follows real distance travelled (no foot sliding), amplitude follows stride,
## states cross-fade, and PlayerView animates itself from displacement (local AND remote players).

func run(t: TestCtx) -> void:
	_test_stride_math(t)
	_test_distance_drives_phase(t)
	_test_blend(t)
	_test_foot_clearance(t)
	_test_player_view(t)

func _test_stride_math(t: TestCtx) -> void:
	t.check(AnimationDriver.stride_for_speed(6.7) > AnimationDriver.stride_for_speed(4.6), "faster speed -> longer stride")
	t.check(AnimationDriver.stride_for_speed(0.0) >= 1.0, "stride has a sane minimum")
	t.check(AnimationDriver.stride_for_speed(100.0) <= 3.4, "stride has a sane maximum")
	var walk_swing := AnimationDriver.swing_for_stride(AnimationDriver.stride_for_speed(4.6))
	var run_swing := AnimationDriver.swing_for_stride(AnimationDriver.stride_for_speed(6.7))
	t.check(walk_swing > 0.5 and walk_swing < 1.0, "walk swing is a believable angle (%s)" % str(walk_swing))
	t.check(run_swing > walk_swing, "run swings further than walk")

func _make_driver() -> Array:
	var player := PlaceholderFactory.make("player", "p_loco")
	var drv := AnimationDriver.new()
	drv.bind(PlaceholderFactory.parts_of(player))
	return [player, drv]

func _test_distance_drives_phase(t: TestCtx) -> void:
	var made := _make_driver()
	var player: Node3D = made[0]
	var drv: AnimationDriver = made[1]
	var speed := 4.6
	var stride := AnimationDriver.stride_for_speed(speed)
	drv.set_state("walk", speed)
	# Travelling exactly one stride must complete exactly one leg cycle, however many frames it takes.
	var steps := 30
	var dt := stride / speed / float(steps)   # frame time that makes per-frame speed exactly `speed`
	for i in steps:
		drv.set_travel(stride / float(steps), speed)
		drv.update(dt)
	t.check(absf(drv._phase - TAU) < 0.2, "one stride of distance = one leg cycle (phase %s)" % str(drv._phase))

	# Standing still while 'walking' (e.g. blocked) must not advance the cycle.
	var before := drv._phase
	for i in 10:
		drv.set_travel(0.0, 0.0)
		drv.update(1.0 / 60.0)
	t.check(absf(drv._phase - before) < 0.0001, "no distance = no leg movement")

	# Same distance, different frame rate -> same phase (frame-rate independent).
	var a := _make_driver()
	var b := _make_driver()
	var da: AnimationDriver = a[1]
	var db: AnimationDriver = b[1]
	da.set_state("walk", speed)
	db.set_state("walk", speed)
	for i in 60:
		da.set_travel(speed / 60.0, speed)
		da.update(1.0 / 60.0)
	for i in 20:
		db.set_travel(speed / 20.0, speed)
		db.update(1.0 / 20.0)
	t.check(absf(da._phase - db._phase) < 0.001, "phase depends on distance, not frame rate")
	(a[0] as Node3D).free()
	(b[0] as Node3D).free()
	player.free()

func _test_blend(t: TestCtx) -> void:
	var made := _make_driver()
	var player: Node3D = made[0]
	var drv: AnimationDriver = made[1]
	var leg := PlaceholderFactory.parts_of(player)["leg_l"] as Node3D
	drv.set_state("walk", 4.6)
	for i in 20:
		drv.set_travel(0.08, 4.6)
		drv.update(1.0 / 60.0)
	var walking_x := leg.rotation.x
	drv.set_state("idle", 0.0)
	drv.update(0.004)
	t.check(absf(leg.rotation.x - walking_x) < 0.15, "first frame after a state change stays close to the previous pose (no pop)")
	for i in 20:
		drv.update(1.0 / 60.0)
	t.check(absf(leg.rotation.x) < 0.001, "blend finishes at the idle pose")
	player.free()

func _test_foot_clearance(t: TestCtx) -> void:
	var made := _make_driver()
	var player: Node3D = made[0]
	var driver: AnimationDriver = made[1]
	var parts: Dictionary = PlaceholderFactory.parts_of(player)
	var left_leg := parts.get("leg_l") as Node3D
	var right_leg := parts.get("leg_r") as Node3D
	var body := parts.get("body") as Node3D
	var left_rest := left_leg.position
	var right_rest := right_leg.position
	var body_rest := body.position
	driver.set_state("walk", 4.6)
	driver.set_travel(0.04, 4.6)
	driver.update(1.0 / 60.0)
	t.check(left_leg.position.y > 0.0 or right_leg.position.y > 0.0, "walk cycle lifts the swinging foot")
	t.check(body.position.y > 0.0, "walk cycle adds a small body bounce")
	var lift_before_idle := maxf(left_leg.position.y, right_leg.position.y)
	driver.set_state("idle", 0.0)
	driver.update(1.0 / 60.0)
	var lift_after_transition := maxf(left_leg.position.y, right_leg.position.y)
	t.check(lift_after_transition > lift_before_idle * 0.45, "foot clearance blends instead of snapping when stopping")
	for i in 24:
		driver.update(1.0 / 60.0)
	t.check(left_leg.position.distance_to(left_rest) < 0.0001 and right_leg.position.distance_to(right_rest) < 0.0001, "idle blend restores both feet to their rig rest positions")
	t.check(body.position.distance_to(body_rest) < 0.0001, "idle blend restores torso height")
	player.free()

func _test_player_view(t: TestCtx) -> void:
	var view := PlayerView.new()
	view.setup("p_view", "Walker", "male", "starter")
	view._process(1.0 / 60.0)
	t.eq(view.animation.state, "idle", "a still avatar idles")
	# Move at walking speed (the same code path serves remote players, which have no controller).
	for i in 40:
		view.position += Vector3(0, 0, -4.6 / 60.0)
		view._process(1.0 / 60.0)
	t.eq(view.animation.state, "walk", "moving at 4.6 m/s plays walk")
	t.check(view.current_move_speed() > 4.0, "measured speed is close to the real speed (%s)" % str(view.current_move_speed()))
	for i in 40:
		view.position += Vector3(0, 0, -6.7 / 60.0)
		view._process(1.0 / 60.0)
	t.eq(view.animation.state, "run", "moving at 6.7 m/s plays run")
	for i in 60:
		view._process(1.0 / 60.0)
	t.eq(view.animation.state, "idle", "stopping returns to idle")
	# A teleport (huge single-frame jump) is not locomotion.
	view.position += Vector3(500, 0, 0)
	view._process(1.0 / 60.0)
	t.eq(view.animation.state, "idle", "teleport does not trigger a sprint animation")
	view.free()

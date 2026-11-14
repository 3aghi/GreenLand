extends RefCounted
## Camera follow, input sensitivity and auto-recentre should behave consistently.

func run(t: TestCtx) -> void:
	var coarse := CameraRig.new()
	var fine := CameraRig.new()

	coarse.follow(Vector3.ZERO, 0.0, false)
	fine.follow(Vector3.ZERO, 0.0, false)
	coarse.follow(Vector3(10.0, 2.0, -4.0), 0.0, false)
	fine.follow(Vector3(10.0, 2.0, -4.0), 0.0, false)
	coarse._process(0.1)
	for i in 10:
		fine._process(0.01)
	t.check(coarse._smoothed.is_equal_approx(fine._smoothed), "camera position follow is frame-rate independent")

	coarse.follow(Vector3(10.0, 2.0, -4.0), PI * 0.5, true)
	fine.follow(Vector3(10.0, 2.0, -4.0), PI * 0.5, true)
	coarse._process(0.1)
	for i in 10:
		fine._process(0.01)
	t.check(absf(angle_difference(coarse.yaw, fine.yaw)) < 0.001, "camera auto-recentre is frame-rate independent")

	var normal := CameraRig.new()
	var reduced := CameraRig.new()
	normal.sensitivity_multiplier = 1.0
	reduced.sensitivity_multiplier = 0.5
	normal._touches[0] = Vector2.ZERO
	reduced._touches[0] = Vector2.ZERO
	var drag := InputEventScreenDrag.new()
	drag.index = 0
	drag.position = Vector2(100.0, 50.0)
	drag.relative = Vector2(100.0, 50.0)
	normal._unhandled_input(drag)
	reduced._unhandled_input(drag)
	t.check(absf(normal.yaw - reduced.yaw * 2.0) < 0.001, "camera drag respects sensitivity setting")
	t.check(absf((normal.pitch - 0.48) - (reduced.pitch - 0.48) * 2.0) < 0.001, "camera pitch drag respects sensitivity setting")

	# Reset the first finger after the drag assertion so the pinch fixture starts
	# from a known 100 px separation in both rigs.
	normal._touches[0] = Vector2.ZERO
	reduced._touches[0] = Vector2.ZERO
	normal._touches[1] = Vector2(100.0, 0.0)
	reduced._touches[1] = Vector2(100.0, 0.0)
	normal.distance = 7.2
	reduced.distance = 7.2
	normal._pinch_last = 100.0
	reduced._pinch_last = 100.0
	var pinch := InputEventScreenDrag.new()
	pinch.index = 1
	pinch.position = Vector2(120.0, 0.0)
	pinch.relative = Vector2(20.0, 0.0)
	normal._unhandled_input(pinch)
	reduced._unhandled_input(pinch)
	var normal_zoom := 7.2 - normal.distance
	var reduced_zoom := 7.2 - reduced.distance
	t.check(absf(normal_zoom - reduced_zoom * 2.0) < 0.001, "camera pinch zoom delta scales with sensitivity")

	coarse.follow(Vector3(3.0, 1.0, 7.0), 0.0, false)
	coarse.snap_to_target()
	t.check(coarse._smoothed.is_equal_approx(Vector3(3.0, 1.0, 7.0)), "snap_to_target immediately updates the follow pivot")

	coarse.free()
	fine.free()
	normal.free()
	reduced.free()

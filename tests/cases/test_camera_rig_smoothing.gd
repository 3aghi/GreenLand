extends RefCounted
## Camera follow and auto-recentre smoothing should be independent of frame rate.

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

	coarse.follow(Vector3(3.0, 1.0, 7.0), 0.0, false)
	coarse.snap_to_target()
	t.check(coarse._smoothed.is_equal_approx(Vector3(3.0, 1.0, 7.0)), "snap_to_target immediately updates the follow pivot")

	coarse.free()
	fine.free()

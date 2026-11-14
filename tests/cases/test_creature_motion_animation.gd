extends RefCounted
## Moving creatures should face their target and use locomotion animation without interrupting one-shots.

func run(t: TestCtx) -> void:
	var view := CreatureView.new()
	view.set_target(Vector3(0, 0, -5))
	view._process(0.016)
	t.eq(view.animation.state, "walk", "moving creature enters walk animation")
	t.check(absf(view.rotation.y) < 0.01, "creature facing forward -Z keeps zero yaw")

	view.set_target(view.position)
	view._process(0.016)
	t.eq(view.animation.state, "idle", "creature returns to idle on arrival")

	view.animation.set_state("attack", 1.0)
	view.set_target(Vector3(100, 0, 0))
	view._process(0.016)
	t.eq(view.animation.state, "attack", "movement does not interrupt attack one-shot")
	for i in 26:
		view._process(0.02)
	t.eq(view.animation.state, "walk", "creature resumes locomotion after one-shot completes")
	t.check(absf(view.rotation.y + PI * 0.5) < 0.05, "creature turns toward +X destination (yaw=%s)" % str(view.rotation.y))
	view.free()

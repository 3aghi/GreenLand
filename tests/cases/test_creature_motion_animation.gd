extends RefCounted
## Creature gait follows actual displacement, supports walk/run clips and preserves one-shot actions.

func run(t: TestCtx) -> void:
	var view := CreatureView.new()
	view.set_target(Vector3(0, 0, -5))
	view._process(0.016)
	t.eq(view.animation.state, "run", "fast creature movement selects run")
	t.check(view.animation._phase > 0.0, "run cycle advances from actual travelled distance")
	t.check(absf(view.rotation.y) < 0.01, "creature facing forward -Z keeps zero yaw")

	var phase_at_arrival := view.animation._phase
	view.set_target(view.position)
	view._process(0.016)
	t.eq(view.animation.state, "idle", "creature returns to idle on arrival")
	t.check(absf(view.animation._phase - phase_at_arrival) < 0.0001, "idle does not advance the locomotion phase")

	# A short, slow move uses the walk gait rather than the run/gallop clip.
	var slow := CreatureView.new()
	slow.set_target(Vector3(0, 0, -0.5))
	slow._process(0.1)
	t.eq(slow.animation.state, "walk", "slow creature movement selects walk")
	t.check(slow.animation._phase > 0.0, "walk cycle advances from measured travel")

	# One-shot actions remain authoritative while the creature continues moving.
	view.animation.set_state("attack", 1.0)
	var phase_before_action := view.animation._phase
	view.set_target(Vector3(1000, 0, 0))
	view._process(0.016)
	t.eq(view.animation.state, "attack", "movement does not interrupt attack one-shot")
	t.check(absf(view.animation._phase - phase_before_action) < 0.0001, "attack does not advance locomotion phase")
	for i in 26:
		view._process(0.02)
	t.eq(view.animation.state, "run", "creature resumes run after one-shot completes")
	t.check(absf(view.rotation.y + PI * 0.5) < 0.05, "creature turns toward +X destination (yaw=%s)" % str(view.rotation.y))
	var phase_after_action := view.animation._phase
	view._process(0.016)
	t.check(view.animation._phase > phase_after_action, "run cycle resumes after the one-shot")


	# Combat feedback uses the existing hurt/death clips instead of only a scale flash
	# or instantly hiding a defeated creature.
	var feedback := CreatureView.new()
	feedback.animation = AnimationDriver.new()
	feedback.play_hurt()
	t.eq(feedback.animation.state, "hurt", "creature damage starts the hurt one-shot")
	feedback.play_death()
	t.eq(feedback.animation.state, "death", "creature defeat starts the death pose")
	feedback._process(AnimationDriver.DEATH_TIME * 0.5)
	t.check(feedback.visible, "death pose remains visible during its first half")
	feedback._process(AnimationDriver.DEATH_TIME * 0.6)
	t.check(not feedback.visible, "creature hides after the death pose finishes")
	feedback.free()

	view.free()
	slow.free()

	# Owner bug: a creature that was just hit turns to face the player and used to keep facing it while fleeing.
	var flee := CreatureView.new()
	flee.face_toward(Vector3(0, 0, 5), true)        # the player stands behind it (+Z): it looks at the player
	flee.set_target(Vector3(0, 0, -6))              # and then runs away (-Z)
	for i in 10:
		flee._process(0.05)
	t.check(absf(wrapf(flee.rotation.y, -PI, PI)) < 0.8, "a fleeing creature turns to run instead of backing away (yaw=%s)" % str(flee.rotation.y))
	# but a creature that is attacking keeps looking at its target while it shuffles
	var fighter := CreatureView.new()
	fighter.face_toward(Vector3(0, 0, 5), true)
	fighter.animation.set_state("attack", 1.0)
	fighter.set_target(Vector3(0, 0, -0.5))
	fighter._process(0.016)
	t.check(absf(absf(wrapf(fighter.rotation.y, -PI, PI)) - PI) < 0.3, "an attacking creature keeps facing its target (yaw=%s)" % str(fighter.rotation.y))

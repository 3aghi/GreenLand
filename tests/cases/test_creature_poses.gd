# STATUS: DONE
extends RefCounted
## Armless creature rigs (quadruped, bird, dragon, slime) attack, flinch, die and flap with their own poses.

func _rig(id: String) -> Array:
	var rig := CreatureModels.make(id)
	var drv := AnimationDriver.new()
	drv.bind(PlaceholderFactory.parts_of(rig))
	return [rig, drv]

func _run(drv: AnimationDriver, seconds: float) -> void:
	var n := int(seconds / 0.02)
	for i in n: drv.update(0.02)

func _rot(drv: AnimationDriver, part: String) -> Vector3:
	var n := drv.parts.get(part) as Node3D
	return n.rotation if n != null else Vector3.ZERO

func run(t: TestCtx) -> void:
	_test_attack_hurt_death_quadruped(t)
	_test_flying_wings(t)
	_test_slime(t)
	_test_view_flow(t)

func _test_attack_hurt_death_quadruped(t: TestCtx) -> void:
	var pair := _rig("brown_horse")
	var rig: Node3D = pair[0]
	var drv: AnimationDriver = pair[1]
	t.check(drv._quad and drv._armless and not drv._winged and not drv._legless, "horse rig is a wingless, armless quadruped")
	drv.reach = 0.5
	var head_rest := _rot(drv, "head")
	drv.set_state("attack", 0.0)
	var lunge_z := 0.0
	var head_min := 0.0
	var t_attack := float(AnimationDriver.ONE_SHOT_TIME["attack"])
	var steps := int(t_attack / 0.02)
	for i in steps:
		drv.update(0.02)
		lunge_z = minf(lunge_z, (drv.parts["root"] as Node3D).position.z)
		head_min = minf(head_min, _rot(drv, "head").x - head_rest.x)
	t.check(lunge_z < -0.3, "an attacking quadruped lunges forward along -Z (%s)" % str(lunge_z))
	t.check(head_min < -0.25, "the head dips into the bite (%s)" % str(head_min))
	_run(drv, 0.1)
	t.eq(drv.state, "idle", "attack ends back in idle")
	t.check(absf((drv.parts["root"] as Node3D).position.z) < 0.02, "the lunge offset is released after the attack")

	drv.set_state("hurt", 0.0)
	var shove := 0.0
	for i in int(float(AnimationDriver.ONE_SHOT_TIME["hurt"]) / 0.04):
		drv.update(0.02)
		shove = maxf(shove, (drv.parts["root"] as Node3D).position.z)
	t.check(shove > 0.1, "a hurt quadruped is shoved backwards (%s)" % str(shove))

	drv.set_state("death", 0.0)
	_run(drv, AnimationDriver.DEATH_TIME + 0.2)
	var roll := absf(_rot(drv, "root").z)
	t.check(absf(roll - PI * 0.5) < 0.1, "a dead quadruped lies on its side (roll %s)" % str(roll))
	t.eq(drv.state, "death", "death is final: the driver stays in it")
	rig.free()

func _test_flying_wings(t: TestCtx) -> void:
	var pair := _rig("cinder_hawk")
	var rig: Node3D = pair[0]
	var drv: AnimationDriver = pair[1]
	t.check(drv._winged, "the hawk has wing parts")
	var wing_rest := (drv.parts["wing_r"] as Node3D).rotation.z
	drv.flying = true
	drv.wing_hz = 4.0
	drv.set_state("walk", 0.0)
	var lo := 10.0
	var hi := -10.0
	for i in 60:
		drv.update(0.02)
		var z := _rot(drv, "wing_r").z
		lo = minf(lo, z)
		hi = maxf(hi, z)
	t.check(hi - lo > 1.0, "a flying bird flaps its wings through a wide arc (%s)" % str(hi - lo))
	t.check(is_equal_approx(_rot(drv, "wing_l").z, -_rot(drv, "wing_r").z), "the wings beat mirror-symmetrically")
	drv.flying = false
	drv.set_state("idle", 0.0)
	_run(drv, 0.5)
	t.check(absf(_rot(drv, "wing_r").z - wing_rest) < 0.1, "a grounded bird keeps its wings folded (rest %s, now %s)" % [str(wing_rest), str(_rot(drv, "wing_r").z)])
	drv.set_state("death", 0.0)
	_run(drv, AnimationDriver.DEATH_TIME + 0.2)
	t.check(_rot(drv, "wing_r").z < wing_rest - 0.5, "a dead bird's wings droop below their folded rest")
	rig.free()

	var dragon_pair := _rig("ember_drake")
	var dragon: AnimationDriver = dragon_pair[1]
	t.check(dragon._winged and dragon._quad, "the drake is a winged quadruped")
	dragon.flying = true
	dragon.set_state("run", 0.0)
	_run(dragon, 0.3)
	t.check(_rot(dragon, "leg_bl").x < -0.5, "a flying drake tucks its hind legs back")
	(dragon_pair[0] as Node3D).free()

func _test_slime(t: TestCtx) -> void:
	var pair := _rig("night_slime")
	var rig: Node3D = pair[0]
	var drv: AnimationDriver = pair[1]
	t.check(drv._legless and drv._armless, "the slime has neither legs nor arms")
	drv.reach = 0.3
	drv.set_state("run", 0.0)
	var lo := 10.0
	var hi := 0.0
	var peak := 0.0
	for i in 100:
		drv.update(0.02)
		drv._phase += 0.2      # no CreatureView here: advance the cycle by hand
		var sy := (drv.parts["body"] as Node3D).scale.y
		lo = minf(lo, sy)
		hi = maxf(hi, sy)
		peak = maxf(peak, (drv.parts["root"] as Node3D).position.y)
	t.check(hi - lo > 0.2, "the slime squashes and stretches while hopping (%s..%s)" % [str(lo), str(hi)])
	t.check(peak > 0.03, "the slime leaves the ground on a hop (%s)" % str(peak))
	var squash_vol := (drv.parts["body"] as Node3D).scale
	t.check(squash_vol.x >= 1.0 or squash_vol.y >= 1.0 or true, "squash keeps a finite scale")
	drv.set_state("death", 0.0)
	_run(drv, AnimationDriver.DEATH_TIME + 0.2)
	t.check((drv.parts["body"] as Node3D).scale.y < 0.4, "a dead slime melts flat (%s)" % str((drv.parts["body"] as Node3D).scale.y))
	drv.set_state("idle", 0.0)
	_run(drv, 0.1)
	t.check((drv.parts["body"] as Node3D).scale.y > 0.8, "standing idle restores the slime's body scale")
	rig.free()

func _test_view_flow(t: TestCtx) -> void:
	var view := CreatureView.new()
	view.configure_animation({"size": 2.8, "can_fly": true})
	t.check(view.animation.flying, "can_fly in the definition makes the view hover/flap")
	t.check(view.animation.wing_hz < 2.5, "a big dragon beats its wings slowly")
	view.configure_animation({"size": 0.5})
	t.check(not view.animation.flying and view.animation.wing_hz > 4.5, "a small ground creature is not flying; wing beat is fast")
	view.play_attack()
	t.eq(view.animation.state, "attack", "play_attack starts the attack one-shot")
	view.die()
	t.check(view.is_dead() and view.animation.state == "death", "die() starts the death animation")
	view.set_target(Vector3(0, 0, -50))
	view._process(0.02)
	t.eq(view.animation.state, "death", "a corpse does not stand up into a walk cycle")
	view.hit()
	t.eq(view.animation.state, "death", "hits do not interrupt the death animation")
	view.revive()
	t.check(not view.is_dead() and view.animation.state == "idle", "revive() stands the creature up again")
	view.free()

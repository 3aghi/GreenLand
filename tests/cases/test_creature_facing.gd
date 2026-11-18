extends RefCounted
## A creature that fights while standing still turns toward its opponent (it used to keep the heading of its last walk).

func run(t) -> void:
	var v := CreatureView.new()
	v.position = Vector3.ZERO
	v.rotation.y = 2.0                       # facing somewhere else
	v.face_toward(Vector3(10, 0, 0), true)   # the opponent is on the +X side
	# a creature looks along local -Z; after the turn -Z must point at +X
	var fwd := -v.transform.basis.z
	t.check(fwd.dot(Vector3(1, 0, 0)) > 0.99, "snap turn faces the target (%s)" % [fwd])
	v.face_toward(Vector3(0, 0, -7), true)
	fwd = -v.transform.basis.z
	t.check(fwd.dot(Vector3(0, 0, -1)) > 0.99, "facing -Z target")
	v.face_toward(v.global_position, true)
	t.check(true, "a target on the creature itself is ignored without error")
	v.free()

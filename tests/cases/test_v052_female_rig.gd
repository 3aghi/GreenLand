extends RefCounted
## v052: the imported skinned female exposes the rig contract and drives bones from AnimationDriver parts.

func run(t: TestCtx) -> void:
	var ch := CharacterBuilder.build("female", "starter", {})
	t.check(ch != null, "female builds")
	var parts: Dictionary = ch.get_meta("parts")
	for k in ["root", "body", "head", "arm_l", "arm_r", "leg_l", "leg_r"]:
		t.check(parts.has(k), "female part %s" % k)
	if bool(ch.get_meta("imported", false)):
		var sync := ch.get_node_or_null("RigSync") as RigSync
		t.check(sync != null and sync.skeleton != null, "imported female has RigSync + skeleton")
		(parts["leg_l"] as Node3D).rotation.x = 0.5
		sync._process(0.0)
		var i := sync.skeleton.find_bone("leg_l")
		t.check(i >= 0 and not sync.skeleton.get_bone_pose_rotation(i).is_equal_approx(Quaternion.IDENTITY), "leg pivot drives leg bone")
	ch.free()

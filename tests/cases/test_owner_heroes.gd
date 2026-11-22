extends RefCounted
## The owner's four characters: registry, defaults, GLB skeleton contract, outfit string round-trip, and an animation
## smoke test (walk / run / attack / death) that must keep every skinned bone finite.

const BONES := ["root", "pelvis", "spine", "chest", "neck", "head", "hair", "arm_l", "fore_l", "hand_l", "arm_r", "fore_r", "hand_r",
	"leg_l", "shin_l", "foot_l", "leg_r", "shin_r", "foot_r", "skirt_f", "skirt_b", "skirt_l", "skirt_r"]

func run(t) -> void:
	t.check(OwnerHeroes.ids().size() == 7, "seven heroes registered (kuro, yuna, mika, rin, hanieh + owner-supplied aria, selene)")
	t.check(OwnerHeroes.default_id("male") == "kuro" and OwnerHeroes.default_id("female") == "yuna", "defaults: Kuro male, Yuna female")
	t.check(OwnerHeroes.id_from_outfit("hero_mika") == "mika" and OwnerHeroes.id_from_outfit("starter") == "", "outfit id parsing")
	var dec := CharacterLook.decode(CharacterLook.encode(OwnerHeroes.outfit_for("rin"), {"hair_style": 1}))
	t.check(str(dec["outfit"]) == "hero_rin", "hero outfit survives the network string")
	for id in OwnerHeroes.ids():
		t.check(OwnerHeroes.available(id), "%s: glb is present" % id)
		var c := OwnerHeroes.build(id)
		t.check(c != null, "%s: builds" % id)
		if c == null: continue
		var skel := c.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		var missing := []
		var needed: Array = OwnerHeroes.VRM_MAP.values() if bool(OwnerHeroes.get_def(id).get("vrm", false)) else ["pelvis", "spine", "chest", "neck", "head", "arm_l", "fore_l", "hand_l", "arm_r", "fore_r", "hand_r", "leg_l", "shin_l", "foot_l", "leg_r", "shin_r", "foot_r"]
		for b in needed:
			if skel.find_bone(str(b)) < 0: missing.append(b)
		t.check(missing.is_empty(), "%s: all humanoid bones exist %s" % [id, missing])
		var mi := c.find_children("*", "MeshInstance3D", true, false)
		var tris := 0
		for m in mi:
			var mesh := (m as MeshInstance3D).mesh
			for sf in mesh.get_surface_count():
				tris += (mesh.surface_get_arrays(sf)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		t.check(tris > 20000 and (tris < 140000 or bool(OwnerHeroes.get_def(id).get("heavy", false))), "%s: mobile-friendly triangle count (%d)" % [id, tris])
		var parts := c.get_meta("parts") as Dictionary
		t.check(float(parts["_thigh_len"]) > 0.3 and float(parts["_shin_len"]) > 0.3, "%s: leg lengths read from the skeleton" % id)
		# animation smoke test
		var drv := AnimationDriver.new()
		drv.bind(parts)
		var ok := true
		for st in ["walk", "run", "attack", "gather", "hurt", "death", "idle"]:
			drv.set_state(st, 3.0 if st in ["walk", "run"] else 1.0)
			for i in 90:
				drv.set_travel(3.0 / 60.0, 3.0)
				drv.update(1.0 / 60.0)
				(c.get_node("RigSync") as Node)._process(1.0 / 60.0)
				for k in skel.get_bone_count():
					var o := (skel.get_bone_global_pose(k) as Transform3D).origin
					if not (is_finite(o.x) and is_finite(o.y) and is_finite(o.z)): ok = false
		t.check(ok, "%s: animations keep the skeleton finite" % id)
		c.free()

# STATUS: PARTIAL
# PHASE: 9
extends RefCounted
## The owner's four characters: registry, defaults, GLB skeleton contract, outfit string round-trip, and an animation
## smoke test (walk / run / attack / death) that must keep every skinned bone finite.

const BONES := ["root", "pelvis", "spine", "chest", "neck", "head", "hair", "arm_l", "fore_l", "hand_l", "arm_r", "fore_r", "hand_r",
	"leg_l", "shin_l", "foot_l", "leg_r", "shin_r", "foot_r", "skirt_f", "skirt_b", "skirt_l", "skirt_r"]

func run(t) -> void:
	t.check(OwnerHeroes.ids().size() == 4, "four owner heroes registered")
	t.check(OwnerHeroes.default_id("male") == "boy2" and OwnerHeroes.default_id("female") == "girl2", "defaults: Boy2 male, Girl2 female")
	t.check(OwnerHeroes.id_from_outfit("hero_golden_girl") == "golden_girl" and OwnerHeroes.id_from_outfit("starter") == "", "outfit id parsing")
	var boy_profile := OwnerHeroes.gait_profile("boy2")
	var girl_profile := OwnerHeroes.gait_profile("girl2")
	var gold_profile := OwnerHeroes.gait_profile("golden_girl")
	var bride_profile := OwnerHeroes.gait_profile("white_bride")
	t.check(float(boy_profile["walk_stride_scale"]) > float(girl_profile["walk_stride_scale"]), "Boy2 has a longer, firmer walking stride")
	t.check(float(boy_profile["pelvis_yaw_scale"]) < float(girl_profile["pelvis_yaw_scale"]), "Boy2 keeps the torso steadier than the female gait")
	t.check(float(boy_profile["chest_share"]) < float(girl_profile["chest_share"]) and float(boy_profile["arm_open_scale"]) < float(girl_profile["arm_open_scale"]), "Boy2 keeps chest/shoulders steadier and arms closer to the torso")
	t.check(float(gold_profile["skirt_sway"]) < float(girl_profile["skirt_sway"]) and float(bride_profile["skirt_sway"]) < float(girl_profile["skirt_sway"]), "long-dress heroes use restrained independent skirt motion")
	var dec := CharacterLook.decode(CharacterLook.encode(OwnerHeroes.outfit_for("white_bride"), {"hair_style": 1}))
	t.check(str(dec["outfit"]) == "hero_white_bride", "hero outfit survives the network string")
	for id in OwnerHeroes.ids():
		t.check(OwnerHeroes.available(id), "%s: glb is present" % id)
		var c := OwnerHeroes.build(id)
		t.check(c != null, "%s: builds" % id)
		if c == null: continue
		var skel := c.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		var missing := []
		for b in BONES:
			if skel.find_bone(b) < 0: missing.append(b)
		t.check(missing.is_empty(), "%s: all contract bones exist %s" % [id, missing])
		var mi := c.find_children("*", "MeshInstance3D", true, false)
		var tris := 0
		for m in mi:
			var arr := (m as MeshInstance3D).mesh.surface_get_arrays(0)
			tris += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		t.check(tris >= 80000 and tris <= 120000, "%s: mobile-friendly triangle count (%d)" % [id, tris])
		var hero_material: BaseMaterial3D = null
		if not mi.is_empty():
			hero_material = (mi[0] as MeshInstance3D).get_active_material(0) as BaseMaterial3D
		t.check(hero_material != null and hero_material.albedo_texture != null, "%s: 2K albedo texture is embedded" % id)
		t.check(hero_material != null and hero_material.normal_texture != null, "%s: high-to-low normal map is embedded" % id)
		if id == "golden_girl":
			t.check(hero_material != null and hero_material.metallic_texture != null, "Golden Lady: metallic map is embedded")
		var parts := c.get_meta("parts") as Dictionary
		t.check(float(parts["_thigh_len"]) > 0.3 and float(parts["_shin_len"]) > 0.3, "%s: leg lengths read from the skeleton" % id)
		t.check(parts.get("_gait_profile", {}) is Dictionary and not (parts.get("_gait_profile", {}) as Dictionary).is_empty(), "%s: character-specific gait profile is bound" % id)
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

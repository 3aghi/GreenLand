extends RefCounted
## Lyra (our base woman): loads, wears the separate ponytail, has jiggle bones driven by springs, and the skin tone slider re-tints only skin.

func run(t: TestCtx) -> void:
	t.check(OwnerHeroes.available("lyra"), "lyra.glb is present")
	var c := OwnerHeroes.build("lyra")
	t.check(c != null, "lyra builds")
	if c == null: return
	var skels := c.find_children("*", "Skeleton3D", true, false)
	t.check(not skels.is_empty(), "lyra has a skeleton")
	var sk := skels[0] as Skeleton3D
	for b in ["J_Sec_Breast_L", "J_Sec_Breast_R", "J_Sec_Butt_L", "J_Sec_Butt_R", "J_Sec_Hair_1", "J_Sec_Hair_4"]:
		t.check(sk.find_bone(b) >= 0, "bone " + b)
	t.check(c.find_child("Hair", true, false) != null, "ponytail attached")
	var sync := c.get_node("RigSync") as RigSync
	t.check(sync.springs.size() >= 8, "springs prepared (%d)" % sync.springs.size())
	t.check(OwnerHeroes.skin_tone_color(0.0).get_luminance() > OwnerHeroes.skin_tone_color(1.0).get_luminance() + 0.4, "skin tone slider runs light to dark")
	OwnerHeroes.apply_skin_tone(c, 1.0)
	var dark := false
	for mi in c.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		for s in m.mesh.get_surface_count():
			var mat := m.get_active_material(s) as BaseMaterial3D
			if mat != null and "_skin" in mat.resource_name and mat.albedo_color.get_luminance() < 0.15: dark = true
	t.check(dark, "apply_skin_tone darkens the skin material")
	# wardrobe: default look = bra + briefs; the bitmask adds/removes cosmetic garments; tone is per instance
	OwnerHeroes.apply_look(c, "lyra", CharacterLook.defaults("female"))
	var sk2 := c.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	t.check(sk2.get_node_or_null("G_bra_pushup") != null and sk2.get_node_or_null("G_briefs") != null, "default wear = bra + briefs")
	t.check(sk2.get_node_or_null("G_skirt_mini") == null, "skirt not worn by default")
	OwnerHeroes.apply_look(c, "lyra", {"wear": 4 | 2})
	t.check(sk2.get_node_or_null("G_skirt_mini") != null and sk2.get_node_or_null("G_top_crop") != null and sk2.get_node_or_null("G_briefs") == null, "wear bitmask swaps garments")
	var back := CharacterLook.decode(CharacterLook.encode("hero_lyra", {"tone": 80, "wear": 63}))["look"] as Dictionary
	t.check(int(back.get("wear", 0)) == 63 and int(back.get("tone", 0)) == 80, "tone + wear survive the look code")
	var c2 := OwnerHeroes.build("lyra")
	t.check(c2 != null, "second lyra builds")
	c.free()
	if c2 != null: c2.free()

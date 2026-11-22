# STATUS: DONE
# PHASE: 9
# DEPENDS: client/owner_heroes.gd, tools/autorig/autorig.gd
# SPEC: Hanieh is the owner's own model, auto-rigged: all 17 contract bones exist and the hero builds into a playable character.
extends RefCounted

func run(t: TestCtx) -> void:
	t.check(OwnerHeroes.available("hanieh"), "hanieh asset available")
	var scene := load(OwnerHeroes.path_of("hanieh")) as PackedScene
	t.check(scene != null, "hanieh scene loads")
	if scene == null: return
	var model := scene.instantiate()
	var sk: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	for c in OwnerHeroes.VRM_MAP:
		t.check(sk.find_bone(str(OwnerHeroes.VRM_MAP[c])) >= 0, "bone " + str(OwnerHeroes.VRM_MAP[c]))
	var skinned := 0
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		if (mi as MeshInstance3D).skin != null: skinned += 1
	t.check(skinned >= 2, "meshes are skinned")
	model.free()
	var ch := OwnerHeroes.build("hanieh")
	t.check(ch != null and ch.has_meta("parts"), "hanieh builds with animation parts")
	if ch != null: ch.free()

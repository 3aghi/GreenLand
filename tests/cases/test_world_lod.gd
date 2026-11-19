# STATUS: DONE
# PHASE: 7
extends RefCounted
## Distance LOD must switch the existing view between 3D and 2D without losing the near model.

func run(t: TestCtx) -> void:
	var baker_script := load("res://tools/bake_impostors.gd") as Script
	t.check(baker_script != null, "model-derived impostor baker script parses")
	var root := Node3D.new()
	var near_mesh := MeshInstance3D.new()
	root.add_child(near_mesh)
	var sprite := WorldLod.attach(root, "node", "oak_tree", 4.0)
	t.check(sprite != null, "world LOD creates a distant sprite")
	if sprite == null:
		root.free()
		return
	t.check(sprite.texture != null, "world LOD resolves its original silhouette texture")
	var near_root := root.get_node_or_null("Near3D") as Node3D
	t.check(near_root != null, "existing 3D container is preserved")
	if near_root == null:
		root.free()
		return
	t.check(near_root.get_child_count() == 1, "existing 3D child is preserved under the near container")
	WorldLod.update(root, 80.0, "medium")
	t.check(not near_root.visible and sprite.visible, "medium distance switches to the 2D impostor")
	WorldLod.update(root, 20.0, "medium")
	t.check(near_root.visible and not sprite.visible, "approaching restores the original 3D model")
	WorldLod.update(root, 150.0, "medium")
	t.check(not near_root.visible and not sprite.visible, "outer distance culls both representations")
	WorldLod.update(root, 90.0, "medium")
	t.check(not near_root.visible and sprite.visible, "returning inside cull radius restores impostor state")
	WorldLod.set_impostor_active(root, false)
	WorldLod.update(root, 90.0, "medium")
	t.check(not sprite.visible, "depleted resource can suppress only its distant impostor")
	WorldLod.set_impostor_active(root, true)
	WorldLod.update(root, 90.0, "medium")
	t.check(sprite.visible, "respawn restores the distant impostor")
	var front_frame := WorldLod.direction_frame(root, Vector3(0, 0, -10), 8)
	var rear_frame := WorldLod.direction_frame(root, Vector3(0, 0, 10), 8)
	t.eq(front_frame, 0, "baked frame zero faces the model front")
	t.eq(WorldLod.direction_frame(root, Vector3(-10, 0, -10), 8), 1, "next baked frame faces front-left")
	t.eq(WorldLod.direction_frame(root, Vector3(10, 0, -10), 8), 7, "last baked frame faces front-right")
	t.eq(rear_frame, 4, "opposite direction selects the rear frame")
	t.eq(WorldLod.direction_frame(root, Vector3.ZERO, 8), 0, "zero camera offset safely keeps the front frame")
	t.eq(WorldLod._specific_texture_path("creature", "grey_wolf"), "res://assets/impostors/models/creatures/grey_wolf.png", "creature atlases follow ModelOverride folder names")
	t.eq(WorldLod._specific_texture_path("node", "oak_tree"), "res://assets/impostors/models/plants/oak_tree.png", "plant atlases follow ModelOverride folder names")
	t.eq(WorldLod._specific_texture_path("structure", "beacon"), "res://assets/impostors/models/structures/beacon.png", "structure atlases follow ModelOverride folder names")
	t.eq(WorldLod._specific_texture_path("player", "local"), "", "player silhouettes keep the generic fallback until a rigged atlas is baked")
	var atlas_bounds := AABB(Vector3.ZERO, Vector3(1.0, 2.0, 0.5))
	t.check(is_equal_approx(WorldLod.model_atlas_span(atlas_bounds), 2.24), "runtime and baker share a stable orthographic atlas span")
	root.free()

extends RefCounted
## Repeated item previews reuse immutable primitive meshes without sharing per-instance materials.

func run(t: TestCtx) -> void:
	var box_size := Vector3(1.0, 2.0, 3.0)
	var box_a := ItemModelFactory._box_mesh(box_size)
	var box_b := ItemModelFactory._box_mesh(box_size)
	var box_other := ItemModelFactory._box_mesh(Vector3(1.0, 2.0, 4.0))
	t.check(box_a == box_b, "identical box dimensions reuse one mesh resource")
	t.check(box_a != box_other, "different box dimensions keep separate mesh resources")

	var sphere_a := ItemModelFactory._sphere_mesh(0.25)
	var sphere_b := ItemModelFactory._sphere_mesh(0.25)
	var sphere_other := ItemModelFactory._sphere_mesh(0.3)
	t.check(sphere_a == sphere_b, "identical sphere radius reuses one mesh resource")
	t.check(sphere_a != sphere_other, "different sphere radius keeps separate mesh resources")

	var cylinder_a := ItemModelFactory._cylinder_mesh(0.16, 0.48)
	var cylinder_b := ItemModelFactory._cylinder_mesh(0.16, 0.48)
	var cylinder_other := ItemModelFactory._cylinder_mesh(0.16, 0.35)
	t.check(cylinder_a == cylinder_b, "identical cylinder dimensions reuse one mesh resource")
	t.check(cylinder_a != cylinder_other, "different cylinder height keeps separate mesh resources")

	var iron_preview := ItemModelFactory.make("iron_ore", {"category": "material"})
	var copper_preview := ItemModelFactory.make("copper_ore", {"category": "material"})
	var iron_part := iron_preview.get_child(0) as MeshInstance3D
	var copper_part := copper_preview.get_child(0) as MeshInstance3D
	t.check(iron_part != null and copper_part != null, "ore previews build their first primitive")
	if iron_part != null and copper_part != null:
		t.check(iron_part.mesh == copper_part.mesh, "different item previews share matching geometry")
		t.check(iron_part.material_override != copper_part.material_override, "item preview colors remain instance-specific")

	# Previously generic cube fallbacks now have silhouettes that communicate their item role.
	var potion_preview := ItemModelFactory.make("health_potion", {"category": "consumable"})
	var feed_preview := ItemModelFactory.make("glacial_wyrm_feed", {"category": "feed"})
	var map_preview := ItemModelFactory.make("treasure_map", {"category": "quest"})
	var raft_preview := ItemModelFactory.make("raft", {"category": "vehicle"})
	var wall_preview := ItemModelFactory.make("wall_wood", {"category": "placeable"})
	t.check(potion_preview.get_child_count() >= 4, "consumables use a bottle silhouette")
	t.check(feed_preview.get_child_count() >= 3, "mount feed uses a tied pouch silhouette")
	t.check(map_preview.get_child_count() >= 4, "quest maps use a parchment scroll silhouette")
	t.check(raft_preview.get_child_count() >= 4, "vehicles use a multi-plank raft silhouette")
	t.check(wall_preview.get_child_count() >= 2, "placeables use a build-piece silhouette")

	potion_preview.free()
	feed_preview.free()
	map_preview.free()
	raft_preview.free()
	wall_preview.free()

	iron_preview.free()
	copper_preview.free()

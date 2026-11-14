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

	iron_preview.free()
	copper_preview.free()

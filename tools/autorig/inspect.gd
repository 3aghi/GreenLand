extends SceneTree
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var doc := GLTFDocument.new(); var st := GLTFState.new()
	print("load ", doc.append_from_file(a[0], st))
	var r := doc.generate_scene(st)
	_dump(r, 0)
	quit()
func _dump(n: Node, d: int) -> void:
	var s := "  ".repeat(d) + n.name + " [" + n.get_class() + "]"
	if n is Node3D: s += " pos=%s scale=%s rot=%s" % [(n as Node3D).position, (n as Node3D).scale, (n as Node3D).rotation_degrees]
	if n is MeshInstance3D:
		var m := (n as MeshInstance3D).mesh
		var aabb := (n as MeshInstance3D).get_aabb()
		s += " surfaces=%d aabb=%s" % [m.get_surface_count(), aabb]
		for i in m.get_surface_count():
			var ar := m.surface_get_arrays(i)
			s += " | s%d verts=%d" % [i, (ar[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()]
	print(s)
	for c in n.get_children(): _dump(c, d + 1)

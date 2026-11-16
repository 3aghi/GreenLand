# STATUS: PARTIAL
# PHASE: 9
extends SceneTree
## Export every triangle surface from an imported FBX scene into one aligned binary mesh.
## Layout (little endian): u32 vertex_count, u32 index_count, f32[3*n] positions,
## f32[3*n] normals, f32[2*n] UVs, i32[index_count].
## Usage: godot --headless --path <project> -s export_mesh.gd -- res://converted/Hero.glb /tmp/Hero.bin


## Compose local transforms without requiring SceneTree membership.
static func _transform_to_ancestor(node: Node3D, ancestor: Node) -> Transform3D:
	var result := Transform3D.IDENTITY
	var current: Node = node
	while current != null and current != ancestor:
		if current is Node3D:
			result = (current as Node3D).transform * result
		current = current.get_parent()
	return result

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		push_error("usage: -- <res://file.fbx> <out.bin>")
		quit(1)
		return
	var scene := load(args[0]) as PackedScene
	if scene == null:
		push_error("cannot load " + args[0])
		quit(1)
		return
	var model := scene.instantiate()
	var meshes: Array[Node] = []
	if model is MeshInstance3D:
		meshes.append(model)
	meshes.append_array(model.find_children("*", "MeshInstance3D", true, false))
	if meshes.is_empty():
		push_error("no mesh in " + args[0])
		model.free()
		quit(1)
		return

	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var surface_count := 0
	var model_root_transform := (model as Node3D).transform if model is Node3D else Transform3D.IDENTITY
	for node in meshes:
		var mi := node as MeshInstance3D
		if mi.mesh == null:
			continue
		var mesh_to_model := _transform_to_ancestor(mi, model)
		var xf := model_root_transform * mesh_to_model
		var normal_xf := xf.basis.inverse().transposed()
		for surface in mi.mesh.get_surface_count():
			if mi.mesh.surface_get_primitive_type(surface) != Mesh.PRIMITIVE_TRIANGLES:
				continue
			var arrays := mi.mesh.surface_get_arrays(surface)
			var v := arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
			if v.is_empty():
				continue
			var n := arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array
			var uv := arrays[Mesh.ARRAY_TEX_UV] as PackedVector2Array
			var idx := arrays[Mesh.ARRAY_INDEX] as PackedInt32Array
			var base := vertices.size()
			for i in v.size():
				vertices.append(xf * v[i])
				var normal := normal_xf * n[i] if n.size() == v.size() else Vector3.UP
				normals.append(normal.normalized())
				uvs.append(uv[i] if uv.size() == v.size() else Vector2.ZERO)
			if idx.is_empty():
				for i in range(0, v.size() - 2, 3):
					indices.append(base + i)
					indices.append(base + i + 1)
					indices.append(base + i + 2)
			else:
				for index in idx:
					indices.append(base + index)
			surface_count += 1

	if vertices.is_empty() or indices.is_empty():
		push_error("FBX has no indexed triangle surfaces: " + args[0])
		model.queue_free()
		quit(1)
		return

	var f := FileAccess.open(args[1], FileAccess.WRITE)
	if f == null:
		push_error("cannot open output " + args[1])
		model.queue_free()
		quit(1)
		return
	f.store_32(vertices.size())
	f.store_32(indices.size())
	var vb := PackedFloat32Array()
	var nb := PackedFloat32Array()
	var ub := PackedFloat32Array()
	for i in vertices.size():
		var p := vertices[i]
		var n := normals[i]
		var uv := uvs[i]
		vb.append(p.x); vb.append(p.y); vb.append(p.z)
		nb.append(n.x); nb.append(n.y); nb.append(n.z)
		ub.append(uv.x); ub.append(uv.y)
	f.store_buffer(vb.to_byte_array())
	f.store_buffer(nb.to_byte_array())
	f.store_buffer(ub.to_byte_array())
	f.store_buffer(indices.to_byte_array())
	f.close()
	print("exported ", args[1], " vertices=", vertices.size(), " triangles=", indices.size() / 3,
		" surfaces=", surface_count, " mesh_nodes=", meshes.size())
	model.free()
	quit(0)

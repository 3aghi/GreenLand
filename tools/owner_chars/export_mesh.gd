extends SceneTree
## Step 1 of tools/owner_chars/build_all.sh: loads an imported FBX (copied into a scratch project) and writes its single
## mesh as a flat binary the Python step reads.
## Layout (little endian): u32 vertex_count, u32 index_count, f32[3*n] positions, f32[3*n] normals, f32[2*n] uv, i32[index_count].
## Usage: godot --headless --path <scratch> -s export_mesh.gd -- res://models/Boy2.fbx /tmp/out/Boy2.bin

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
	var meshes := model.find_children("*", "MeshInstance3D", true, false)
	if meshes.is_empty():
		push_error("no mesh in " + args[0])
		quit(1)
		return
	var mi := meshes[0] as MeshInstance3D
	var arr := mi.mesh.surface_get_arrays(0)
	var v := arr[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var nrm := arr[Mesh.ARRAY_NORMAL] as PackedVector3Array
	var uv := arr[Mesh.ARRAY_TEX_UV] as PackedVector2Array
	var idx := arr[Mesh.ARRAY_INDEX] as PackedInt32Array
	var xf := mi.transform
	var f := FileAccess.open(args[1], FileAccess.WRITE)
	f.store_32(v.size())
	f.store_32(idx.size())
	var vb := PackedFloat32Array()
	var nb := PackedFloat32Array()
	for i in v.size():
		var p := xf * v[i]
		vb.append(p.x); vb.append(p.y); vb.append(p.z)
		var n := (xf.basis * nrm[i]).normalized() if nrm.size() == v.size() else Vector3.UP
		nb.append(n.x); nb.append(n.y); nb.append(n.z)
	f.store_buffer(vb.to_byte_array())
	f.store_buffer(nb.to_byte_array())
	var ub := PackedFloat32Array()
	for i in v.size():
		var u := uv[i] if uv.size() == v.size() else Vector2.ZERO
		ub.append(u.x); ub.append(u.y)
	f.store_buffer(ub.to_byte_array())
	f.store_buffer(idx.to_byte_array())
	f.close()
	print("exported ", args[1], " verts=", v.size(), " indices=", idx.size())
	model.free()
	quit(0)

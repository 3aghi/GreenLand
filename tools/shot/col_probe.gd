extends Node3D
## Pushes the hair springs to their extreme angles and counts hair VERTICES that end up inside the body table (beyond those already inside at rest).
## usage: godot --headless --path . res://tools/shot/col_probe.tscn
func _skinned(mi: MeshInstance3D, sk: Skeleton3D, surf: int = 1) -> PackedVector3Array:
	var arr := mi.mesh.surface_get_arrays(surf)
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var bs: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var ws: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var out := PackedVector3Array(); out.resize(vs.size())
	var n := bs.size() / vs.size()
	for i in vs.size():
		var p := Vector3.ZERO
		for k in n:
			var w := ws[i * n + k]
			if w <= 0.0: continue
			var bi := mi.skin.get_bind_bone(bs[i * n + k]) if mi.skin.get_bind_bone(bs[i * n + k]) >= 0 else sk.find_bone(mi.skin.get_bind_name(bs[i * n + k]))
			p += w * ((sk.get_bone_global_pose(bi) * mi.skin.get_bind_pose(bs[i * n + k])) * vs[i])
		out[i] = p
	return out
func _inside(sync: RigSync, pts: PackedVector3Array) -> PackedInt32Array:
	var grest := sync.skeleton.get_bone_global_rest(sync._chest)
	var inv := sync.skeleton.get_bone_global_pose(sync._chest).affine_inverse()
	var res := PackedInt32Array()
	for i in pts.size():
		if sync._body_inside(grest * (inv * pts[i]), 0.0): res.append(i)
	return res
func _ready() -> void:
	var ch := OwnerHeroes.build("lyra")
	add_child(ch)
	var sync := ch.get_node("RigSync") as RigSync
	var sk := sync.skeleton
	sync._process(0.016)
	var mi: MeshInstance3D = null
	for c in sk.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).skin != null and "hair" in str((c as MeshInstance3D).mesh.resource_name).to_lower() + c.name.to_lower(): mi = c
	if mi == null:
		for c in sk.get_children(): print("child ", c.name, " ", c.get_class())
		get_tree().quit(); return
	print("skin binds ", mi.skin.get_bind_count(), " first ", mi.skin.get_bind_bone(0), " ", mi.skin.get_bind_name(0), " mesh xf ", mi.transform, " skel ", mi.get_parent().name)
	var aa := mi.mesh.surface_get_arrays(1); print("sizes ", (aa[Mesh.ARRAY_VERTEX] as PackedVector3Array).size(), " ", (aa[Mesh.ARRAY_BONES] as PackedInt32Array).size(), " ", (aa[Mesh.ARRAY_WEIGHTS] as PackedFloat32Array).size(), " surfaces ", mi.mesh.get_surface_count(), " v0 ", (aa[Mesh.ARRAY_VERTEX] as PackedVector3Array)[0])
	var base := _inside(sync, _skinned(mi, sk))
	print("hair verts inside at rest: ", base.size())
	var baseset := {}
	for i in base: baseset[i] = true
	var worst := 0
	var p0 := _skinned(mi, sk)
	var lo := 0
	for i in p0.size():
		if p0[i].y < p0[lo].y: lo = i
	for sp in sync.springs:
		sp["x"] = Vector2(0.5, 0.0); sync._apply_spring(sp)
	print("tip vertex rest ", p0[lo], " posed ", _skinned(mi, sk)[lo])
	for sp in sync.springs:
		sp["x"] = Vector2.ZERO; sync._apply_spring(sp)
	for a in [-0.55, -0.3, 0.0, 0.3, 0.55]:
		for b in [-0.55, 0.0, 0.55]:
			for sp in sync.springs:
				sp["x"] = Vector2(a, b); sp["v"] = Vector2.ZERO
				sync._apply_spring(sp)
			var before := 0
			for i in _inside(sync, _skinned(mi, sk)):
				if not baseset.has(i): before += 1
			sync._resolve_collisions()
			var after := 0
			for i in _inside(sync, _skinned(mi, sk)):
				if not baseset.has(i): after += 1
			print("x=", a, " y=", b, " new verts inside before=", before, " after=", after)
			if a == 0.3 and b == 0.0:
				var pp := _skinned(mi, sk); var lo2 := Vector3(9, 9, 9); var hi2 := Vector3(-9, -9, -9)
				for i in _inside(sync, pp):
					if baseset.has(i): continue
					lo2 = lo2.min(pp[i]); hi2 = hi2.max(pp[i])
				print("   inside bbox ", lo2, hi2)
			worst = maxi(worst, after)
	for who in ["J_Sec_Lock", "J_Sec_Hair"]:
		for a in [-0.065, -0.05, 0.0, 0.03, 0.045]:
			for b in [-0.25, 0.0, 0.25]:
				for sp in sync.springs:
					sp["x"] = Vector2(a, b) if str(sp["name"]).begins_with(who) else Vector2.ZERO
					sync._apply_spring(sp)
				var c := 0
				for i in _inside(sync, _skinned(mi, sk)):
					if not baseset.has(i): c += 1
				print("ONLY ", who, " pitch=", a, " roll=", b, " inside=", c)
	print("WORST_AFTER ", worst)
	get_tree().quit()

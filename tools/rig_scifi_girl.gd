extends SceneTree
## One-off tool: bakes a skeleton + smooth skin weights into the imported static model.
## Run: godot --headless --path . -s res://tools/rig_scifi_girl.gd
## Output: res://assets/characters/scifi_girl_rigged.tscn (already fitted: height 1.74 m, feet on y=0, facing -Z).

const SRC := "res://assets/characters/scifi_girl.glb"   # keep the source glb under res:// while running this tool
const OUT := "res://assets/characters/scifi_girl_rigged.scn"
const HEIGHT := 1.74

# bone name, parent, rest position (character space)
const BONES := [
	["root", "", Vector3(0, 0.0, 0)],
	["pelvis", "root", Vector3(0, 0.90, 0)],
	["spine", "pelvis", Vector3(0, 0.95, 0)],
	["chest", "spine", Vector3(0, 1.15, 0)],
	["neck", "chest", Vector3(0, 1.45, 0)],
	["head", "neck", Vector3(0, 1.50, 0)],
	["arm_l", "chest", Vector3(-0.19, 1.40, 0)],
	["fore_l", "arm_l", Vector3(-0.27, 1.08, 0)],
	["arm_r", "chest", Vector3(0.19, 1.40, 0)],
	["fore_r", "arm_r", Vector3(0.27, 1.08, 0)],
	["leg_l", "root", Vector3(-0.09, 0.90, 0)],
	["shin_l", "leg_l", Vector3(-0.09, 0.47, 0)],
	["leg_r", "root", Vector3(0.09, 0.90, 0)],
	["shin_r", "leg_r", Vector3(0.09, 0.47, 0)],
]
# influence capsules: bone, a, b, radius
const CAPS := [
	["spine", Vector3(0, 0.88, 0), Vector3(0, 1.15, 0), 0.16],
	["chest", Vector3(0, 1.15, 0), Vector3(0, 1.42, 0), 0.17],
	["head", Vector3(0, 1.47, 0), Vector3(0, 1.70, 0), 0.115],
	["arm_l", Vector3(-0.19, 1.40, 0), Vector3(-0.27, 1.08, 0), 0.06],
	["fore_l", Vector3(-0.27, 1.08, 0), Vector3(-0.29, 0.66, 0), 0.05],
	["arm_r", Vector3(0.19, 1.40, 0), Vector3(0.27, 1.08, 0), 0.06],
	["fore_r", Vector3(0.27, 1.08, 0), Vector3(0.29, 0.66, 0), 0.05],
	["leg_l", Vector3(-0.09, 0.90, 0), Vector3(-0.09, 0.47, 0), 0.16],
	["shin_l", Vector3(-0.09, 0.47, 0), Vector3(-0.09, 0.0, 0), 0.075],
	["leg_r", Vector3(0.09, 0.90, 0), Vector3(0.09, 0.47, 0), 0.16],
	["shin_r", Vector3(0.09, 0.47, 0), Vector3(0.09, 0.0, 0), 0.075],
]

static func _seg_dist(p: Vector3, a: Vector3, b: Vector3) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.000001), 0.0, 1.0)
	return p.distance_to(a + ab * t)

func _init() -> void:
	var scene := load(SRC) as PackedScene
	var model := scene.instantiate() as Node3D
	# --- fit exactly like CharacterBuilder (excluding tiny helper quads) ---
	var meshes: Array = []
	var box := AABB(); var first := true
	for n in model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or mi.mesh.surface_get_array_len(0) <= 4: continue
		var xf := Transform3D.IDENTITY
		var cur: Node = mi
		while cur != null and cur != model:
			xf = (cur as Node3D).transform * xf
			cur = cur.get_parent()
		var bb := xf * mi.get_aabb()
		box = bb if first else box.merge(bb); first = false
		meshes.append([mi, xf])
	var k := HEIGHT / box.size.y
	model.scale = Vector3.ONE * k
	model.rotation.y = PI * 0.5
	var c := Vector3(box.position.x + box.size.x * 0.5, box.position.y, box.position.z + box.size.z * 0.5) * k
	model.position = -(model.basis * Vector3(c.x, c.y, c.z)) / 1.0
	model.position = -(model.basis * (Vector3(box.position.x + box.size.x * 0.5, box.position.y, box.position.z + box.size.z * 0.5)))
	var base := model.transform

	# --- skeleton ---
	var skel := Skeleton3D.new(); skel.name = "Skeleton3D"
	var idx := {}
	for b in BONES:
		var bi := skel.add_bone(str(b[0]))
		idx[str(b[0])] = bi
		var parent := str(b[1])
		var rest_pos: Vector3 = b[2]
		if parent != "":
			skel.set_bone_parent(bi, int(idx[parent]))
			var ppos: Vector3 = Vector3.ZERO
			for q in BONES:
				if str(q[0]) == parent: ppos = q[2]
			skel.set_bone_rest(bi, Transform3D(Basis.IDENTITY, rest_pos - ppos))
		else:
			skel.set_bone_rest(bi, Transform3D(Basis.IDENTITY, rest_pos))
	skel.reset_bone_poses()
	var root := Node3D.new(); root.name = "ScifiGirl"
	root.add_child(skel); skel.owner = root
	var skin := skel.create_skin_from_rest_transforms()

	var cap_bone: Array = []
	for cp in CAPS: cap_bone.append(int(idx[str(cp[0])]))
	var fallback := int(idx["spine"])
	var total := 0
	for entry in meshes:
		var mi: MeshInstance3D = entry[0]
		var xf: Transform3D = base * (entry[1] as Transform3D)
		var src: ArrayMesh = mi.mesh as ArrayMesh
		var out := ArrayMesh.new()
		for s in src.get_surface_count():
			var arr := src.surface_get_arrays(s)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
			var nv := verts.size()
			var nverts := PackedVector3Array(); nverts.resize(nv)
			var nnorm := PackedVector3Array()
			if norms.size() == nv: nnorm.resize(nv)
			var bones := PackedInt32Array(); bones.resize(nv * 4)
			var weights := PackedFloat32Array(); weights.resize(nv * 4)
			var nb := xf.basis.orthonormalized()
			for i in nv:
				var p := xf * verts[i]
				nverts[i] = p
				if nnorm.size() == nv: nnorm[i] = (nb * norms[i]).normalized()
				# weights from capsule surface distance
				var w0 := 0.0; var w1 := 0.0; var w2 := 0.0; var w3 := 0.0
				var b0 := fallback; var b1 := 0; var b2 := 0; var b3 := 0
				for ci in CAPS.size():
					var cp: Array = CAPS[ci]
					var d := maxf(_seg_dist(p, cp[1], cp[2]) - float(cp[3]), 0.0)
					var w := 1.0 / pow(d + 0.04, 2.0)
					var bi: int = cap_bone[ci]
					if w > w0: w3 = w2; b3 = b2; w2 = w1; b2 = b1; w1 = w0; b1 = b0; w0 = w; b0 = bi
					elif w > w1: w3 = w2; b3 = b2; w2 = w1; b2 = b1; w1 = w; b1 = bi
					elif w > w2: w3 = w2; b3 = b2; w2 = w; b2 = bi
					elif w > w3: w3 = w; b3 = bi
				var sum := w0 + w1 + w2 + w3
				if w0 > 0.0 and w1 > w0 * 0.02 == false: pass
				bones[i * 4] = b0; bones[i * 4 + 1] = b1; bones[i * 4 + 2] = b2; bones[i * 4 + 3] = b3
				weights[i * 4] = w0 / sum; weights[i * 4 + 1] = w1 / sum; weights[i * 4 + 2] = w2 / sum; weights[i * 4 + 3] = w3 / sum
			total += nv
			arr[Mesh.ARRAY_VERTEX] = nverts
			if nnorm.size() == nv: arr[Mesh.ARRAY_NORMAL] = nnorm
			arr[Mesh.ARRAY_TANGENT] = null
			arr[Mesh.ARRAY_BONES] = bones
			arr[Mesh.ARRAY_WEIGHTS] = weights
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			out.surface_set_material(out.get_surface_count() - 1, src.surface_get_material(s))
		var nmi := MeshInstance3D.new()
		nmi.name = mi.name
		nmi.mesh = out
		nmi.skin = skin
		skel.add_child(nmi)
		nmi.owner = root
		nmi.skeleton = NodePath("..")
		nmi.extra_cull_margin = 0.5
	var packed := PackedScene.new()
	packed.pack(root)
	var err := ResourceSaver.save(packed, OUT)
	print("rigged ", total, " verts -> ", OUT, " err=", err)
	quit()

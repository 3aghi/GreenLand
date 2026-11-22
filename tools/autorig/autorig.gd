# STATUS: DONE
# PHASE: 9
# DEPENDS: client/owner_heroes.gd
# SPEC: Offline auto-rigger for STATIC humanoid GLBs (T/A-pose, standing). Builds a VRM-named skeleton (J_Bip_*, identity rest
#   rotations, same convention as the bundled VRM heroes) and smooth skin weights (nearest bone segments, side-aware legs and arms,
#   rigid centre sash), then re-exports a skinned GLB that OwnerHeroes can load with `vrm: true`.
#   godot --headless --path . -s tools/autorig/autorig.gd -- in.glb out.glb [top_trim=0.0] [hair=r,g,b] [cut_horns_above=0.955]
#   hair=...      recolours the white/grey hair pixels of the head region of the base-colour texture (e.g. red for Hanieh)
#   cut_horns_above=f  deletes triangles above f*height near the head centre (horns)
# NOTE: godot --headless cannot render, but GLTFDocument export works headless.
extends SceneTree

const BONES := ["J_Bip_C_Hips", "J_Bip_C_Spine", "J_Bip_C_Chest", "J_Bip_C_Neck", "J_Bip_C_Head",
	"J_Bip_L_UpperArm", "J_Bip_L_LowerArm", "J_Bip_L_Hand", "J_Bip_R_UpperArm", "J_Bip_R_LowerArm", "J_Bip_R_Hand",
	"J_Bip_L_UpperLeg", "J_Bip_L_LowerLeg", "J_Bip_L_Foot", "J_Bip_R_UpperLeg", "J_Bip_R_LowerLeg", "J_Bip_R_Foot"]
const PARENT := {"J_Bip_C_Hips": "", "J_Bip_C_Spine": "J_Bip_C_Hips", "J_Bip_C_Chest": "J_Bip_C_Spine", "J_Bip_C_Neck": "J_Bip_C_Chest",
	"J_Bip_C_Head": "J_Bip_C_Neck", "J_Bip_L_UpperArm": "J_Bip_C_Chest", "J_Bip_L_LowerArm": "J_Bip_L_UpperArm", "J_Bip_L_Hand": "J_Bip_L_LowerArm",
	"J_Bip_R_UpperArm": "J_Bip_C_Chest", "J_Bip_R_LowerArm": "J_Bip_R_UpperArm", "J_Bip_R_Hand": "J_Bip_R_LowerArm",
	"J_Bip_L_UpperLeg": "J_Bip_C_Hips", "J_Bip_L_LowerLeg": "J_Bip_L_UpperLeg", "J_Bip_L_Foot": "J_Bip_L_LowerLeg",
	"J_Bip_R_UpperLeg": "J_Bip_C_Hips", "J_Bip_R_LowerLeg": "J_Bip_R_UpperLeg", "J_Bip_R_Foot": "J_Bip_R_LowerLeg"}

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var trim := float(a[2]) if a.size() > 2 else 0.0
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_file(a[0], st) != OK: push_error("load failed"); quit(1); return
	var scene := doc.generate_scene(st)
	var meshes: Array = []
	_collect(scene, scene, meshes)
	# 1. bake every mesh into scene space (Y up) so the skeleton can live at the origin
	var baked: Array = []
	var lo := Vector3(1e9, 1e9, 1e9)
	var hi := Vector3(-1e9, -1e9, -1e9)
	for m in meshes:
		var mi: MeshInstance3D = m
		var t := _xf(scene, mi)
		var surfs: Array = []
		for s in mi.mesh.get_surface_count():
			var ar := mi.mesh.surface_get_arrays(s)
			var vs: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]
			var ns: PackedVector3Array = ar[Mesh.ARRAY_NORMAL] if ar[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
			var nb := t.basis.inverse().transposed()
			for i in vs.size():
				vs[i] = t * vs[i]
				lo = lo.min(vs[i]); hi = hi.max(vs[i])
				if i < ns.size(): ns[i] = (nb * ns[i]).normalized()
			ar[Mesh.ARRAY_VERTEX] = vs
			if ns.size() > 0: ar[Mesh.ARRAY_NORMAL] = ns
			ar[Mesh.ARRAY_TANGENT] = null
			surfs.append({"arrays": ar, "mat": mi.mesh.surface_get_material(s)})
		baked.append({"name": mi.name, "surfs": surfs})
	var H := (hi.y - lo.y) - trim
	for extra in a.slice(3):
		if extra.begins_with("hair="): _recolor_hair(baked, lo.y, H, extra.substr(5).split_floats(","))
		if extra.begins_with("cut_horns_above="): _cut_horns(baked, lo.y, H, (lo.x + hi.x) * 0.5, float(extra.substr(16)))
	var y0 := lo.y
	var cx := (lo.x + hi.x) * 0.5
	var cz := (lo.z + hi.z) * 0.5
	print("bounds ", lo, hi, " H=", H)
	# 2. joint positions (fractions of the body height; arm tip measured from the mesh)
	var P := {}
	var tip_x := 0.0
	var tip_y := 0.0
	for b in baked:
		for sf in b["surfs"]:
			for v in (sf["arrays"][Mesh.ARRAY_VERTEX] as PackedVector3Array):
				if v.y - y0 > 0.45 * H and absf(v.x - cx) > absf(tip_x): tip_x = v.x - cx; tip_y = v.y
	var sx := signf(tip_x)
	P["J_Bip_C_Hips"] = Vector3(cx, y0 + 0.52 * H, cz)
	P["J_Bip_C_Spine"] = Vector3(cx, y0 + 0.58 * H, cz)
	P["J_Bip_C_Chest"] = Vector3(cx, y0 + 0.68 * H, cz)
	P["J_Bip_C_Neck"] = Vector3(cx, y0 + 0.81 * H, cz)
	P["J_Bip_C_Head"] = Vector3(cx, y0 + 0.86 * H, cz)
	var shoulder := Vector3(0.10 * H, y0 + 0.79 * H, cz)
	var tip := Vector3(absf(tip_x), tip_y, cz)
	for side in ["L", "R"]:
		var s := 1.0 if side == "L" else -1.0   # L = character's left = +X when it faces +Z; the pipeline flips per hero
		var sh := Vector3(cx + s * shoulder.x * sx, shoulder.y, cz)
		var tp := Vector3(cx + s * tip.x * sx, tip.y, cz)
		P["J_Bip_%s_UpperArm" % side] = sh
		P["J_Bip_%s_LowerArm" % side] = sh.lerp(tp, 0.48)
		P["J_Bip_%s_Hand" % side] = sh.lerp(tp, 0.88)
		P["J_Bip_%s_UpperLeg" % side] = Vector3(cx + s * 0.055 * H, y0 + 0.50 * H, cz)
		P["J_Bip_%s_LowerLeg" % side] = Vector3(cx + s * 0.055 * H, y0 + 0.27 * H, cz)
		P["J_Bip_%s_Foot" % side] = Vector3(cx + s * 0.055 * H, y0 + 0.055 * H, cz)
	# 3. skeleton (identity rest rotations like VRM)
	var skel := Skeleton3D.new()
	skel.name = "Skeleton3D"
	for i in BONES.size():
		skel.add_bone(BONES[i])
	for i in BONES.size():
		var par := str(PARENT[BONES[i]])
		var pi := skel.find_bone(par) if par != "" else -1
		skel.set_bone_parent(i, pi)
		var off: Vector3 = P[BONES[i]] - (P[par] if par != "" else Vector3.ZERO)
		skel.set_bone_rest(i, Transform3D(Basis(), off))
	skel.reset_bone_poses()
	# 4. segments for weighting: bone -> [a, b, radius]
	var seg := {
		"J_Bip_C_Hips": [P["J_Bip_C_Hips"], P["J_Bip_C_Spine"], 0.085 * H], "J_Bip_C_Spine": [P["J_Bip_C_Spine"], P["J_Bip_C_Chest"], 0.08 * H],
		"J_Bip_C_Chest": [P["J_Bip_C_Chest"], P["J_Bip_C_Neck"], 0.09 * H], "J_Bip_C_Neck": [P["J_Bip_C_Neck"], P["J_Bip_C_Head"], 0.03 * H],
		"J_Bip_C_Head": [P["J_Bip_C_Head"], P["J_Bip_C_Head"] + Vector3(0, 0.14 * H, 0), 0.075 * H]}
	for side in ["L", "R"]:
		seg["J_Bip_%s_UpperArm" % side] = [P["J_Bip_%s_UpperArm" % side], P["J_Bip_%s_LowerArm" % side], 0.025 * H]
		seg["J_Bip_%s_LowerArm" % side] = [P["J_Bip_%s_LowerArm" % side], P["J_Bip_%s_Hand" % side], 0.022 * H]
		seg["J_Bip_%s_Hand" % side] = [P["J_Bip_%s_Hand" % side], P["J_Bip_%s_Hand" % side].lerp(Vector3(cx + (1.0 if side == "L" else -1.0) * tip.x * sx, tip.y, cz), 3.0), 0.02 * H]
		seg["J_Bip_%s_UpperLeg" % side] = [P["J_Bip_%s_UpperLeg" % side], P["J_Bip_%s_LowerLeg" % side], 0.045 * H]
		seg["J_Bip_%s_LowerLeg" % side] = [P["J_Bip_%s_LowerLeg" % side], P["J_Bip_%s_Foot" % side], 0.035 * H]
		seg["J_Bip_%s_Foot" % side] = [P["J_Bip_%s_Foot" % side], P["J_Bip_%s_Foot" % side] + Vector3(0, -0.04 * H, 0.05 * H), 0.04 * H]
	# 5. weights
	var out := Node3D.new()
	out.name = "AutoRig"
	out.add_child(skel)
	for b in baked:
		var mesh := ArrayMesh.new()
		for sf in b["surfs"]:
			var ar: Array = sf["arrays"]
			var vs: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]
			var bones := PackedInt32Array(); bones.resize(vs.size() * 4)
			var wts := PackedFloat32Array(); wts.resize(vs.size() * 4)
			for i in vs.size():
				var w := _weights(vs[i], seg, cx, H, y0, P)
				var k := 0
				for e in w:
					bones[i * 4 + k] = int(e[0]); wts[i * 4 + k] = float(e[1]); k += 1
				for r in range(k, 4): bones[i * 4 + r] = 0; wts[i * 4 + r] = 0.0
			ar[Mesh.ARRAY_BONES] = bones
			ar[Mesh.ARRAY_WEIGHTS] = wts
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar)
			mesh.surface_set_material(mesh.get_surface_count() - 1, sf["mat"])
		var mi := MeshInstance3D.new()
		mi.name = str(b["name"])
		mi.mesh = mesh
		skel.add_child(mi)
		mi.skeleton = NodePath("..")
		mi.skin = skel.create_skin_from_rest_transforms()
	var st2 := GLTFState.new()
	var d2 := GLTFDocument.new()
	d2.append_from_scene(out, st2)
	var err := d2.write_to_filesystem(st2, a[1])
	print("wrote ", a[1], " err=", err)
	quit(0)

## Remove triangles above `frac` of the height and close to the vertical axis (horns).
func _cut_horns(baked: Array, y0: float, H: float, cx: float, frac: float) -> void:
	for b in baked:
		for sf in b["surfs"]:
			var ar: Array = sf["arrays"]
			var vs: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = ar[Mesh.ARRAY_INDEX]
			var keep := PackedInt32Array()
			for t in range(0, idx.size(), 3):
				var gone := true
				for k in 3:
					var v := vs[idx[t + k]]
					if not (v.y > y0 + frac * H and absf(v.x - cx) < 0.14 * H): gone = false
				if not gone: keep.append_array([idx[t], idx[t + 1], idx[t + 2]])
			print("horn cut: removed ", (idx.size() - keep.size()) / 3, " triangles")
			ar[Mesh.ARRAY_INDEX] = keep

## Paint the near-white (very low saturation) pixels of the head triangles' UV area with `col` (hair), keeping skin, eyes and lips.
func _recolor_hair(baked: Array, y0: float, H: float, col: PackedFloat64Array) -> void:
	var target := Color(col[0], col[1], col[2])
	for b in baked:
		for sf in b["surfs"]:
			var mat := sf["mat"] as BaseMaterial3D
			if mat == null or mat.albedo_texture == null: continue
			var img := mat.albedo_texture.get_image()
			if img == null: continue
			if img.is_compressed(): img.decompress()
			img.convert(Image.FORMAT_RGBA8)
			var w := img.get_width(); var h := img.get_height()
			var ar: Array = sf["arrays"]
			var vs: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]
			var uv: PackedVector2Array = ar[Mesh.ARRAY_TEX_UV]
			var idx: PackedInt32Array = ar[Mesh.ARRAY_INDEX]
			var done := {}
			var changed := 0
			for t in range(0, idx.size(), 3):
				var inside := true
				for k in 3:
					if vs[idx[t + k]].y < y0 + 0.74 * H: inside = false
				if not inside: continue
				var p0 := uv[idx[t]] * Vector2(w, h); var p1 := uv[idx[t + 1]] * Vector2(w, h); var p2 := uv[idx[t + 2]] * Vector2(w, h)
				var mn := p0.min(p1).min(p2).floor(); var mx := p0.max(p1).max(p2).ceil()
				for y in range(int(maxf(mn.y, 0)), int(minf(mx.y, h - 1)) + 1):
					for x in range(int(maxf(mn.x, 0)), int(minf(mx.x, w - 1)) + 1):
						var key := y * w + x
						if done.has(key): continue
						if not _in_tri(Vector2(x + 0.5, y + 0.5), p0, p1, p2): continue
						done[key] = true
						var c := img.get_pixel(x, y)
						if c.s < 0.09 and c.v > 0.22:
							var lum := c.v
							img.set_pixel(x, y, Color(target.r * lum, target.g * lum, target.b * lum, c.a)); changed += 1
			print("hair recolour: ", changed, " pixels")
			var tex := ImageTexture.create_from_image(img)
			var nm := mat.duplicate() as BaseMaterial3D
			nm.albedo_texture = tex
			sf["mat"] = nm

func _in_tri(p: Vector2, a: Vector2, b: Vector2, c: Vector2) -> bool:
	var d1 := (p.x - b.x) * (a.y - b.y) - (a.x - b.x) * (p.y - b.y)
	var d2 := (p.x - c.x) * (b.y - c.y) - (b.x - c.x) * (p.y - c.y)
	var d3 := (p.x - a.x) * (c.y - a.y) - (c.x - a.x) * (p.y - a.y)
	return not ((d1 < 0 or d2 < 0 or d3 < 0) and (d1 > 0 or d2 > 0 or d3 > 0))

func _weights(v: Vector3, seg: Dictionary, cx: float, H: float, y0: float, P: Dictionary) -> Array:
	var rel := v.x - cx
	var side := "L" if rel >= 0.0 else "R"
	var hip_y: float = P["J_Bip_C_Hips"].y
	# the centre sash / skirt panel between the legs follows the pelvis rigidly
	if absf(rel) < 0.05 * H and v.y < hip_y and v.y > y0 + 0.3 * H: return [[0, 1.0]]
	var cand: Array = []
	for name in seg:
		var n := str(name)
		if n.begins_with("J_Bip_L_") and side != "L" and absf(rel) > 0.012 * H: continue
		if n.begins_with("J_Bip_R_") and side != "R" and absf(rel) > 0.012 * H: continue
		if (n.contains("UpperArm") or n.contains("LowerArm") or n.contains("Hand")) and v.y < y0 + 0.42 * H: continue
		if (n.contains("Leg") or n.contains("Foot")) and v.y > hip_y + 0.04 * H: continue
		var s: Array = seg[n]
		var d := _seg_dist(v, s[0], s[1])
		var de := maxf(0.0, d - float(s[2]))
		cand.append([BONES.find(n), 1.0 / pow(de + 0.012 * H, 2.5)])
	cand.sort_custom(func(x, y): return x[1] > y[1])
	cand = cand.slice(0, 4)
	var sum := 0.0
	for c in cand: sum += c[1]
	for c in cand: c[1] = c[1] / sum
	return cand

func _seg_dist(p: Vector3, a: Vector3, b: Vector3) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-9), 0.0, 1.0)
	return p.distance_to(a + ab * t)

func _collect(n: Node, root: Node, out: Array) -> void:
	if n is MeshInstance3D: out.append(n)
	for c in n.get_children(): _collect(c, root, out)

func _xf(root: Node, node: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var n: Node = node
	while n != null and n != root:
		if n is Node3D: t = (n as Node3D).transform * t
		n = n.get_parent()
	return t

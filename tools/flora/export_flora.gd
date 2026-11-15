extends SceneTree
## Splits the CC-BY flora packs in source_assets/model_library/flora_cc_by into one ready-to-use GLB per plant.
## Usage: godot --headless --path . -s res://tools/flora/export_flora.gd
## Output: assets/models/flora/<id>.glb  (standing on y=0, centred, scaled to the height in SPECS, textures embedded)
## The standalone hero plants (dreamweaver, stylized flower, lotus) are copied as they are by the shell step, not here.

const SRC := "res://source_assets/model_library/flora_cc_by/"
const OUT := "res://assets/models/flora/"
const MAX_TEXTURE := 512   # px; keeps each exported plant small for mobile
const TEXTURE_SLOTS := ["albedo_texture", "normal_texture", "emission_texture", "roughness_texture", "metallic_texture", "ao_texture"]

# [output id, source file, node name in that file, target height in metres]
const SPECS := [
	["rose", "stylized_plant_pack.glb", "Object_2", 0.55],
	["ivy", "stylized_plant_pack.glb", "Object_3", 0.6],
	["broad_leaf", "stylized_plant_pack.glb", "Object_4", 0.5],
	["daisy", "stylized_plant_pack.glb", "Object_5", 0.45],
	["buttercup", "stylized_plant_pack.glb", "Object_6", 0.42],
	["sprout", "stylized_plant_pack.glb", "Object_7", 0.5],
	["spotted_mushroom", "nature_asset_pack_handpainted.glb", "group1_pasted__group_pasted__pasted__pCube2_pasted__pasted__polySurface1", 0.45],
	["teal_succulent", "nature_asset_pack_handpainted.glb", "polySurface9", 0.5],
	["rock_tall", "nature_asset_pack_handpainted.glb", "pCube3", 1.3],
	["rock_round", "nature_asset_pack_handpainted.glb", "pCube4", 0.6],
	["teal_pine", "nature_asset_pack_handpainted.glb", "polySurface10", 3.4],
	["amber_sunflower", "nature_asset_pack_handpainted.glb", "polySurface20", 0.85],
	["brown_mushrooms", "nature_asset_pack_handpainted.glb", "pSphere3", 0.55],
	["amethyst_bud", "nature_asset_pack_handpainted.glb", "pasted__polySurface24", 0.6],
	["lupine", "nature_asset_pack_handpainted.glb", "polySurface78", 0.9],
	["teal_tree", "nature_asset_pack_handpainted.glb", "polySurface12", 3.0],
	["pink_mushrooms", "nature_asset_pack_handpainted.glb", "pasted__polySurface79", 0.8],
	["red_lily", "low_poly_flower_bed.glb", "flowergroup", 0.45],
	["blue_lily", "low_poly_flower_bed.glb", "flowergroup1", 0.42],
	["glow_mushrooms", "low_poly_flower_bed.glb", "mushroom", 0.35],
	["tiny_flowers", "low_poly_flower_bed.glb", "little_flower", 0.14],
	["grass_tufts", "low_poly_flower_bed.glb", "grass", 0.22],
	["bed_leaf", "low_poly_flower_bed.glb", "plant1", 0.3],
	["fern", "low_poly_flower_bed.glb", "plant2", 0.45],
	["magenta_grass", "fantasy_collection/scene.gltf", "Plane_248", 0.6],
]

# standalone hero plants exported whole (animations kept): [output id, source file]
const WHOLE := [
	["ember_bloom", "dreamweaver_flower.glb"],
	["frost_bloom", "stylized_flower.glb"],
	["moon_lotus", "hand_painted_lotus_plant.glb"],
]

var _cache := {}

func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var done := 0
	for spec in SPECS:
		var root := _source(str(spec[1]))
		if root == null:
			print("MISSING source ", spec[1]); continue
		var node := root.find_child(str(spec[2]), true, false)
		if node == null:
			print("MISSING node ", spec[2]); continue
		var out := _extract(node, float(spec[3]))
		_shrink_textures(out)
		var state := GLTFState.new()
		var doc := GLTFDocument.new()
		doc.append_from_scene(out, state)
		var path := ProjectSettings.globalize_path(OUT + str(spec[0]) + ".glb")
		var err := doc.write_to_filesystem(state, path)
		print("%s -> %s (%s)" % [spec[0], "ok" if err == OK else "ERROR %d" % err, "%.0f KB" % (FileAccess.get_file_as_bytes(path).size() / 1024.0)])
		out.free()
		done += 1
	for w in WHOLE:
		var whole := _source(str(w[1]))
		if whole == null:
			print("MISSING source ", w[1]); continue
		_shrink_textures(whole)
		var wstate := GLTFState.new()
		var wdoc := GLTFDocument.new()
		wdoc.append_from_scene(whole, wstate)
		var wpath := ProjectSettings.globalize_path(OUT + str(w[0]) + ".glb")
		var werr := wdoc.write_to_filesystem(wstate, wpath)
		print("%s -> %s (%.0f KB, %d animations)" % [w[0], "ok" if werr == OK else "ERROR %d" % werr, FileAccess.get_file_as_bytes(wpath).size() / 1024.0, whole.find_children("*", "AnimationPlayer", true, false).size()])
		done += 1
	print("exported ", done, " of ", SPECS.size() + WHOLE.size())
	quit()

func _source(file: String) -> Node3D:
	if _cache.has(file): return _cache[file]
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(ProjectSettings.globalize_path(SRC + file), state) != OK:
		return null
	var root := doc.generate_scene(state) as Node3D
	_cache[file] = root
	return root

## Downsizes every texture used by the meshes under `root` (the CC-BY packs ship 2K+ textures).
func _shrink_textures(root: Node) -> void:
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var mesh := (mi as MeshInstance3D).mesh
		if mesh == null: continue
		for i in mesh.get_surface_count():
			var mat := mesh.surface_get_material(i) as BaseMaterial3D
			if mat == null: continue
			for slot in TEXTURE_SLOTS:
				var tex := mat.get(slot) as Texture2D
				if tex == null: continue
				var img := tex.get_image()
				if img == null or maxi(img.get_width(), img.get_height()) <= MAX_TEXTURE: continue
				if img.is_compressed(): img.decompress()
				var k := float(MAX_TEXTURE) / float(maxi(img.get_width(), img.get_height()))
				img.resize(maxi(1, int(img.get_width() * k)), maxi(1, int(img.get_height() * k)), Image.INTERPOLATE_LANCZOS)
				mat.set(slot, ImageTexture.create_from_image(img))

## World transform of a node inside a source scene (the scene is not in the tree while this script runs).
func _world(n: Node) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = n
	while cur != null:
		if cur is Node3D: xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf

## Copies every visible mesh under `node` into a fresh root with its full world transform baked in,
## then scales to `height`, centres on x/z and stands the lowest point on y=0.
func _extract(node: Node, height: float) -> Node3D:
	var out := Node3D.new()
	out.name = node.name
	var meshes: Array[MeshInstance3D] = []
	if node is MeshInstance3D: meshes.append(node)
	for m in node.find_children("*", "MeshInstance3D", true, false):
		meshes.append(m)
	var box := AABB()
	var first := true
	for mi in meshes:
		if not mi.visible: continue
		var dup := mi.duplicate() as MeshInstance3D
		out.add_child(dup)
		dup.transform = _world(mi)
		var tb := dup.transform * dup.get_aabb()
		box = tb if first else box.merge(tb)
		first = false
	var k := height / maxf(box.size.y, 0.0001)
	for c in out.get_children():
		var d := c as Node3D
		d.transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * k), Vector3(-(box.position.x + box.size.x * 0.5) * k, -box.position.y * k, -(box.position.z + box.size.z * 0.5) * k)) * d.transform
	return out

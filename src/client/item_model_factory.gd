# STATUS: DONE
# Procedural low-poly previews for inventory/world item assets.
# Every item receives a deterministic, swappable 3D stand-in; imported art can replace this API later.
class_name ItemModelFactory
extends RefCounted

static var _materials: Dictionary = {}
# Preview models are rebuilt as the selection changes, but their primitive geometry
# is immutable. Reuse identical meshes so each preview only allocates its nodes.
static var _box_meshes: Dictionary = {}
static var _sphere_meshes: Dictionary = {}
static var _cylinder_meshes: Dictionary = {}

static func _box_mesh(size: Vector3) -> BoxMesh:
	if _box_meshes.has(size):
		return _box_meshes[size] as BoxMesh
	var mesh := BoxMesh.new()
	mesh.size = size
	_box_meshes[size] = mesh
	return mesh

static func _sphere_mesh(radius: float) -> SphereMesh:
	if _sphere_meshes.has(radius):
		return _sphere_meshes[radius] as SphereMesh
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 8
	mesh.rings = 4
	_sphere_meshes[radius] = mesh
	return mesh

static func _cylinder_mesh(radius: float, height: float) -> CylinderMesh:
	var key := Vector2(radius, height)
	if _cylinder_meshes.has(key):
		return _cylinder_meshes[key] as CylinderMesh
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius * 0.8
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 6
	_cylinder_meshes[key] = mesh
	return mesh

static func _material(color: Color, metallic: bool = false) -> StandardMaterial3D:
	var key := color.to_html() + str(metallic)
	if _materials.has(key):
		return _materials[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.72
	mat.metallic = 0.55 if metallic else 0.0
	_materials[key] = mat
	return mat

static func _mesh(parent: Node3D, mesh: Mesh, color: Color, pos: Vector3, metallic: bool = false) -> void:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = _material(color, metallic)
	node.position = pos
	parent.add_child(node)

static func _box(parent: Node3D, size: Vector3, color: Color, pos: Vector3, metallic: bool = false) -> void:
	_mesh(parent, _box_mesh(size), color, pos, metallic)

static func _sphere(parent: Node3D, radius: float, color: Color, pos: Vector3) -> void:
	_mesh(parent, _sphere_mesh(radius), color, pos)

static func _cylinder(parent: Node3D, radius: float, height: float, color: Color, pos: Vector3, metallic: bool = false) -> void:
	_mesh(parent, _cylinder_mesh(radius, height), color, pos, metallic)

static func make(item_id: String, definition: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Item_" + item_id
	var category := str(definition.get("category", "material"))
	var hue := float(abs(item_id.hash()) % 360) / 360.0
	var base := Color.from_hsv(hue, 0.48, 0.82)
	var dark := base.darkened(0.3)
	if category in ["weapon", "tool"]:
		var held := HeldItemBuilder.build(item_id, definition)
		if held != null:
			root.add_child(held)
			return root
	if category == "food":
		_build_food(root, item_id, base, dark)
	elif category == "seed":
		_sphere(root, 0.13, base, Vector3.ZERO)
		_sphere(root, 0.09, dark, Vector3(0.12, 0.02, 0.04))
	elif category == "armor":
		# torso plate
		_box(root, Vector3(0.44, 0.50, 0.20), base, Vector3(0, 0.10, 0), true)
		# waist band
		_box(root, Vector3(0.48, 0.08, 0.22), dark, Vector3(0, -0.18, 0), true)
		# shoulders
		_box(root, Vector3(0.14, 0.16, 0.18), base.lightened(0.15), Vector3(-0.30, 0.28, 0), true)
		_box(root, Vector3(0.14, 0.16, 0.18), base.lightened(0.15), Vector3(0.30, 0.28, 0), true)
		# collar
		_box(root, Vector3(0.22, 0.08, 0.16), dark, Vector3(0, 0.38, 0.02), true)
		# chest highlight ridge
		_box(root, Vector3(0.12, 0.28, 0.04), base.lightened(0.25), Vector3(0, 0.12, -0.10), true)
	elif category == "currency":
		_cylinder(root, 0.24, 0.07, Color("#E8BE55"), Vector3.ZERO, true)
		_cylinder(root, 0.15, 0.075, Color("#F7D77D"), Vector3(0, 0.02, 0), true)
	elif category == "ammo":
		_build_ammo(root, item_id, base, dark)
	elif category == "consumable":
		_build_consumable(root, item_id, base, dark)
	elif category == "feed":
		_build_feed(root, item_id, base, dark)
	elif category == "quest":
		_build_quest_item(root, item_id, base)
	elif category == "placeable":
		_build_placeable(root, item_id, base, dark)
	elif category == "vehicle":
		_build_vehicle(root, item_id, base, dark)
	else:
		_build_material(root, item_id, base, dark)
	return root

## Distinct silhouettes for the current food catalogue: fish, cooked meals, fruit and drinks.
static func _build_food(root: Node3D, item_id: String, base: Color, dark: Color) -> void:
	if item_id.contains("fish") or item_id in ["thunderfin", "glassfin", "moon_koi", "coral_betta"]:
		_sphere(root, 0.22, base, Vector3.ZERO)
		_sphere(root, 0.12, base.lightened(0.12), Vector3(0.13, 0.02, 0))
		_box(root, Vector3(0.2, 0.2, 0.045), dark, Vector3(-0.25, 0, 0))
		_sphere(root, 0.025, Color("#17212A"), Vector3(0.16, 0.07, -0.1))
	elif item_id.contains("soup") or item_id.contains("stew"):
		_cylinder(root, 0.27, 0.2, Color("#9A6542"), Vector3(0, -0.08, 0))
		_cylinder(root, 0.24, 0.1, base, Vector3(0, 0.04, 0))
		for i in 3:
			_sphere(root, 0.055, base.lightened(0.25), Vector3(-0.12 + float(i) * 0.12, 0.11, 0.04))
	elif item_id.contains("bread") or item_id.contains("bun") or item_id.contains("toast") or item_id.contains("pie"):
		_box(root, Vector3(0.48, 0.28, 0.34), Color("#C99350"), Vector3.ZERO)
		_box(root, Vector3(0.38, 0.055, 0.25), Color("#F0D28D"), Vector3(0, 0.16, 0))
		for i in 3:
			_box(root, Vector3(0.025, 0.018, 0.18), Color("#A96F3D"), Vector3(-0.12 + float(i) * 0.12, 0.19, 0))
	elif item_id.contains("meat") or item_id.contains("roast") or item_id.contains("skewer"):
		_cylinder(root, 0.1, 0.42, Color("#8B6846"), Vector3(-0.18, 0, 0))
		_sphere(root, 0.2, Color("#B96A4D"), Vector3(0.08, 0.04, 0))
		_sphere(root, 0.12, Color("#D58B64"), Vector3(0.18, 0.1, 0.02))
	elif item_id.contains("milk") or item_id.contains("water"):
		_cylinder(root, 0.16, 0.42, Color("#D9EFF2"), Vector3(0, -0.02, 0))
		_cylinder(root, 0.09, 0.1, Color("#A8D0D8"), Vector3(0, 0.23, 0))
	else:
		_sphere(root, 0.25, base, Vector3.ZERO)
		_sphere(root, 0.07, dark, Vector3(0.16, -0.1, 0.1))
		if item_id.contains("apple") or item_id.contains("berry"):
			_cylinder(root, 0.035, 0.16, Color("#6C8B43"), Vector3(0, 0.25, 0))
			_box(root, Vector3(0.14, 0.035, 0.07), Color("#6E9C54"), Vector3(0.08, 0.22, 0))

## A small set of shared, low-poly silhouettes keeps dozens of existing IDs readable.
## Every helper uses the same cached primitive mesh/material path as the original factory.
static func _build_ammo(root: Node3D, item_id: String, base: Color, dark: Color) -> void:
	if item_id.contains("bolt"):
		_cylinder(root, 0.035, 0.58, dark, Vector3.ZERO)
		_cylinder(root, 0.065, 0.14, base, Vector3(0, 0.25, 0), true)
		_sphere(root, 0.045, Color("#D9E6F5"), Vector3(0, 0.34, 0))
	else:
		_cylinder(root, 0.028, 0.56, Color("#8A6848"), Vector3.ZERO)
		_cylinder(root, 0.055, 0.12, base, Vector3(0, 0.24, 0), true)
		for side in [-1.0, 1.0]:
			_box(root, Vector3(0.09, 0.12, 0.025), dark, Vector3(side * 0.055, -0.22, 0))

static func _build_consumable(root: Node3D, item_id: String, base: Color, dark: Color) -> void:
	if item_id.contains("scroll") or item_id.contains("tonic"):
		_cylinder(root, 0.15, 0.32, Color("#B9DCE8"), Vector3(0, -0.02, 0))
		_cylinder(root, 0.09, 0.12, base, Vector3(0, 0.19, 0))
		_cylinder(root, 0.065, 0.07, Color("#8B5A35"), Vector3(0, 0.28, 0))
		_box(root, Vector3(0.18, 0.025, 0.02), dark, Vector3(0, -0.03, -0.14))
	else:
		_cylinder(root, 0.16, 0.34, Color("#A9D8E8"), Vector3(0, -0.02, 0))
		_cylinder(root, 0.105, 0.12, base, Vector3(0, 0.19, 0))
		_cylinder(root, 0.07, 0.08, Color("#8B5A35"), Vector3(0, 0.29, 0))
		_sphere(root, 0.045, base.lightened(0.3), Vector3(0.08, 0.02, 0.12))

static func _build_feed(root: Node3D, item_id: String, base: Color, dark: Color) -> void:
	var size := Vector3(0.36, 0.38, 0.3)
	if item_id.contains("wyrm") or item_id.contains("drake"):
		base = Color("#D98259")
	elif item_id.contains("frost") or item_id.contains("glacial"):
		base = Color("#8BCFEA")
	elif item_id.contains("hawk"):
		base = Color("#D6B66B")
	_box(root, size, base, Vector3(0, -0.02, 0))
	_box(root, Vector3(0.2, 0.08, 0.18), dark, Vector3(0, 0.21, 0))
	_cylinder(root, 0.035, 0.16, Color("#D8C18B"), Vector3(0, 0.31, 0))
	for i in 3:
		_sphere(root, 0.045, base.lightened(0.18), Vector3((float(i) - 1.0) * 0.09, -0.05, 0.17))

static func _build_quest_item(root: Node3D, item_id: String, base: Color) -> void:
	_box(root, Vector3(0.36, 0.44, 0.055), Color("#E9D6A5"), Vector3.ZERO)
	_cylinder(root, 0.045, 0.46, Color("#8A5A35"), Vector3(-0.2, 0, 0))
	_cylinder(root, 0.045, 0.46, Color("#8A5A35"), Vector3(0.2, 0, 0))
	_box(root, Vector3(0.17, 0.025, 0.02), base, Vector3(0, 0.09, -0.04))
	if item_id.contains("map"):
		_box(root, Vector3(0.025, 0.22, 0.02), Color("#B66B4A"), Vector3(-0.06, -0.06, -0.045))
		_sphere(root, 0.035, Color("#C64E42"), Vector3(0.1, 0.13, -0.05))

static func _build_placeable(root: Node3D, item_id: String, base: Color, dark: Color) -> void:
	if item_id == "bed" or item_id == "sleeping_bag":
		_box(root, Vector3(0.78, 0.12, 0.44), dark, Vector3(0, -0.12, 0))
		_box(root, Vector3(0.72, 0.1, 0.4), Color("#D7C7A3"), Vector3(0, -0.01, 0))
		_box(root, Vector3(0.2, 0.12, 0.32), base.lightened(0.12), Vector3(-0.22, 0.08, 0))
	elif item_id == "wall_wood" or item_id == "door_wood" or item_id == "home_sign":
		_box(root, Vector3(0.62, 0.72, 0.12), base, Vector3(0, 0.1, 0))
		_box(root, Vector3(0.08, 0.84, 0.16), dark, Vector3(0, -0.42, 0))
		if item_id == "door_wood":
			_sphere(root, 0.035, Color("#E7C16B"), Vector3(0.22, 0.05, -0.08))
		if item_id == "home_sign":
			_box(root, Vector3(0.045, 0.8, 0.045), dark, Vector3(0, -0.35, 0))
	elif item_id == "stairs_wood":
		for i in 4:
			_box(root, Vector3(0.68, 0.12, 0.18), base, Vector3(0, -0.24 + float(i) * 0.14, -0.24 + float(i) * 0.14))
	elif item_id == "roof_wood":
		_box(root, Vector3(0.76, 0.12, 0.72), base, Vector3.ZERO)
		_box(root, Vector3(0.08, 0.2, 0.76), dark, Vector3(0, 0.12, 0))
	else:
		_box(root, Vector3(0.72, 0.12, 0.72), base, Vector3.ZERO)
		for x in [-0.28, 0.28]:
			for z in [-0.28, 0.28]:
				_box(root, Vector3(0.08, 0.28, 0.08), dark, Vector3(x, -0.18, z))

static func _build_vehicle(root: Node3D, item_id: String, base: Color, dark: Color) -> void:
	# Current vehicle item is the raft. Keep it distinct from generic material cubes.
	for i in 3:
		_box(root, Vector3(0.86, 0.1, 0.18), base, Vector3(0, 0, (float(i) - 1.0) * 0.2))
	_box(root, Vector3(0.16, 0.12, 0.78), dark, Vector3(0, 0.07, 0))
	_box(root, Vector3(0.08, 0.62, 0.08), Color("#8B6846"), Vector3(0, 0.34, 0))
	_box(root, Vector3(0.42, 0.035, 0.48), base.lightened(0.22), Vector3(0, 0.1, 0))

static func _build_material(root: Node3D, item_id: String, base: Color, dark: Color) -> void:
	if item_id.contains("ore") or item_id.contains("crystal") or item_id.contains("gem") or item_id.contains("obsidian") or item_id.contains("shard"):
		_cylinder(root, 0.16, 0.48, base, Vector3.ZERO, true)
		_cylinder(root, 0.11, 0.35, base.lightened(0.25), Vector3(0.17, 0.08, 0.08), true)
		_sphere(root, 0.07, base.lightened(0.4), Vector3(-0.13, 0.18, 0.08))
	elif item_id.contains("ingot") or item_id.contains("bar"):
		_box(root, Vector3(0.48, 0.18, 0.24), base, Vector3.ZERO, true)
		_box(root, Vector3(0.32, 0.1, 0.2), base.lightened(0.22), Vector3(0, 0.13, 0), true)
	elif item_id.contains("cloth") or item_id.contains("leather") or item_id.contains("fiber") or item_id.contains("fur") or item_id.contains("pelt"):
		_box(root, Vector3(0.42, 0.12, 0.34), base, Vector3.ZERO)
		_box(root, Vector3(0.3, 0.1, 0.25), dark, Vector3(0.04, 0.1, 0.02))
		_box(root, Vector3(0.05, 0.16, 0.04), base.lightened(0.25), Vector3(-0.12, 0.18, 0))
	elif item_id.contains("seed") or item_id.contains("bloom") or item_id.contains("lotus") or item_id.contains("mushroom"):
		_sphere(root, 0.13, base, Vector3(0, 0.04, 0))
		_sphere(root, 0.09, base.lightened(0.25), Vector3(0.12, 0.12, 0))
		_cylinder(root, 0.025, 0.22, Color("#628C4A"), Vector3(0, -0.13, 0))
	elif item_id.contains("feather"):
		_box(root, Vector3(0.08, 0.46, 0.035), base, Vector3.ZERO)
		for i in 3:
			_box(root, Vector3(0.14, 0.035, 0.025), base.lightened(0.16), Vector3(0.04, -0.12 + float(i) * 0.12, 0))
	elif item_id.contains("bone") or item_id.contains("fang") or item_id.contains("horn"):
		_sphere(root, 0.09, Color("#E8DDC6"), Vector3(-0.13, -0.12, 0))
		_cylinder(root, 0.055, 0.36, Color("#E8DDC6"), Vector3.ZERO)
		_sphere(root, 0.09, Color("#E8DDC6"), Vector3(0.13, 0.12, 0))
	elif item_id.contains("rope") or item_id.contains("string"):
		for i in 3:
			_cylinder(root, 0.045, 0.42, Color("#B99A67"), Vector3((float(i) - 1.0) * 0.07, 0, 0))
		_cylinder(root, 0.14, 0.08, dark, Vector3(0, -0.22, 0))
	else:
		_box(root, Vector3(0.34, 0.34, 0.34), base, Vector3.ZERO)
		_box(root, Vector3(0.22, 0.22, 0.22), base.lightened(0.2), Vector3(0, 0.25, 0))

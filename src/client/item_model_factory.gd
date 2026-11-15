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
		_sphere(root, 0.28, base, Vector3.ZERO)
		_cylinder(root, 0.045, 0.16, Color("#6C8B43"), Vector3(0, 0.29, 0))
		_sphere(root, 0.07, dark, Vector3(0.2, -0.12, 0.08))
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
	elif category == "consumable":
		# Small potion/utility vial with a colored liquid core and a cork stopper.
		_cylinder(root, 0.16, 0.34, Color("#A9D8E8", 0.82), Vector3(0, -0.02, 0))
		_cylinder(root, 0.09, 0.12, base, Vector3(0, 0.19, 0))
		_cylinder(root, 0.07, 0.08, Color("#8B5A35"), Vector3(0, 0.29, 0))
		_sphere(root, 0.045, base.lightened(0.3), Vector3(0.08, 0.02, 0.12))
	elif category == "feed":
		# Tied feed pouch; one shared low-poly silhouette for all mount foods.
		_box(root, Vector3(0.34, 0.38, 0.28), base, Vector3(0, -0.02, 0))
		_box(root, Vector3(0.18, 0.08, 0.16), dark, Vector3(0, 0.21, 0))
		_cylinder(root, 0.035, 0.16, Color("#D8C18B"), Vector3(0, 0.31, 0))
	elif category == "ammo":
		_cylinder(root, 0.045, 0.62, Color("#8B6846"), Vector3.ZERO)
		_cylinder(root, 0.075, 0.16, base, Vector3(0, 0.27, 0), true)
	elif category == "quest":
		# Rolled treasure parchment with two wooden scroll ends.
		_box(root, Vector3(0.34, 0.42, 0.055), Color("#E9D6A5"), Vector3.ZERO)
		_cylinder(root, 0.045, 0.42, Color("#8A5A35"), Vector3(-0.2, 0, 0))
		_cylinder(root, 0.045, 0.42, Color("#8A5A35"), Vector3(0.2, 0, 0))
		_box(root, Vector3(0.16, 0.025, 0.02), Color("#B28A52"), Vector3(0, 0.08, -0.04))
	elif category == "placeable":
		if item_id == "bed" or item_id == "sleeping_bag":
			_box(root, Vector3(0.72, 0.12, 0.42), Color("#8B6846"), Vector3(0, -0.12, 0))
			_box(root, Vector3(0.66, 0.10, 0.38), Color("#D7C7A3"), Vector3(0, -0.01, 0))
			_box(root, Vector3(0.2, 0.12, 0.32), base.lightened(0.12), Vector3(-0.2, 0.08, 0))
		elif item_id == "wall_wood" or item_id == "door_wood" or item_id == "home_sign":
			_box(root, Vector3(0.58, 0.66, 0.12), base, Vector3(0, 0.1, 0))
			_box(root, Vector3(0.08, 0.82, 0.16), dark, Vector3(0, -0.42, 0))
			if item_id == "door_wood":
				_sphere(root, 0.035, Color("#E7C16B"), Vector3(0.2, 0.05, -0.08))
		else:
			_box(root, Vector3(0.72, 0.12, 0.72), base, Vector3.ZERO)
			_box(root, Vector3(0.08, 0.28, 0.08), dark, Vector3(-0.28, -0.18, -0.28))
			_box(root, Vector3(0.08, 0.28, 0.08), dark, Vector3(0.28, -0.18, 0.28))
	elif category == "vehicle":
		# Compact raft preview made from three parallel logs and two cross-beams.
		for i in 3:
			_box(root, Vector3(0.82, 0.10, 0.18), base, Vector3(0, 0, (float(i) - 1.0) * 0.2))
		_box(root, Vector3(0.16, 0.12, 0.78), dark, Vector3(0, 0.07, 0))
		_box(root, Vector3(0.08, 0.62, 0.08), Color("#8B6846"), Vector3(0, 0.34, 0))
	else:
		if item_id.contains("ore") or item_id.contains("crystal") or item_id.contains("gem") or item_id.contains("obsidian"):
			_cylinder(root, 0.16, 0.48, base, Vector3.ZERO, true)
			_cylinder(root, 0.11, 0.35, base.lightened(0.25), Vector3(0.17, 0.08, 0.08), true)
		elif item_id.contains("ingot") or item_id.contains("bar"):
			_box(root, Vector3(0.48, 0.18, 0.24), base, Vector3.ZERO, true)
			_box(root, Vector3(0.32, 0.1, 0.2), base.lightened(0.22), Vector3(0, 0.13, 0), true)
		elif item_id.contains("cloth") or item_id.contains("leather") or item_id.contains("fiber"):
			_box(root, Vector3(0.42, 0.12, 0.34), base, Vector3.ZERO)
			_box(root, Vector3(0.3, 0.1, 0.25), dark, Vector3(0.04, 0.1, 0.02))
		else:
			_box(root, Vector3(0.34, 0.34, 0.34), base, Vector3.ZERO)
			_box(root, Vector3(0.22, 0.22, 0.22), base.lightened(0.2), Vector3(0, 0.25, 0))
	return root

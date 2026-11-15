# STATUS: DONE
# PHASE: 7
## Lightweight procedural 3D scenery for the pre-game character lobby.
## Built from primitive meshes so it has no external asset or import dependency.
class_name LobbyAmbience
extends Node3D

var _clouds: Array[Node3D] = []
var _crystals: Array[MeshInstance3D] = []
var _time := 0.0

func _ready() -> void:
	_build_islands()
	_build_arch()
	_build_waterfalls()
	_build_clouds()
	_build_crystals()

func _process(delta: float) -> void:
	_time += delta
	for i in _clouds.size():
		var cloud := _clouds[i]
		cloud.position.x += delta * (0.12 if i % 2 == 0 else -0.09)
		if cloud.position.x > 10.0: cloud.position.x = -10.0
		if cloud.position.x < -10.0: cloud.position.x = 10.0
		cloud.position.y += sin(_time * 0.7 + float(i)) * delta * 0.025
	for i in _crystals.size():
		var crystal := _crystals[i]
		crystal.rotation.y += delta * (0.22 + float(i) * 0.04)
		var pulse := 0.72 + 0.22 * sin(_time * 1.4 + float(i))
		var material := crystal.material_override as StandardMaterial3D
		if material != null:
			material.emission_energy_multiplier = pulse

func _build_islands() -> void:
	var island_material := _material(Color("#315b43"), 0.0, 0.92)
	var rock_material := _material(Color("#34465b"), 0.0, 1.0)
	for i in 3:
		var island := MeshInstance3D.new()
		var mesh := SphereMesh.new()
		mesh.radius = 1.0
		mesh.height = 1.4
		mesh.radial_segments = 16
		mesh.rings = 8
		island.mesh = mesh
		island.scale = Vector3(2.4 - float(i) * 0.45, 0.72, 1.15 - float(i) * 0.18)
		island.position = Vector3([-6.0, 5.8, 0.0][i], 0.8 + float(i) * 0.8, -9.0 - float(i) * 1.6)
		island.material_override = island_material
		island.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(island)
		var underside := MeshInstance3D.new()
		var rock := PrismMesh.new()
		rock.size = Vector3(2.8 - float(i) * 0.4, 2.2, 1.5)
		underside.mesh = rock
		underside.scale = Vector3(1.0, 0.75, 0.9)
		underside.position = island.position + Vector3(0.0, -1.05, 0.0)
		underside.material_override = rock_material
		underside.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(underside)

func _build_arch() -> void:
	var stone := _material(Color("#879b91"), 0.0, 0.72)
	for side in [-1.0, 1.0]:
		var pillar := MeshInstance3D.new()
		var cylinder := CylinderMesh.new()
		cylinder.top_radius = 0.16
		cylinder.bottom_radius = 0.23
		cylinder.height = 2.9
		cylinder.radial_segments = 10
		pillar.mesh = cylinder
		pillar.position = Vector3(side * 1.35, 1.0, -12.0)
		pillar.material_override = stone
		pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(pillar)
	var crown := MeshInstance3D.new()
	var beam := BoxMesh.new()
	beam.size = Vector3(3.0, 0.32, 0.42)
	crown.mesh = beam
	crown.position = Vector3(0.0, 2.52, -12.0)
	crown.material_override = stone
	crown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(crown)

func _build_waterfalls() -> void:
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.24, 0.72, 0.9, 0.48)
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for side in [-1.0, 1.0]:
		var fall := MeshInstance3D.new()
		var cylinder := CylinderMesh.new()
		cylinder.top_radius = 0.10
		cylinder.bottom_radius = 0.16
		cylinder.height = 3.2
		cylinder.radial_segments = 6
		fall.mesh = cylinder
		fall.position = Vector3(side * 5.9, -0.65, -8.9)
		fall.material_override = water
		fall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(fall)

func _build_clouds() -> void:
	var cloud_material := StandardMaterial3D.new()
	cloud_material.albedo_color = Color(0.82, 0.91, 1.0, 0.32)
	cloud_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cloud_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for i in 7:
		var cloud := Node3D.new()
		cloud.position = Vector3(-8.0 + float(i) * 2.6, 2.4 + float(i % 3) * 0.5, -10.0 - float(i % 2) * 1.5)
		add_child(cloud)
		for j in 3:
			var puff := MeshInstance3D.new()
			var sphere := SphereMesh.new()
			sphere.radius = 0.72
			sphere.height = 1.1
			sphere.radial_segments = 8
			sphere.rings = 4
			puff.mesh = sphere
			puff.position = Vector3((float(j) - 1.0) * 0.58, sin(float(j)) * 0.14, 0.0)
			puff.scale = Vector3(1.25, 0.62, 0.75)
			puff.material_override = cloud_material
			puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			cloud.add_child(puff)
		_clouds.append(cloud)

func _build_crystals() -> void:
	var crystal_material := StandardMaterial3D.new()
	crystal_material.albedo_color = Color("#65dfff")
	crystal_material.emission_enabled = true
	crystal_material.emission = Color("#29b9ff")
	crystal_material.emission_energy_multiplier = 0.8
	crystal_material.metallic = 0.18
	crystal_material.roughness = 0.22
	for i in 5:
		var crystal := MeshInstance3D.new()
		var prism := PrismMesh.new()
		prism.size = Vector3(0.34, 1.1 + float(i % 2) * 0.42, 0.34)
		crystal.mesh = prism
		crystal.position = Vector3(-5.5 + float(i) * 0.55, 1.25 + float(i % 2) * 0.12, -7.8)
		crystal.rotation_degrees.z = float(i % 3 - 1) * 8.0
		crystal.material_override = crystal_material.duplicate()
		crystal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(crystal)
		_crystals.append(crystal)

func _material(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = roughness
	return material

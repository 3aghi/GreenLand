# STATUS: DONE
# PHASE: 1
# DEPENDS: client/placeholder_factory.gd
# SPEC: Displays placed structures, campfire lighting and garden growth stages.
class_name StructureView
extends Node3D

var structures: Dictionary = {}
var _visuals: Dictionary = {}
var _lights: Dictionary = {}

func add_structure(structure_id: String, building_type: String, world_pos: Vector3, yaw: float = 0.0) -> void:
	remove_structure(structure_id)
	var visual := AssetCatalog.make_visual("structure", building_type)
	visual.position = world_pos
	visual.rotation.y = yaw
	add_child(visual)
	var motion := WorldMotionDriver.new()
	motion.name = "WorldMotionDriver"
	visual.add_child(motion)
	motion.setup(visual, building_type, "prop")
	_visuals[structure_id] = visual
	structures[structure_id] = {"type": building_type, "position": world_pos, "yaw": yaw, "growth": 0}
	if building_type.to_lower().contains("campfire") or building_type.to_lower().contains("fire"):
		var light := OmniLight3D.new()
		light.name = "CampfireGlow"
		light.position = world_pos + Vector3(0, 1.1, 0)
		light.light_color = Color(1.0, 0.48, 0.18)
		light.light_energy = 1.25
		light.omni_range = 8.0
		add_child(light)
		_lights[structure_id] = light

	if building_type == "beacon" or building_type == "hearth_cornerstone":
		var glow := OmniLight3D.new()
		glow.name = "BeaconGlow"
		glow.position = world_pos + Vector3(0, 4.6 if building_type == "beacon" else 1.9, 0)
		glow.light_color = Color(0.5, 0.9, 1.0) if building_type == "beacon" else Color(1.0, 0.62, 0.25)
		glow.light_energy = 1.4
		glow.omni_range = 12.0
		add_child(glow)
		_lights[structure_id] = glow


func set_aquarium_fish(structure_id: String, fish_counts: Dictionary) -> void:
	var visual := _visuals.get(structure_id) as Node3D
	if not is_instance_valid(visual): return
	var old := visual.get_node_or_null("AquariumFish")
	if old != null:
		visual.remove_child(old)
		old.queue_free()
	var fish_root := Node3D.new()
	fish_root.name = "AquariumFish"
	visual.add_child(fish_root)
	var palette := {"glassfin": Color("#75D8E8"), "moon_koi": Color("#D9A9F1"), "coral_betta": Color("#F0A06E")}
	var index := 0
	for fish_id in fish_counts:
		for amount in mini(6 - index, int(fish_counts[fish_id])):
			if index >= 6: break
			var tint: Color = palette.get(str(fish_id), Color("#F2C15D"))
			var fish := Node3D.new()
			fish.name = "AquariumFish_%02d" % index
			fish.position = Vector3(-0.43 + float(index % 3) * 0.42, 0.76 + float(index / 3) * 0.18, -0.12 + float(index % 2) * 0.22)
			fish.rotation.y = PI if index % 2 == 1 else 0.0
			var body_mesh := SphereMesh.new()
			body_mesh.radius = 0.11
			body_mesh.height = 0.22
			body_mesh.radial_segments = 12
			body_mesh.rings = 6
			var body_mat := StandardMaterial3D.new(); body_mat.albedo_color = tint; body_mat.roughness = 0.38
			var body := MeshInstance3D.new(); body.mesh = body_mesh; body.scale = Vector3(1.45, 0.72, 0.7); body.material_override = body_mat; body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; fish.add_child(body)
			var tail_mesh := SphereMesh.new(); tail_mesh.radius = 0.07; tail_mesh.height = 0.14; tail_mesh.radial_segments = 8; tail_mesh.rings = 4
			var tail_pivot := Node3D.new()
			tail_pivot.name = "FishFinTail"
			tail_pivot.position = Vector3(0, 0, 0.1)
			fish.add_child(tail_pivot)
			var tail := MeshInstance3D.new(); tail.mesh = tail_mesh; tail.position = Vector3(0, 0, 0.06); tail.scale = Vector3(0.45, 1.2, 0.35); tail.material_override = body_mat; tail_pivot.add_child(tail)
			var eye_mesh := SphereMesh.new(); eye_mesh.radius = 0.018; eye_mesh.height = 0.036; eye_mesh.radial_segments = 8; eye_mesh.rings = 4
			var eye_mat := StandardMaterial3D.new(); eye_mat.albedo_color = Color("#17232B")
			var eye := MeshInstance3D.new(); eye.mesh = eye_mesh; eye.position = Vector3(0.045, 0.025, -0.09); eye.material_override = eye_mat; fish.add_child(eye)
			fish_root.add_child(fish)
			index += 1
	var school_motion := WorldMotionDriver.new()
	school_motion.name = "AquariumMotionDriver"
	fish_root.add_child(school_motion)
	school_motion.setup(fish_root, "aquarium", "prop")

## Trigger the presentation animation for an already placed structure.
func play_interaction(structure_id: String, action: String = "interact") -> void:
	var visual := _visuals.get(structure_id) as Node3D
	if not is_instance_valid(visual): return
	var driver := visual.get_node_or_null("WorldMotionDriver") as WorldMotionDriver
	if driver != null: driver.trigger_interaction(action)

func visual_diagnostics() -> Dictionary:
	var report := {"structures": _visuals.size(), "animated": 0, "motion_profiles": []}
	for structure_id in _visuals:
		var visual := _visuals[structure_id] as Node3D
		if not is_instance_valid(visual): continue
		var driver := visual.get_node_or_null("WorldMotionDriver") as WorldMotionDriver
		if driver != null:
			report["animated"] += 1
			report["motion_profiles"].append(driver.motion_status())
	return report

func set_visual_quality(level: String) -> void:
	var value := GraphicsQuality.normalise(level)
	for visual in _visuals.values():
		var driver := (visual as Node3D).get_node_or_null("WorldMotionDriver") as WorldMotionDriver
		if driver != null: driver.set_quality(value)

func remove_structure(structure_id: String) -> void:
	for collection in [_visuals, _lights]:
		var obj: Object = collection.get(structure_id)
		if is_instance_valid(obj): obj.queue_free()
		collection.erase(structure_id)
	structures.erase(structure_id)

func set_growth(structure_id: String, stage: int) -> void:
	if not structures.has(structure_id): return
	var record := structures[structure_id] as Dictionary
	record["growth"] = clampi(stage, 0, 3)
	var visual := _visuals.get(structure_id) as Node3D
	if is_instance_valid(visual):
		var factor := 0.45 + float(record["growth"]) * 0.18
		visual.scale = Vector3(factor, factor, factor)

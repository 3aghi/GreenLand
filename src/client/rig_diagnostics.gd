# STATUS: QUILL EXPANSION
# SPEC: Runtime rig/model audit report for player and creature visual pipelines.
# Read-only diagnostics: never mutates a rig, animation state, collision or gameplay data.
class_name RigDiagnostics
extends RefCounted

const EXPECTED_PARTS := {
	"player": ["root", "body", "head", "arm_l", "arm_r", "leg_l", "leg_r"],
	"creature": ["root", "body", "head"],
}

static func audit(root: Node3D, rig_kind: String = "player") -> Dictionary:
	var report := {
		"valid": false,
		"rig_kind": rig_kind,
		"root_name": "",
		"node_count": 0,
		"mesh_count": 0,
		"surface_count": 0,
		"vertex_count": 0,
		"triangle_estimate": 0,
		"material_count": 0,
		"skeleton_count": 0,
		"bone_count": 0,
		"animation_player_count": 0,
		"animation_tree_count": 0,
		"animation_clips": [],
		"parts_found": [],
		"parts_missing": [],
		"secondary_candidates": 0,
		"mesh_names": [],
		"skeleton_names": [],
		"warnings": [],
		"recommendations": [],
	}
	if root == null:
		report["warnings"].append("Avatar root is null")
		return report
	report["root_name"] = str(root.name)
	var parts := PlaceholderFactory.parts_of(root)
	var expected: Array = EXPECTED_PARTS.get(rig_kind, EXPECTED_PARTS["creature"])
	for key in expected:
		if parts.has(key) and parts[key] != null:
			report["parts_found"].append(key)
		else:
			report["parts_missing"].append(key)
	var nodes := _collect(root)
	var materials: Dictionary = {}
	var clips: Dictionary = {}
	var mesh_names: Array[String] = []
	var skeleton_names: Array[String] = []
	for node in nodes:
		report["node_count"] += 1
		var lower := str(node.name).to_lower()
		if _is_secondary_name(lower):
			report["secondary_candidates"] += 1
		if node is MeshInstance3D:
			var mesh_node := node as MeshInstance3D
			if mesh_node.mesh != null:
				report["mesh_count"] += 1
				mesh_names.append(str(mesh_node.name))
				var mesh := mesh_node.mesh
				report["surface_count"] += mesh.get_surface_count()
				for surface in mesh.get_surface_count():
					var arrays := mesh.surface_get_arrays(surface)
					if arrays.size() > Mesh.ARRAY_VERTEX and arrays[Mesh.ARRAY_VERTEX] is PackedVector3Array:
						var count := (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
						report["vertex_count"] += count
						var indices: Variant = arrays[Mesh.ARRAY_INDEX]
						report["triangle_estimate"] += int(indices.size() / 3) if indices is PackedInt32Array else int(count / 3)
					var material := mesh.surface_get_material(surface)
					if material != null: materials[material.get_instance_id()] = true
				if mesh_node.material_override != null:
					materials[mesh_node.material_override.get_instance_id()] = true
		elif node is Skeleton3D:
			var skeleton := node as Skeleton3D
			report["skeleton_count"] += 1
			report["bone_count"] += skeleton.get_bone_count()
			skeleton_names.append(str(skeleton.name))
			for bone_index in skeleton.get_bone_count():
				if skeleton_names.size() < 80:
					skeleton_names.append(str(skeleton.get_bone_name(bone_index)))
		elif node is AnimationPlayer:
			var player := node as AnimationPlayer
			report["animation_player_count"] += 1
			for clip in player.get_animation_list():
				clips[str(clip)] = true
		elif node is AnimationTree:
			report["animation_tree_count"] += 1
			if not (node as AnimationTree).active:
				report["warnings"].append("AnimationTree exists but is inactive")
	report["material_count"] = materials.size()
	report["animation_clips"] = clips.keys()
	report["mesh_names"] = mesh_names
	report["skeleton_names"] = skeleton_names
	if report["mesh_count"] == 0:
		report["warnings"].append("No MeshInstance3D nodes were found")
	if report["parts_missing"].size() > 0:
		report["warnings"].append("Required rig part anchors are missing")
	if report["skeleton_count"] > 0 and report["animation_player_count"] == 0:
		report["recommendations"].append("Provide AnimationPlayer clips or keep procedural AnimationDriver as the active fallback")
	if report["animation_player_count"] > 0 and report["animation_clips"].is_empty():
		report["warnings"].append("AnimationPlayer contains no clips")
	if report["bone_count"] > 0 and report["bone_count"] < 8:
		report["warnings"].append("Skeleton has unusually few bones for a full-body rig")
	if report["triangle_estimate"] > 45000:
		report["recommendations"].append("Consider a lower-detail mobile mesh LOD")
	if report["mesh_count"] > 80:
		report["recommendations"].append("Consider mesh combining or instancing for this avatar")
	report["valid"] = report["mesh_count"] > 0 and report["parts_missing"].is_empty()
	report["appearance_cache"] = AvatarCustomizationFactory.cache_status()
	report["equipment_cache"] = EquipmentModelFactory.cache_status()
	report["creature_accessory_cache"] = CreatureAccessoryFactory.cache_status()
	return report

static func _collect(root: Node) -> Array[Node]:
	var result: Array[Node] = [root]
	for child in root.get_children():
		result.append_array(_collect(child))
	return result

static func _is_secondary_name(value: String) -> bool:
	for token in ["hair", "cape", "tail", "mane", "fin", "wing", "cloth", "ear", "quiver", "ponytail"]:
		if token in value: return true
	return false

## Estimate whether the current avatar fits a target mobile graphics tier.
static func performance_budget(report: Dictionary, quality: String = "medium") -> Dictionary:
	var tier := quality if quality in ["low", "medium", "high"] else "medium"
	var budgets := {
		"low": {"meshes": 24, "triangles": 12000, "materials": 12, "bones": 48},
		"medium": {"meshes": 48, "triangles": 30000, "materials": 24, "bones": 80},
		"high": {"meshes": 80, "triangles": 65000, "materials": 40, "bones": 128},
	}
	var budget: Dictionary = budgets[tier]
	var over: Array[String] = []
	if int(report.get("mesh_count", 0)) > int(budget["meshes"]): over.append("mesh_count")
	if int(report.get("triangle_estimate", 0)) > int(budget["triangles"]): over.append("triangle_estimate")
	if int(report.get("material_count", 0)) > int(budget["materials"]): over.append("material_count")
	if int(report.get("bone_count", 0)) > int(budget["bones"]): over.append("bone_count")
	return {"tier": tier, "budget": budget, "over_budget": over, "fits": over.is_empty()}

## Check imported animation coverage without requiring every model to contain every clip.
static func animation_coverage(report: Dictionary, required: Array[String]) -> Dictionary:
	var clips: Array = report.get("animation_clips", [])
	var found: Array[String] = []
	var missing: Array[String] = []
	for action in required:
		var resolved := AnimationActionProfiles.resolve(action)
		var matched := false
		for clip in clips:
			var key := str(clip).to_lower()
			if key == resolved or key.ends_with("/" + resolved) or key.contains(resolved):
				matched = true
				break
		if matched: found.append(action)
		else: missing.append(action)
	return {"found": found, "missing": missing, "coverage": float(found.size()) / float(maxi(1, required.size()))}

static func recommended_lod(report: Dictionary) -> String:
	var triangles := int(report.get("triangle_estimate", 0))
	var meshes := int(report.get("mesh_count", 0))
	if triangles > 60000 or meshes > 90: return "LOD2"
	if triangles > 30000 or meshes > 55: return "LOD1"
	return "LOD0"

static func quality_recommendations(report: Dictionary, quality: String) -> Array[String]:
	var result: Array[String] = []
	var budget := performance_budget(report, quality)
	for field in budget["over_budget"]:
		match field:
			"mesh_count": result.append("Combine static meshes or instance repeated accessories")
			"triangle_estimate": result.append("Create a lower polygon LOD for mobile")
			"material_count": result.append("Reuse shared materials and atlas small details")
			"bone_count": result.append("Reduce secondary bones or use procedural spring motion")
	if int(report.get("secondary_candidates", 0)) > 24:
		result.append("Limit secondary motion to the most visible hair, cape, tail and wing nodes")
	return result

static func required_player_actions() -> Array[String]:
	return ["idle", "walk", "run", "jump", "land", "attack", "block", "dodge", "roll", "swim", "glide", "climb", "mount", "dismount", "wave", "dance"]

static func required_creature_actions() -> Array[String]:
	return ["idle", "walk", "run", "attack", "hurt", "death", "swim", "glide", "tame", "mount"]

static func estimate_memory_bytes(report: Dictionary) -> int:
	var vertices := int(report.get("vertex_count", 0))
	var materials := int(report.get("material_count", 0))
	var bones := int(report.get("bone_count", 0))
	return vertices * 32 + materials * 4096 + bones * 256

static func risk_level(report: Dictionary, quality: String = "medium") -> String:
	var budget := performance_budget(report, quality)
	if not bool(report.get("valid", false)): return "invalid"
	if not (report.get("warnings", []) as Array).is_empty(): return "review"
	if not bool(budget["fits"]): return "high_cost"
	return "normal"

static func mobile_summary(report: Dictionary, quality: String = "medium") -> Dictionary:
	return {
		"risk": risk_level(report, quality),
		"lod": recommended_lod(report),
		"estimated_bytes": estimate_memory_bytes(report),
		"budget": performance_budget(report, quality),
		"advice": quality_recommendations(report, quality),
	}

static func audit_player(root: Node3D) -> Dictionary:
	return audit(root, "player")

static func audit_creature(root: Node3D) -> Dictionary:
	return audit(root, "creature")

static func compact(report: Dictionary) -> Dictionary:
	return {
		"valid": bool(report.get("valid", false)),
		"kind": str(report.get("rig_kind", "")),
		"meshes": int(report.get("mesh_count", 0)),
		"triangles": int(report.get("triangle_estimate", 0)),
		"bones": int(report.get("bone_count", 0)),
		"clips": (report.get("animation_clips", []) as Array).size(),
		"missing_parts": report.get("parts_missing", []),
		"warnings": report.get("warnings", []),
	}

static func format_report(report: Dictionary) -> String:
	var lines: Array[String] = []
	lines.append("Rig: %s (%s)" % [str(report.get("root_name", "unknown")), str(report.get("rig_kind", "unknown"))])
	lines.append("Meshes %d | Surfaces %d | Triangles ~%d | Materials %d" % [
		int(report.get("mesh_count", 0)), int(report.get("surface_count", 0)),
		int(report.get("triangle_estimate", 0)), int(report.get("material_count", 0))
	])
	lines.append("Skeletons %d | Bones %d | AnimationPlayers %d | Clips %d" % [
		int(report.get("skeleton_count", 0)), int(report.get("bone_count", 0)),
		int(report.get("animation_player_count", 0)), (report.get("animation_clips", []) as Array).size()
	])
	lines.append("Parts found: " + _join_strings(report.get("parts_found", [])))
	if not (report.get("parts_missing", []) as Array).is_empty():
		lines.append("Missing: " + _join_strings(report.get("parts_missing", [])))
	for warning in report.get("warnings", []): lines.append("WARNING: " + str(warning))
	for recommendation in report.get("recommendations", []): lines.append("SUGGESTION: " + str(recommendation))
	return "\n".join(lines)

static func _join_strings(values: Array) -> String:
	var parts := PackedStringArray()
	for value in values: parts.append(str(value))
	return ", ".join(parts)

static func is_ready(report: Dictionary) -> bool:
	return bool(report.get("valid", false)) and (report.get("warnings", []) as Array).is_empty()

static func compare_reports(before: Dictionary, after: Dictionary) -> Dictionary:
	var fields := ["mesh_count", "surface_count", "vertex_count", "triangle_estimate", "material_count", "bone_count", "animation_player_count", "secondary_candidates"]
	var delta: Dictionary = {}
	for field in fields:
		delta[field] = int(after.get(field, 0)) - int(before.get(field, 0))
	return {
		"before_valid": bool(before.get("valid", false)),
		"after_valid": bool(after.get("valid", false)),
		"delta": delta,
		"new_warnings": (after.get("warnings", []) as Array).filter(func(item): return item not in (before.get("warnings", []) as Array)),
	}

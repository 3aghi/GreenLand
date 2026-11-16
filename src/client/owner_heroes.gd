# STATUS: DONE
# PHASE: 9
# DEPENDS: client/animation_driver.gd, client/rig_sync.gd, assets/characters/owner/*.glb
# SPEC: The four hand-picked, high-detail characters supplied by the project owner (Boy2, Girl2, GoldenDressGirl,
#   WhiteWeddingDressGirl; source in source_assets/model_library/owner_characters, built by tools/owner_chars).
#   Registry + loader: every GLB is a skinned humanoid with the contract bones root, pelvis, spine, chest, neck, head,
#   hair, arm/fore/hand_l/r, leg/shin/foot_l/r and skirt_f/b/l/r. build() wraps one in the same "parts" proxy layout the
#   procedural characters use, so AnimationDriver / PlayerView / RigSync animate it unchanged (IK gait, attacks ...).
#   Outfit id form: "hero_<id>". Defaults: boy2 (male), girl2 (female).
class_name OwnerHeroes
extends RefCounted

const PREFIX := "hero_"
const DIR := "res://assets/characters/owner/"

const HEROES := [
	{"id": "boy2", "gender": "male", "name": "Night Prince", "fa": "شاهزادهٔ شب", "file": "boy2.glb", "height": 1.80},
	{"id": "girl2", "gender": "female", "name": "Silver Maiden", "fa": "دختر نقره‌ای", "file": "girl2.glb", "height": 1.70},
	{"id": "golden_girl", "gender": "female", "name": "Golden Lady", "fa": "بانوی طلایی", "file": "golden_girl.glb", "height": 1.72},
	{"id": "white_bride", "gender": "female", "name": "White Bride", "fa": "عروس سفید", "file": "white_bride.glb", "height": 1.70},
]
const DEFAULT_MALE := "boy2"
const DEFAULT_FEMALE := "girl2"

static func ids() -> Array:
	var out := []
	for h in HEROES: out.append(str(h["id"]))
	return out

static func get_def(id: String) -> Dictionary:
	for h in HEROES:
		if str(h["id"]) == id: return h
	return {}

static func path_of(id: String) -> String:
	var d := get_def(id)
	return "" if d.is_empty() else DIR + str(d["file"])

static func available(id: String) -> bool:
	var p := path_of(id)
	return p != "" and ResourceLoader.exists(p)

static func default_id(gender: String) -> String:
	return DEFAULT_FEMALE if gender == "female" else DEFAULT_MALE

static func outfit_for(id: String) -> String:
	return PREFIX + id

## "hero_boy2" -> "boy2"; anything else -> "".
static func id_from_outfit(outfit_id: String) -> String:
	if outfit_id.begins_with(PREFIX):
		var id := outfit_id.substr(PREFIX.length())
		if not get_def(id).is_empty(): return id
	return ""

static func gender_of(id: String, fallback: String = "male") -> String:
	var d := get_def(id)
	return fallback if d.is_empty() else str(d["gender"])

## Per-hero locomotion/secondary-motion tuning. Returned as a copy so callers cannot mutate the registry.
static func gait_profile(id: String) -> Dictionary:
	var profile := {
		"walk_stride_scale": 1.0, "run_stride_scale": 1.0,
		"walk_arm_scale": 1.0, "run_arm_scale": 1.0, "elbow_scale": 1.0,
		"pelvis_yaw_scale": 1.0, "pelvis_roll_scale": 1.0,
		"torso_yaw_scale": 1.0, "torso_roll_scale": 1.0,
		"lean_scale": 1.0, "lateral_sway_scale": 1.0, "chest_share": 0.35, "arm_open_scale": 1.0,
		"skirt_sway": 1.0, "skirt_spring": 30.0, "skirt_damping": 9.0,
		"hair_spring": 34.0, "hair_damping": 9.5,
	}
	if id == "boy2":
		profile.merge({
			"walk_stride_scale": 1.14, "run_stride_scale": 1.10,
			"walk_arm_scale": 0.72, "run_arm_scale": 1.08, "elbow_scale": 0.92,
			"pelvis_yaw_scale": 0.58, "pelvis_roll_scale": 0.48,
			"torso_yaw_scale": 0.56, "torso_roll_scale": 0.58,
			"lean_scale": 1.18, "lateral_sway_scale": 0.55, "chest_share": 0.18, "arm_open_scale": 0.55,
			"skirt_sway": 0.62, "skirt_spring": 34.0, "skirt_damping": 10.5,
			"hair_spring": 38.0, "hair_damping": 10.0,
		}, true)
	elif id == "girl2":
		profile.merge({
			"walk_stride_scale": 0.92, "run_stride_scale": 0.94,
			"walk_arm_scale": 0.82, "run_arm_scale": 0.92, "elbow_scale": 0.88,
			"pelvis_yaw_scale": 1.12, "pelvis_roll_scale": 1.12,
			"torso_yaw_scale": 0.88, "torso_roll_scale": 0.92,
			"lean_scale": 0.92, "lateral_sway_scale": 1.08, "chest_share": 0.36, "arm_open_scale": 0.88,
		}, true)
	elif id == "golden_girl":
		profile.merge({
			"walk_stride_scale": 0.86, "run_stride_scale": 0.90,
			"walk_arm_scale": 0.76, "run_arm_scale": 0.88, "elbow_scale": 0.86,
			"pelvis_yaw_scale": 1.04, "pelvis_roll_scale": 1.08,
			"torso_yaw_scale": 0.84, "torso_roll_scale": 0.88,
			"lean_scale": 0.88, "lateral_sway_scale": 0.92, "chest_share": 0.32, "arm_open_scale": 0.84,
			"skirt_sway": 0.76, "skirt_spring": 22.0, "skirt_damping": 8.0,
			"hair_spring": 28.0, "hair_damping": 8.5,
		}, true)
	elif id == "white_bride":
		profile.merge({
			"walk_stride_scale": 0.84, "run_stride_scale": 0.88,
			"walk_arm_scale": 0.74, "run_arm_scale": 0.86, "elbow_scale": 0.84,
			"pelvis_yaw_scale": 1.02, "pelvis_roll_scale": 1.06,
			"torso_yaw_scale": 0.82, "torso_roll_scale": 0.86,
			"lean_scale": 0.86, "lateral_sway_scale": 0.90, "chest_share": 0.30, "arm_open_scale": 0.82,
			"skirt_sway": 0.70, "skirt_spring": 19.0, "skirt_damping": 7.8,
			"hair_spring": 26.0, "hair_damping": 8.2,
		}, true)
	return profile

## Hero the player picked in the lobby carousel ("" when the custom character is selected). Before any choice was made
## the default hero for the stored gender is used (Boy2 for male, Girl2 for female).
static func selected_id() -> String:
	var id := str(SettingsStore.get_value("character", "hero", ""))
	if id == "":
		id = default_id(str(SettingsStore.get_value("character", "gender", "male")))
	return id if not get_def(id).is_empty() and available(id) else ""

## Skinned GLB -> game character (same node contract as CharacterBuilder.build). Null when the file is missing.
static func build(id: String) -> Node3D:
	var def := get_def(id)
	if def.is_empty() or not available(id): return null
	var scene := load(path_of(id)) as PackedScene
	if scene == null: return null
	var model := scene.instantiate() as Node3D
	var skel := _find_skeleton(model)
	if skel == null: return null
	_fix_materials(model, id)
	var root := Node3D.new()
	root.name = "Character"
	var rig := Node3D.new()
	rig.name = "rig"
	root.add_child(rig)
	rig.add_child(model)
	var rest := {}                      # bone -> position in rig space (the model sits at the origin, unscaled)
	var skeleton_to_rig := _transform_to_ancestor(skel, rig)
	for i in skel.get_bone_count():
		rest[skel.get_bone_name(i)] = (skeleton_to_rig * skel.get_bone_global_rest(i)).origin
	var proxies := {}
	for part in ["body", "hips", "chest", "head", "hair", "skirt_f", "skirt_b", "skirt_l", "skirt_r"]:
		var bone := {"body": "spine", "hips": "pelvis"}.get(part, part) as String
		proxies[part] = _pivot(rig, part + "_pivot", rest.get(bone, Vector3.ZERO))
	for side in ["l", "r"]:
		var arm := _pivot(rig, "arm_" + side + "_pivot", rest.get("arm_" + side, Vector3.ZERO))
		var fore := _pivot(arm, "fore_" + side + "_pivot", rest.get("fore_" + side, Vector3.ZERO) - arm_pos(rest, "arm_" + side))
		var hand := _pivot(fore, "hand_" + side + "_pivot", rest.get("hand_" + side, Vector3.ZERO) - arm_pos(rest, "fore_" + side))
		var leg := _pivot(rig, "leg_" + side + "_pivot", rest.get("leg_" + side, Vector3.ZERO))
		var shin := _pivot(leg, "shin_" + side + "_pivot", rest.get("shin_" + side, Vector3.ZERO) - arm_pos(rest, "leg_" + side))
		var foot := _pivot(shin, "foot_" + side + "_pivot", rest.get("foot_" + side, Vector3.ZERO) - arm_pos(rest, "shin_" + side))
		proxies["arm_" + side] = arm; proxies["fore_" + side] = fore; proxies["hand_" + side] = hand
		proxies["leg_" + side] = leg; proxies["shin_" + side] = shin; proxies["foot_" + side] = foot
	var profile := gait_profile(id)
	var sync := RigSync.new()
	sync.name = "RigSync"
	sync.leg_scale = 1.0
	sync.secondary = true
	root.add_child(sync)
	sync.setup(skel, proxies)
	sync.set_secondary_profile(profile)
	rig.add_child(CharacterBuilder._blob_shadow(0.5))
	var parts := {"root": rig}
	for part in proxies: parts[part] = proxies[part]
	var hip: Vector3 = rest.get("leg_l", Vector3(0, 0.88, 0))
	parts["_thigh_len"] = hip.y - float((rest.get("shin_l", Vector3(0, 0.44, 0)) as Vector3).y)
	parts["_shin_len"] = float((rest.get("shin_l", Vector3.ZERO) as Vector3).y) - float((rest.get("foot_l", Vector3.ZERO) as Vector3).y)
	parts["_gait_profile"] = profile
	root.set_meta("parts", parts)
	root.set_meta("gait_profile", profile)
	root.set_meta("gender", str(def["gender"]))
	root.set_meta("outfit_id", outfit_for(id))
	root.set_meta("height", float(def["height"]))
	root.set_meta("imported", true)
	root.set_meta("hero", id)
	return root

static func arm_pos(rest: Dictionary, bone: String) -> Vector3:
	return rest.get(bone, Vector3.ZERO)

static func _pivot(parent: Node3D, pname: String, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = pname
	n.position = pos
	parent.add_child(n)
	return n

static func _find_skeleton(node: Node) -> Skeleton3D:
	var found := node.find_children("*", "Skeleton3D", true, false)
	return found[0] as Skeleton3D if not found.is_empty() else null

## Compose local transforms up to an ancestor; works before the rig enters the SceneTree.
static func _transform_to_ancestor(node: Node3D, ancestor: Node3D) -> Transform3D:
	var result := Transform3D.IDENTITY
	var current: Node = node
	while current != null and current != ancestor:
		if current is Node3D:
			result = (current as Node3D).transform * result
		current = current.get_parent()
	return result

## glTF import leaves vertex colours unused and culls back faces; the baked colours / textures are the look, and thin
## cloth must show from both sides.
static func _fix_materials(model: Node, id: String) -> void:
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		m.visibility_range_end = 60.0
		m.ignore_occlusion_culling = true
		if m.mesh == null: continue
		for s in m.mesh.get_surface_count():
			var mat := m.mesh.surface_get_material(s)
			if mat is BaseMaterial3D:
				var bm := (mat as BaseMaterial3D).duplicate() as BaseMaterial3D
				bm.cull_mode = BaseMaterial3D.CULL_DISABLED
				if bm.albedo_texture == null:
					bm.vertex_color_use_as_albedo = true
				m.mesh.surface_set_material(s, bm)

## Plays an idle loop on a lobby preview (the driver is normally ticked by PlayerView).
static func attach_idle(character: Node3D) -> void:
	if character == null or not character.has_meta("parts"): return
	var ticker := OwnerIdle.new()
	ticker.name = "IdleTicker"
	character.add_child(ticker)
	ticker.driver.bind(character.get_meta("parts") as Dictionary)
	ticker.driver.set_state("idle", 0.0)

class OwnerIdle extends Node:
	var driver := AnimationDriver.new()
	func _process(delta: float) -> void:
		driver.update(delta)

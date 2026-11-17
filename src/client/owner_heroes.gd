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
	{"id": "boy2", "emote": "flex", "gender": "male", "name": "Night Prince", "fa": "شاهزادهٔ شب", "file": "boy2.glb", "height": 1.80,
		"gait": {"stride": 1.06, "pelvis_yaw": 0.8, "pelvis_roll": 0.75, "torso_yaw": 1.0, "arm": 1.05, "elbow": 0.0, "lean": 0.015, "sway": 0.9, "move_amp": 1.0}},
	{"id": "girl2", "emote": "curtsy", "gender": "female", "name": "Silver Maiden", "fa": "دختر نقره‌ای", "file": "girl2.glb", "height": 1.70,
		"gait": {"stride": 0.94, "pelvis_yaw": 1.25, "pelvis_roll": 1.3, "torso_yaw": 0.8, "arm": 0.8, "elbow": 0.12, "sway": 1.35, "move_amp": 0.9}},
	{"id": "golden_girl", "emote": "curtsy", "gender": "female", "name": "Golden Lady", "fa": "بانوی طلایی", "file": "golden_girl.glb", "height": 1.72,
		"gait": {"stride": 0.9, "pelvis_yaw": 1.35, "pelvis_roll": 1.4, "torso_yaw": 0.75, "arm": 0.7, "elbow": 0.18, "sway": 1.4, "move_amp": 0.8}},
	{"id": "white_bride", "emote": "curtsy", "gender": "female", "name": "White Bride", "fa": "عروس سفید", "file": "white_bride.glb", "height": 1.70,
		"gait": {"stride": 0.85, "pelvis_yaw": 1.15, "pelvis_roll": 1.2, "torso_yaw": 0.7, "arm": 0.6, "elbow": 0.25, "sway": 1.2, "move_amp": 0.75}},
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
	var skel_in_rig := _transform_in(rig, skel)   # not in the tree yet, so global_transform would be identity (and log errors)
	var rest := {}                      # bone -> position in rig space (the model sits at the origin, unscaled)
	for i in skel.get_bone_count():
		rest[skel.get_bone_name(i)] = (skel_in_rig * skel.get_bone_global_rest(i)).origin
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
	var sync := RigSync.new()
	sync.name = "RigSync"
	sync.leg_scale = 1.0
	sync.secondary = true
	root.add_child(sync)
	sync.setup(skel, proxies)
	rig.add_child(CharacterBuilder._blob_shadow(0.5))
	var parts := {"root": rig}
	for part in proxies: parts[part] = proxies[part]
	var hip: Vector3 = rest.get("leg_l", Vector3(0, 0.88, 0))
	parts["_thigh_len"] = hip.y - float((rest.get("shin_l", Vector3(0, 0.44, 0)) as Vector3).y)
	parts["_shin_len"] = float((rest.get("shin_l", Vector3.ZERO) as Vector3).y) - float((rest.get("foot_l", Vector3.ZERO) as Vector3).y)
	parts["_gait_style"] = def.get("gait", {})
	root.set_meta("parts", parts)
	root.set_meta("gender", str(def["gender"]))
	root.set_meta("outfit_id", outfit_for(id))
	root.set_meta("height", float(def["height"]))
	root.set_meta("imported", true)
	root.set_meta("hero", id)
	return root

## Transform of `node` relative to its ancestor `ancestor`, usable before either is inside the scene tree.
static func _transform_in(ancestor: Node, node: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var n: Node = node
	while n != null and n != ancestor:
		if n is Node3D: t = (n as Node3D).transform * t
		n = n.get_parent()
	return t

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

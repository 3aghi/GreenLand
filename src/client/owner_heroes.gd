# STATUS: DONE
# PHASE: 9
# DEPENDS: client/animation_driver.gd, client/rig_sync.gd, assets/characters/owner/*.glb
# SPEC: The playable hero(es): skinned VRM-rigged humanoids. Registry + loader: every GLB is a skinned VRM humanoid (J_Bip_*
#   bones, T-pose). build() wraps one in the same "parts" proxy layout the procedural characters use and RigSync retargets
#   the driver's rotations onto the VRM bones (arms hung down from the T-pose), so AnimationDriver / PlayerView animate it
#   unchanged (IK gait, attacks, emotes ...). Outfit id form: "hero_<id>". Only Lyra (our own base woman) is registered for now.
class_name OwnerHeroes
extends RefCounted

const PREFIX := "hero_"
const DIR := "res://assets/characters/vrm/"

const HEROES := [
	# Lyra: our own base woman (tools/modelgen/mh_build.py, CC0 MakeHuman body). Minimal cover so any outfit fits the real body; skin tone is the
	# player's slider (material "*_skin" is multiplied by the tone), the ponytail is a separate GLB, and J_Sec_* bones jiggle (see RigSync.springs).
	{"id": "lyra", "emote": "curtsy", "gender": "female", "name": "Lyra", "fa": "لیرا", "file": "lyra.glb", "height": 1.70, "vrm": true, "flip": true,
		"hair": "lyra_hair_ponytail.glb", "springs": true, "skin_tone": true,
		"gait": {"stride": 0.97, "pelvis_yaw": 0.75, "pelvis_roll": 0.55, "torso_yaw": 0.5, "arm": 0.8, "elbow": 0.12, "sway": 0.7, "move_amp": 0.95}},
]
## Standard VRM humanoid bones behind the contract names the animation layer uses.
const VRM_MAP := {
	"pelvis": "J_Bip_C_Hips", "spine": "J_Bip_C_Spine", "chest": "J_Bip_C_Chest", "neck": "J_Bip_C_Neck", "head": "J_Bip_C_Head",
	"arm_l": "J_Bip_L_UpperArm", "fore_l": "J_Bip_L_LowerArm", "hand_l": "J_Bip_L_Hand",
	"leg_l": "J_Bip_L_UpperLeg", "shin_l": "J_Bip_L_LowerLeg", "foot_l": "J_Bip_L_Foot",
	"arm_r": "J_Bip_R_UpperArm", "fore_r": "J_Bip_R_LowerArm", "hand_r": "J_Bip_R_Hand",
	"leg_r": "J_Bip_R_UpperLeg", "shin_r": "J_Bip_R_LowerLeg", "foot_r": "J_Bip_R_Foot",
}
## Autodesk Biped ("Bip001 ...") rigs, e.g. the winged fae. Bone names carry a numeric suffix, so they are matched by prefix.
const BIPED_MAP := {
	"pelvis": "Bip001 Pelvis", "spine": "Bip001 Spine", "chest": "Bip001 Spine1", "neck": "Bip001 Neck", "head": "Bip001 Head",
	"arm_l": "Bip001 L UpperArm", "fore_l": "Bip001 L Forearm", "hand_l": "Bip001 L Hand",
	"leg_l": "Bip001 L Thigh", "shin_l": "Bip001 L Calf", "foot_l": "Bip001 L Foot",
	"arm_r": "Bip001 R UpperArm", "fore_r": "Bip001 R Forearm", "hand_r": "Bip001 R Hand",
	"leg_r": "Bip001 R Thigh", "shin_r": "Bip001 R Calf", "foot_r": "Bip001 R Foot",
}
const ARM_OUT := 0.2   # sideways lean of the arms in the A-pose the driver's "arms hang down" convention expects
const DEFAULT_MALE := "lyra"
const DEFAULT_FEMALE := "lyra"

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
	return "" if d.is_empty() else str(d.get("dir", DIR)) + str(d["file"])

static func available(id: String) -> bool:
	var p := path_of(id)
	return p != "" and ResourceLoader.exists(p)

static func default_id(gender: String) -> String:
	return DEFAULT_FEMALE if gender == "female" else DEFAULT_MALE

static func outfit_for(id: String) -> String:
	return PREFIX + id

## "hero_kuro" -> "kuro"; anything else -> "".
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
	_attach_hair(model, skel, def)
	_fix_materials(model, id)
	var root := Node3D.new()
	root.name = "Character"
	var rig := Node3D.new()
	rig.name = "rig"
	root.add_child(rig)
	rig.add_child(model)
	var vrm := bool(def.get("vrm", false))
	var bmap: Dictionary = BIPED_MAP if str(def.get("rig", "vrm")) == "biped" else VRM_MAP
	if vrm: _vrm_fit(model, skel, def, bmap)
	var skel_in_rig := _transform_in(rig, skel)   # not in the tree yet, so global_transform would be identity (and log errors)
	var rest := {}                      # bone -> position in rig space (the model sits at the origin, unscaled)
	if vrm:
		for c in bmap:
			var bi := _find_bone(skel, str(bmap[c]))
			if bi >= 0: rest[c] = (skel_in_rig * skel.get_bone_global_rest(bi)).origin
	else:
		for i in skel.get_bone_count():
			rest[skel.get_bone_name(i)] = (skel_in_rig * skel.get_bone_global_rest(i)).origin
	var proxies := {}
	for part in ["body", "hips", "chest", "head", "hair", "skirt_f", "skirt_b", "skirt_l", "skirt_r"]:
		var bone := {"body": "spine", "hips": "pelvis"}.get(part, part) as String
		proxies[part] = _pivot(rig, part + "_pivot", rest.get(bone, Vector3.ZERO))
	for side in ["l", "r"]:
		var arm := _pivot(rig, "arm_" + side + "_pivot", rest.get("arm_" + side, Vector3.ZERO))
		var fore_off: Vector3 = rest.get("fore_" + side, Vector3.ZERO) - arm_pos(rest, "arm_" + side)
		var hand_off: Vector3 = rest.get("hand_" + side, Vector3.ZERO) - arm_pos(rest, "fore_" + side)
		if vrm:   # the T-pose arm is horizontal; the proxies describe the hanging arm the driver animates
			fore_off = Vector3(0, -fore_off.length(), 0)
			hand_off = Vector3(0, -hand_off.length(), 0)
		var fore := _pivot(arm, "fore_" + side + "_pivot", fore_off)
		var hand := _pivot(fore, "hand_" + side + "_pivot", hand_off)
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
	if bool(def.get("springs", false)): sync.setup_springs()
	if vrm:
		sync.retarget = _vrm_retarget(skel, skel_in_rig, bmap)
		for k in skel.get_bone_count():       # loose hair strands sway (VRM spring bones are not simulated)
			if not bool(def.get("springs", false)) and skel.get_bone_name(k).begins_with("J_Sec_Hair") and not skel.get_bone_name(k).ends_with("_end"):
				sync.sway_bones.append({"i": k, "rest": skel.get_bone_rest(k).basis.get_rotation_quaternion(), "ph": float(k) * 0.7})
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

## Scale the model to the hero's height and turn it to face -Z (the game's forward).
static func _vrm_fit(model: Node3D, skel: Skeleton3D, def: Dictionary, bmap: Dictionary = VRM_MAP) -> void:
	var head := _find_bone(skel, str(bmap["head"]))
	var head_y := (_transform_in(model, skel) * skel.get_bone_global_rest(head)).origin.y
	# Some auto-rigged models (Hanieh) have their origin at the pelvis, so the feet sit far below y=0: measure the height from
	# the feet, not from the origin, and lift the model so the soles touch the floor (otherwise she is too big and sunk in).
	var foot := _find_bone(skel, str(bmap.get("foot_l", "")))
	var lift := 0.0
	if foot >= 0:
		var foot_y := (_transform_in(model, skel) * skel.get_bone_global_rest(foot)).origin.y
		if absf(foot_y - 0.07) > 0.15: lift = foot_y - 0.07
	model.scale = Vector3.ONE * (float(def["height"]) / maxf((head_y - lift) * 1.13, 0.5))
	model.position.y = -lift * model.scale.y
	if bool(def.get("flip", false)): model.rotation.y = PI

## Per contract bone: the matrices that turn the driver's rig-space rotation into the VRM bone's local pose
## (q = Gb^-1 * Gp * Hp^-1 * P * Hb, with H = rest pose after hanging the arms down), see RigSync.
static func _vrm_retarget(skel: Skeleton3D, skel_in_rig: Transform3D, bmap: Dictionary = VRM_MAP) -> Dictionary:
	var m := skel_in_rig.basis.orthonormalized()
	var offs := {}                       # arm bone index -> rotation that hangs the T-pose arm down
	for side in ["l", "r"]:
		var ia := _find_bone(skel, str(bmap["arm_" + side]))
		var ie := _find_bone(skel, str(bmap["fore_" + side]))
		if ia < 0 or ie < 0: continue
		var dir := ((skel_in_rig * skel.get_bone_global_rest(ie)).origin - (skel_in_rig * skel.get_bone_global_rest(ia)).origin).normalized()
		var target := Vector3(signf(dir.x) * ARM_OUT, -1.0, 0.0).normalized()
		offs[ia] = Basis(Quaternion(dir, target))
	var out := {}
	for c in bmap:
		var i := _find_bone(skel, str(bmap[c]))
		if i < 0: continue
		var p := skel.get_bone_parent(i)
		var gp := _vrm_g(skel, m, p)
		var follow := []     # VRM1 constraint bones (J_Aim_L_*) hang off the shoulder and must turn with the upper arm
		if c.begins_with("arm_"):
			var tag := "J_Aim_%s_" % c.substr(4).to_upper()
			for k in skel.get_bone_count():
				if skel.get_bone_name(k).begins_with(tag) and skel.get_bone_parent(k) == p:
					follow.append({"i": k, "rest": skel.get_bone_rest(k).basis.get_rotation_quaternion()})
		out[c] = {"i": i, "follow": follow, "rest": skel.get_bone_rest(i).basis.get_rotation_quaternion(),
			"a": _vrm_g(skel, m, i).inverse() * gp * _vrm_h(skel, m, p, offs).inverse(), "h": _vrm_h(skel, m, i, offs)}
	return out

## Exact bone lookup, falling back to a match that ignores a trailing numeric suffix ("Bip001 Spine_04" == "Bip001 Spine").
static func _find_bone(skel: Skeleton3D, bone_name: String) -> int:
	var i := skel.find_bone(bone_name)
	if i >= 0: return i
	for k in skel.get_bone_count():
		var n := skel.get_bone_name(k)
		var cut := n.rfind("_")
		if cut > 0 and n.substr(cut + 1).is_valid_int() and n.substr(0, cut) == bone_name: return k
	return -1

static func _vrm_g(skel: Skeleton3D, m: Basis, i: int) -> Basis:
	return Basis.IDENTITY if i < 0 else m * skel.get_bone_global_rest(i).basis.orthonormalized()

static func _vrm_h(skel: Skeleton3D, m: Basis, i: int, offs: Dictionary) -> Basis:
	var j := i
	while j >= 0:
		if offs.has(j): return (offs[j] as Basis) * _vrm_g(skel, m, i)
		j = skel.get_bone_parent(j)
	return _vrm_g(skel, m, i)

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
## 0..1 slider (0 = lightest, 1 = darkest) -> skin colour the vertex-colour multipliers (lips, blush) sit on.
const SKIN_TONES := [Color("f4d8c3"), Color("e3b997"), Color("c58d68"), Color("90603f"), Color("5a3724"), Color("341e15")]
static func skin_tone_color(t: float) -> Color:
	var f := clampf(t, 0.0, 1.0) * float(SKIN_TONES.size() - 1)
	var i := mini(int(f), SKIN_TONES.size() - 2)
	return (SKIN_TONES[i] as Color).lerp(SKIN_TONES[i + 1] as Color, f - float(i))

## Re-tints a built character's skin (lobby slider); safe on heroes without a tone slot.
static func apply_skin_tone(character: Node, t: float) -> void:
	for mi in character.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null: continue
		for s in m.mesh.get_surface_count():
			var mat := m.get_active_material(s) as BaseMaterial3D
			if mat != null and "_skin" in mat.resource_name:
				var own := mat.duplicate() as BaseMaterial3D       # per-instance: the mesh's material is shared by every Lyra on screen
				own.albedo_color = skin_tone_color(t)
				m.set_surface_override_material(s, own)

## Applies a decoded CharacterLook to a built owner hero: skin tone + the garments in the "wear" bitmask (only Lyra has garments).
static func apply_look(character: Node, hero_id: String, look: Dictionary) -> void:
	if look.has("tone"): apply_skin_tone(character, float(look["tone"]) / 100.0)
	if hero_id != "lyra": return
	var wear := int(look.get("wear", CharacterLook.DEFAULT_WEAR))
	for i in CharacterLook.GARMENTS.size():
		var gid := str(CharacterLook.GARMENTS[i])
		if (wear >> i) & 1 == 1: attach_garment(character, gid, hero_id)
		else: remove_garment(character, gid)
	var rs := character.find_children("*", "Node", true, false).filter(func(n): return n.has_method("set_breast_support"))
	for n in rs: n.set_breast_support(1.0 if (wear & 1) == 1 else 0.0)

## Hair is its own GLB skinned to the same bone names: re-parent its mesh under the body skeleton so it follows (and springs with) it.
static func _attach_hair(model: Node3D, skel: Skeleton3D, def: Dictionary) -> void:
	var hf := str(def.get("hair", ""))
	if hf == "": return
	var ps := load(str(def.get("dir", DIR)) + hf) as PackedScene
	if ps == null: return
	var hs := ps.instantiate()
	for mi in hs.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		m.get_parent().remove_child(m)
		m.owner = null          # avoids the engine's 'owner inconsistent' warning when reparenting from the instantiated scene
		skel.add_child(m)
		m.skeleton = NodePath("..")
		m.name = "Hair"
	hs.queue_free()

## Puts a garment (lyra_g_<gid>.glb: a skinned mesh cut to the body, same bone names) on a built character. Returns false if it can't.
static func attach_garment(character: Node, gid: String, hero_id: String = "lyra") -> bool:
	var skel := _find_skeleton(character)
	if skel == null: return false
	remove_garment(character, gid)
	var ps := load(str(get_def(hero_id).get("dir", DIR)) + hero_id + "_g_" + gid + ".glb") as PackedScene
	if ps == null: return false
	var gs := ps.instantiate()
	for mi in gs.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		m.get_parent().remove_child(m)
		m.owner = null          # avoids the engine's 'owner inconsistent' warning when reparenting from the instantiated scene
		skel.add_child(m)
		m.skeleton = NodePath("..")
		m.name = "G_" + gid
	_fix_materials(skel, hero_id)
	gs.queue_free()
	return true

static func remove_garment(character: Node, gid: String) -> void:
	var skel := _find_skeleton(character)
	if skel == null: return
	var old := skel.get_node_or_null("G_" + gid)
	if old != null:
		skel.remove_child(old)
		old.queue_free()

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
				var tints: Dictionary = get_def(id).get("tints", {})
				for key in tints:   # colour variants of a shared model: tint the materials whose name contains the key
					if str(key) in bm.resource_name.to_lower() or str(key) in m.name.to_lower():
						bm.albedo_color = tints[key]
				if bool(get_def(id).get("matte", false)):
					bm.metallic = 0.0
					bm.metallic_specular = 0.25
					bm.roughness = 0.85
					bm.roughness_texture = null
					bm.metallic_texture = null
				if "_hair" in bm.resource_name:   # strand-texture hair cards: alpha cut-out, double sided, no vertex colour
					bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
					bm.alpha_scissor_threshold = 0.45
					bm.cull_mode = BaseMaterial3D.CULL_DISABLED
					bm.vertex_color_use_as_albedo = false
					bm.roughness = 0.5
					bm.metallic_specular = 0.3
				elif bm.albedo_texture == null:
					bm.vertex_color_use_as_albedo = true
				if bool(get_def(id).get("skin_tone", false)) and "_skin" in bm.resource_name:
					bm.albedo_color = skin_tone_color(float(SettingsStore.get_value("character", "skin_tone", 0.3)))
					bm.roughness = 0.62
					var tp := str(get_def(id).get("dir", DIR)) + id + "_skin.png"   # face detail (lips, lids, nostrils, pores) painted in UV space
					if ResourceLoader.exists(tp): bm.albedo_texture = load(tp) as Texture2D
				m.mesh.surface_set_material(s, bm)

## Plays an idle loop on a lobby preview (the driver is normally ticked by PlayerView).
static func attach_idle(character: Node3D) -> void:
	if character == null or not character.has_meta("parts"): return
	var ticker := OwnerIdle.new()
	ticker.name = "IdleTicker"
	character.add_child(ticker)
	ticker.driver.bind(character.get_meta("parts") as Dictionary)
	ticker.driver.set_state("idle", 0.0)

## Lobby: tapping the stage plays the hero's next showcase animation (wave, cheer, dance, own emote, sword, bow, jump ...), then idle.
const PREVIEW_MOVES_MALE := ["wave", "cheer", "@own", "slash", "punch", "bow", "jump", "idle"]
const PREVIEW_MOVES_FEMALE := ["wave", "cheer", "dance", "@own", "bow", "jump", "idle"]

static func preview_next(character: Node3D) -> String:
	if character == null: return ""
	var ticker := character.get_node_or_null("IdleTicker") as OwnerIdle
	if ticker == null: return ""
	var moves: Array = PREVIEW_MOVES_MALE if gender_of(str(character.get_meta("hero", ""))) == "male" else PREVIEW_MOVES_FEMALE
	var i := (int(character.get_meta("preview_i", -1)) + 1) % moves.size()
	character.set_meta("preview_i", i)
	var st := str(moves[i])
	if st == "@own": st = str(get_def(str(character.get_meta("hero", ""))).get("emote", "cheer"))
	ticker.driver.set_state(st, 0.0)
	return st

class OwnerIdle extends Node:
	var driver := AnimationDriver.new()
	func _process(delta: float) -> void:
		driver.update(delta)

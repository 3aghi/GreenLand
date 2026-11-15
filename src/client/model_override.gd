# STATUS: DONE
# PHASE: 6
# DEPENDS: client/placeholder_factory.gd
# SPEC: Drop-in model loader. If res://assets/models/<kind>/<id>.glb|gltf exists it replaces the procedural model.
#   The imported scene is fitted to the procedural model's height, stood on y=0 and centred. Optional <id>.rot sidecar
#   (degrees) fixes facing. Clips named idle/walk/run/attack on an AnimationPlayer play by state; models without clips
#   get a simple body sway via the standard "body" part.
# API:
#   static func find(kind: String, id: String) -> String            # path or ""
#   static func wrap(kind: String, id: String, procedural: Node3D) -> Node3D   # returns override or `procedural`
class_name ModelOverride
extends RefCounted

const EXTS := ["glb", "gltf"]
const FOLDER := {"creature": "creatures", "node": "plants", "structure": "structures"}

static func find(kind: String, id: String) -> String:
	var folder: String = FOLDER.get(kind, "")
	if folder == "": return ""
	for e in EXTS:
		var p := "res://assets/models/%s/%s.%s" % [folder, id, e]
		if ResourceLoader.exists(p): return p
	return ""

static func wrap(kind: String, id: String, procedural: Node3D) -> Node3D:
	var path := find(kind, id)
	if path == "": return procedural
	var scene := load(path) as PackedScene
	if scene == null: return procedural
	var model := scene.instantiate() as Node3D
	if model == null: return procedural
	var target_h := 1.0
	if procedural != null:
		var pb := _aabb(procedural)
		if pb.size.y > 0.01: target_h = pb.size.y
	var root := Node3D.new()
	root.name = procedural.name if procedural != null else id
	var body := Node3D.new(); body.name = "body"
	root.add_child(body)
	body.add_child(model)
	var rot_path := path.get_basename() + ".rot"
	if FileAccess.file_exists(rot_path):
		model.rotation.y = deg_to_rad(float(FileAccess.get_file_as_string(rot_path).strip_edges()))
	var b := _aabb(model)
	var k := target_h / maxf(b.size.y, 0.001)
	model.scale = Vector3.ONE * k
	var c := Vector3(b.position.x + b.size.x * 0.5, b.position.y, b.position.z + b.size.z * 0.5) * k
	model.position = -c
	var parts := {"root": root, "body": body}
	root.set_meta("parts", parts)
	var ap := model.find_child("*", true, false) as AnimationPlayer
	for n in model.find_children("*", "AnimationPlayer", true, false):
		ap = n as AnimationPlayer
		break
	if ap != null:
		root.set_meta("anim_player", ap)
		for clip in ap.get_animation_list():
			var a := ap.get_animation(clip)
			if a != null and ("idle" in clip.to_lower() or "walk" in clip.to_lower() or "run" in clip.to_lower() or "gallop" in clip.to_lower()):
				a.loop_mode = Animation.LOOP_LINEAR
	if procedural != null: procedural.free()
	return root

## Clip name aliases per driver state: asset packs name their clips differently (Gallop, Punch, HitReact...).
const STATE_ALIASES := {
	"attack": ["attack", "punch", "bite", "headbutt", "slash", "claw"],
	"run": ["run", "gallop", "sprint", "walk"],
	"sprint": ["sprint", "run", "gallop"],
	"trot": ["trot", "walk", "run"],
	"gallop": ["gallop", "run", "sprint"],
	"crawl": ["crawl", "sneak"],
	"hover": ["hover", "fly", "glide"],
	"hurt": ["hurt", "hitreact", "hitrecieve", "stagger"],
	"death": ["death", "die", "fall"],
	"jump": ["jump", "leap"],
	"dodge": ["dodge", "evade", "roll"],
	"roll": ["roll", "dodge"],
	"block": ["block", "guard", "defend"],
	"guard": ["guard", "block", "idle"],
	"parry": ["parry", "counter"],
	"bow_draw": ["bow_draw", "draw", "aim", "shoot"],
	"aim": ["aim", "bow_draw", "draw"],
	"eat": ["eat", "eating", "consume"],
	"drink": ["drink", "drinking", "potion"],
	"fish": ["fish", "fishing", "cast"],
	"cheer": ["cheer", "victory", "celebrate"],
	"dance": ["dance", "emote"],
	"sit": ["sit", "sitting"],
	"sit_idle": ["sit", "sitting"],
	"sleep": ["sleep", "sleeping", "rest"],
	"sleep_idle": ["sleep", "sleeping", "rest"],
	"climb": ["climb", "climbing"],
	"swim": ["swim", "swimming", "paddle"],
	"glide": ["glide", "fly", "flying", "soar"],
	"fly": ["fly", "flying", "glide", "soar"],
	"ride": ["ride", "mounted", "riding"],
	"mounted": ["mounted", "ride", "riding"],
	"land": ["land", "landing"],
	"interact": ["interact", "gather", "use"],
	"craft": ["craft", "work", "hammer"],
	"pet": ["pet", "feed", "tame"],
	"salute": ["salute", "wave"],
	"stagger": ["stagger", "hurt", "hitreact"],
	"throw": ["throw", "cast"],
	"push": ["push", "shove"],
	"pull": ["pull", "drag"],
	"dig": ["dig", "gather"],
	"clap": ["clap", "cheer"],
	"point": ["point", "interact"],
	"laugh": ["laugh", "emote"],
	"cry": ["cry", "hurt"],
	"kneel": ["kneel", "sit"],
	"pray": ["pray", "cast"],
	"carry": ["carry", "walk"],
	"mount": ["mount", "ride"],
	"dismount": ["dismount", "jump_off"],
}

## Pure lookup (no playback): the clip for a driver state, "" if none. Exact clip names win over partial matches, so
## "idle" picks `Idle` and not `Idle_HitReact_Left`.
static func pick_clip(ap: AnimationPlayer, state: String) -> String:
	var want := state
	if state in ["gather", "mine", "chop", "cast"]: want = "attack"
	var wants: Array = STATE_ALIASES.get(want, [want])
	var names: Array = Array(ap.get_animation_list())
	for w in wants:
		for clip in names:
			var lc := String(clip).to_lower()
			if lc == String(w) or lc.ends_with("|" + String(w)): return String(clip)
		for clip in names:
			if String(w) in String(clip).to_lower(): return String(clip)
	for clip in names:
		var lc2 := String(clip).to_lower()
		if lc2 == "idle" or lc2.ends_with("|idle"): return String(clip)
	for clip in names:
		if "idle" in String(clip).to_lower(): return String(clip)
	return ""

## Picks the clip matching the driver state; called from AnimationDriver.update when the model has an AnimationPlayer.
static func play_for_state(root: Node3D, state: String) -> bool:
	var ap := root.get_meta("anim_player", null) as AnimationPlayer
	if ap == null: return false
	var best := pick_clip(ap, state)
	if best != "" and ap.current_animation != best: ap.play(best, 0.15)
	return best != ""

static func _aabb(n: Node3D) -> AABB:
	var box := AABB(); var first := true
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null: continue
		var xf := Transform3D.IDENTITY
		var cur: Node = mi
		while cur != null and cur != n:
			xf = (cur as Node3D).transform * xf
			cur = cur.get_parent()
		var bb := xf * mi.get_aabb()
		box = bb if first else box.merge(bb)
		first = false
	return box

# STATUS: DONE
# PHASE: 9
# DEPENDS: assets/models/heroes/*.glb (Quaternius modular women pack, see docs/THIRD_PARTY.md)
# SPEC: Catalogue of selectable lobby heroes: index 0 is the game's own customisable character (gender + outfit);
#   the others are ready-made rigged 3D heroes from the model library. Also loads a hero model, scales it to a
#   standard height, stands it on the ground and starts its idle animation. Pure functions, no autoloads.
class_name LobbyHeroes
extends RefCounted

const CUSTOM := "custom"
const HEIGHT := 1.78

const HEROES := [
	{"id": "custom", "name": "Custom Hero", "fa": "قهرمان دلخواه", "path": ""},
	{"id": "kuro", "name": "Kuro", "fa": "کورو", "path": "", "owner": true},
	{"id": "yuna", "name": "Yuna", "fa": "یونا", "path": "", "owner": true},
	{"id": "mika", "name": "Mika", "fa": "میکا", "path": "", "owner": true},
	{"id": "rin", "name": "Rin", "fa": "رین", "path": "", "owner": true},
	{"id": "hanieh", "name": "Hanieh", "fa": "هانیه", "path": "", "owner": true},
	{"id": "adventurer", "name": "Adventurer", "fa": "ماجراجو", "path": "res://assets/models/heroes/adventurer.glb"},
	{"id": "witch", "name": "Moon Witch", "fa": "جادوگر ماه", "path": "res://assets/models/heroes/witch.glb"},
	{"id": "medieval", "name": "Knight Lady", "fa": "بانوی شوالیه", "path": "res://assets/models/heroes/medieval.glb"},
	{"id": "punk", "name": "Street Rogue", "fa": "یاغی خیابان", "path": "res://assets/models/heroes/punk.glb"},
	{"id": "sci_fi_character", "name": "Star Pilot", "fa": "خلبان ستاره", "path": "res://assets/models/heroes/sci_fi_character.glb"},
	{"id": "soldier", "name": "Vanguard", "fa": "پیشرو", "path": "res://assets/models/heroes/soldier.glb"},
	{"id": "suit", "name": "Noble Envoy", "fa": "فرستادهٔ اشراف", "path": "res://assets/models/heroes/suit.glb"},
	{"id": "worker", "name": "Builder", "fa": "سازنده", "path": "res://assets/models/heroes/worker.glb"},
	{"id": "animated_woman", "name": "Wanderer", "fa": "سرگردان", "path": "res://assets/models/heroes/animated_woman.glb"},
]

static func count() -> int:
	return HEROES.size()

static func wrap_index(index: int) -> int:
	return posmod(index, HEROES.size())

static func entry(index: int) -> Dictionary:
	return HEROES[wrap_index(index)]

static func index_of(id: String) -> int:
	for i in HEROES.size():
		if str(HEROES[i]["id"]) == id:
			return i
	return 0

## Page dots for the carousel, e.g. index 2 of 4 -> "○ ○ ● ○".
static func dots(index: int) -> String:
	var parts: Array[String] = []
	for i in HEROES.size():
		parts.append("●" if i == wrap_index(index) else "○")
	return " ".join(parts)

static func is_owner(index: int) -> bool:
	return bool(entry(index).get("owner", false))

static func is_custom(index: int) -> bool:
	return str(entry(index)["id"]) == CUSTOM

## Loads a hero model standing on y=0, centred on x/z, scaled to HEIGHT. Returns null when the file is missing.
static func build_model(path: String, height: float = HEIGHT) -> Node3D:
	if path == "" or not ResourceLoader.exists(path):
		return null
	var scene := load(path) as PackedScene
	if scene == null:
		return null
	var model := scene.instantiate() as Node3D
	if model == null:
		return null
	var root := Node3D.new()
	root.add_child(model)
	var box := bounds(model)
	if box.size.y > 0.001:
		var k := height / box.size.y
		model.scale = Vector3.ONE * k
		model.position = Vector3(-(box.position.x + box.size.x * 0.5) * k, -box.position.y * k, -(box.position.z + box.size.z * 0.5) * k)
	play_idle(model)
	return root

static func bounds(node: Node) -> AABB:
	var result := AABB()
	var first := true
	for mi in _meshes(node):
		var b: AABB = mi.get_aabb()
		var xf := _relative_transform(mi, node)
		var tb := xf * b
		if first:
			result = tb
			first = false
		else:
			result = result.merge(tb)
	return result

static func _meshes(node: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if node is MeshInstance3D:
		out.append(node)
	for c in node.get_children():
		out.append_array(_meshes(c))
	return out

static func _relative_transform(node: Node3D, ancestor: Node) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != ancestor:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf

## Starts an idle-like clip (name contains "idle", else the first clip) and makes it loop.
static func play_idle(node: Node) -> bool:
	var players := node.find_children("*", "AnimationPlayer", true, false)
	for p in players:
		var ap := p as AnimationPlayer
		var pick := ""
		for clip in ap.get_animation_list():
			if str(clip) == "RESET":
				continue
			if pick == "":
				pick = str(clip)
			if str(clip).to_lower().contains("idle"):
				pick = str(clip)
				break
		if pick != "":
			var anim := ap.get_animation(pick)
			if anim != null:
				anim.loop_mode = Animation.LOOP_LINEAR
			ap.play(pick)
			return true
	return false

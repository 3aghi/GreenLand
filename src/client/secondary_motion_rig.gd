# STATUS: PARTIAL
## Quill code: compiles, not yet wired into the game.
# STATUS: QUILL EXPANSION
# SPEC: Lightweight spring-driven secondary motion for character hair, capes, tails, ears,
# wings, fins, scarves, quivers and loose straps. Additive only: never owns gameplay movement.
class_name SecondaryMotionRig
extends RefCounted

const MAX_STEP := 1.0 / 60.0
const MAX_SUBSTEPS := 6
const DEFAULT_STIFFNESS := 32.0
const DEFAULT_DAMPING := 8.5
const DEFAULT_LIMIT := 0.55

var root: Node3D
var profile := "player"
var _bones: Array[Dictionary] = []
var _velocity := Vector3.ZERO
var _acceleration := Vector3.ZERO
var _turn_rate := 0.0
var _vertical_speed := 0.0
var _strength := 1.0
var _enabled := true
var _clock := 0.0
var _last_update := 0.0

## Bind by semantic node names; missing optional parts are simply skipped.
func bind(p_root: Node3D, supplied_parts: Dictionary = {}, p_profile: String = "player") -> void:
	root = p_root
	profile = p_profile
	_bones.clear()
	var seen: Dictionary = {}
	for key in supplied_parts:
		var node := supplied_parts[key] as Node3D
		if node == null or not is_instance_valid(node): continue
		_register_node(node, str(key), seen)
	if root != null:
		for node in root.find_children("*", "Node3D", true, false):
			_register_node(node as Node3D, (node as Node).name, seen)

func _register_node(node: Node3D, semantic_name: String, seen: Dictionary) -> void:
	if node == null or seen.has(node.get_instance_id()): return
	var key := semantic_name.to_lower()
	var kind := _kind_for_name(key)
	if kind.is_empty(): return
	seen[node.get_instance_id()] = true
	var stiffness := DEFAULT_STIFFNESS
	var damping := DEFAULT_DAMPING
	var limit := DEFAULT_LIMIT
	var axis := Vector3(1, 0, 0)
	var response := Vector3(0.0, 0.0, 0.0)
	match kind:
		"hair":
			stiffness = 25.0; damping = 7.0; limit = 0.32
			response = Vector3(0.012, 0.035, 0.04)
		"cape", "cloth":
			stiffness = 18.0; damping = 6.2; limit = 0.7
			response = Vector3(0.08, 0.04, 0.13)
		"tail":
			stiffness = 22.0; damping = 7.2; limit = 0.62
			axis = Vector3(0, 1, 0)
			response = Vector3(0.03, 0.16, 0.05)
		"ear":
			stiffness = 34.0; damping = 8.0; limit = 0.38
			axis = Vector3(0, 0, 1)
			response = Vector3(0.04, 0.02, 0.08)
		"wing", "fin":
			stiffness = 26.0; damping = 7.5; limit = 0.48
			axis = Vector3(0, 0, 1)
			response = Vector3(0.05, 0.04, 0.08)
		"scarf", "strap":
			stiffness = 16.0; damping = 5.8; limit = 0.55
			response = Vector3(0.06, 0.03, 0.1)
		"quiver", "backpack":
			stiffness = 42.0; damping = 10.0; limit = 0.16
			response = Vector3(0.02, 0.04, 0.03)
		"mane":
			stiffness = 24.0; damping = 7.0; limit = 0.28
			response = Vector3(0.02, 0.03, 0.07)
	var rest := node.rotation
	_bones.append({
		"node": node,
		"kind": kind,
		"rest": rest,
		"axis": axis,
		"angle": 0.0,
		"speed": 0.0,
		"applied": Vector3.ZERO,
		"stiffness": stiffness,
		"damping": damping,
		"limit": limit,
		"response": response,
		"phase": float(hash(semantic_name) % 1000) * 0.00628,
	})

func _kind_for_name(value: String) -> String:
	if value in ["hair", "hair_back", "hair_front", "ponytail", "braid"]: return "hair"
	if "cape" in value or "train" in value or "skirt_cloth" in value: return "cape"
	if "tail" in value: return "tail"
	if "ear" in value: return "ear"
	if "wing" in value: return "wing"
	if "fin" in value: return "fin"
	if "scarf" in value or "veil" in value: return "scarf"
	if "strap" in value: return "strap"
	if "quiver" in value: return "quiver"
	if "backpack" in value or "satchel" in value: return "backpack"
	if "mane" in value or "crest" in value: return "mane"
	return ""

## Feed actual local velocity and acceleration. This is visual lag only.
func set_motion(velocity: Vector3, acceleration: Vector3, turn_rate: float = 0.0, vertical_speed: float = 0.0) -> void:
	_velocity = velocity
	_acceleration = acceleration
	_turn_rate = clampf(turn_rate, -8.0, 8.0)
	_vertical_speed = clampf(vertical_speed, -20.0, 20.0)

func set_strength(value: float) -> void:
	_strength = clampf(value, 0.0, 2.0)

func set_enabled(value: bool) -> void:
	_enabled = value
	if not value: reset()

func reset() -> void:
	for entry in _bones:
		var node := entry["node"] as Node3D
		if is_instance_valid(node):
			node.rotation = entry["rest"]
		entry["angle"] = 0.0
		entry["speed"] = 0.0
		entry["applied"] = Vector3.ZERO

func update(delta: float) -> void:
	if not _enabled or delta <= 0.0 or _bones.is_empty(): return
	_clock += delta
	var remaining := minf(delta, MAX_STEP * MAX_SUBSTEPS)
	var steps := clampi(int(ceil(remaining / MAX_STEP)), 1, MAX_SUBSTEPS)
	var dt := remaining / float(steps)
	for entry in _bones:
		var node := entry["node"] as Node3D
		if not is_instance_valid(node): continue
		# AnimationDriver resets to the authored rest pose each frame, so this offset is added once.
		var response: Vector3 = entry["response"]
		var target := -_acceleration.x * response.x - _acceleration.z * response.z
		target += -_turn_rate * response.y
		if entry["kind"] == "cape" or entry["kind"] == "scarf" or entry["kind"] == "strap":
			target += -_vertical_speed * 0.006
		if entry["kind"] == "wing" or entry["kind"] == "fin":
			target += sin(_clock * 5.0 + float(entry["phase"])) * 0.035
		if entry["kind"] == "tail" or entry["kind"] == "mane":
			target += sin(_clock * 2.8 + float(entry["phase"])) * 0.055
		if entry["kind"] == "ear":
			target += sin(_clock * 3.4 + float(entry["phase"])) * 0.025
		target = clampf(target, -float(entry["limit"]), float(entry["limit"]))
		var angle := float(entry["angle"])
		var speed := float(entry["speed"])
		for step in steps:
			var force := (target - angle) * float(entry["stiffness"]) - speed * float(entry["damping"])
			speed += force * dt
			angle += speed * dt
			angle = clampf(angle, -float(entry["limit"]), float(entry["limit"]))
		entry["angle"] = angle
		entry["speed"] = speed
		var axis: Vector3 = entry["axis"]
		var offset := axis * angle * _strength
		if entry["kind"] == "cape" or entry["kind"] == "cloth":
			offset.z += sin(_clock * 2.1 + float(entry["phase"])) * 0.025 * _strength
		entry["applied"] = offset
		node.rotation += offset

## Useful for debug overlays and rig diagnostics.
func status() -> Dictionary:
	var live := 0
	var kinds: Dictionary = {}
	for entry in _bones:
		if is_instance_valid(entry["node"]):
			live += 1
			var kind := str(entry["kind"])
			kinds[kind] = int(kinds.get(kind, 0)) + 1
	return {"profile": profile, "bound": live, "kinds": kinds, "enabled": _enabled, "strength": _strength}

func part_count(kind: String = "") -> int:
	var total := 0
	for entry in _bones:
		if is_instance_valid(entry["node"]) and (kind.is_empty() or str(entry["kind"]) == kind):
			total += 1
	return total

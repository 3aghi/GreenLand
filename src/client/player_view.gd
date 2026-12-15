# STATUS: DONE
# PHASE: 1
# DEPENDS: client/placeholder_factory.gd, client/animation_driver.gd
# SPEC: Visual player avatar with name tag, equipment sockets, animation and smoothed remote movement.
class_name PlayerView
extends Node3D

const REMOTE_SMOOTH := 12.0
var player_id := ""
var display_name := ""
var avatar: Node3D
var name_tag: Label3D
var equipment_points: Dictionary = {}
var animation := AnimationDriver.new()
var _target_position := Vector3.ZERO
var _target_yaw := 0.0
var _has_target := false
# Locomotion is derived from real displacement (works for the local player and remote players alike).
const MOVE_START_SPEED := 0.6      # m/s (smoothed) to start walking
const MOVE_STOP_SPEED := 0.25      # m/s (smoothed) to go back to idle
const RUN_SPEED := 5.6             # m/s and above plays the run cycle
const TELEPORT_SPEED := 30.0       # a jump this fast is a teleport/respawn, not locomotion
var _prev_pos := Vector3.ZERO
var _has_prev := false
var _move_speed := 0.0
# Additive ambient gestures layered after AnimationDriver; never replace its locomotion/action states.
var _anim_parts: Dictionary = {}
var _idle_rng := RandomNumberGenerator.new()
var _idle_scene := ""
var _idle_scene_time := 0.0
var _idle_scene_duration := 0.0
var _idle_scene_delay := 0.0
var _idle_scene_direction := 1.0
const IDLE_SCENE_MIN_DELAY := 10.0
const IDLE_SCENE_MAX_DELAY := 17.0
const SWIM_DEPTH := 0.9               # water deeper than this (m) at the feet = swimming
const SWIM_FLOAT := 0.55
var _locomoting := false
var _idle_clock := 0.0
var _next_fidget := 10.0
var rest_state := ""              # "sit" / "sleep" while resting
var sitting := false              # emote "sit": stays seated until the player moves
var diving := false               # DiveSystem: swimming / diving (host-authoritative): below the surface the avatar stays at its real depth
var swimming := false             # standing in deep water: front crawl, body floats at the surface
var mounted := false               # seated on a mount (see MountRider): plays "ride" instead of walk/run
var seat_height := 0.0
# Fall after being shot/hooked off a flying mount (play_fall): the avatar drops from `_fall_h` with real gravity, tumbling.
var _fall_h := 0.0
var _fall_v := 0.0
var _fall_spin := 0.0
signal landed(hard: bool)

func setup(p_id: String, p_name: String = "", gender: String = "male", outfit_id: String = "starter") -> void:
	player_id = p_id
	display_name = p_name if not p_name.is_empty() else p_id
	if avatar != null:
		avatar.queue_free()
	avatar = PlaceholderFactory.make_player(p_id, gender, outfit_id)
	add_child(avatar)
	_anim_parts = PlaceholderFactory.parts_of(avatar)
	animation.bind(_anim_parts)
	_idle_rng.randomize()
	_idle_scene = ""
	_idle_scene_time = 0.0
	_idle_scene_duration = 0.0
	_idle_scene_delay = _idle_rng.randf_range(6.0, 10.0)
	_create_name_tag()
	_create_equipment_points()
	WorldLod.attach(self, "player", p_id, 2.2)

func set_display_name(value: String) -> void:
	display_name = value
	if is_instance_valid(name_tag):
		name_tag.text = value

## Utopia-style nametag: white in safe zone, green peace, red chaos.
func set_name_style(in_safe_zone: bool, pvp_on: bool) -> void:
	if not is_instance_valid(name_tag):
		return
	if in_safe_zone:
		name_tag.modulate = Color(1.0, 1.0, 1.0)
	elif pvp_on:
		name_tag.modulate = Color(1.0, 0.35, 0.3)
	else:
		name_tag.modulate = Color(0.55, 1.0, 0.65)

func set_remote_target(pos: Vector3, yaw: float) -> void:
	_target_position = pos
	_target_yaw = yaw
	_has_target = true

## Deprecated: locomotion now follows real displacement (see _update_locomotion). Kept so older callers compile.
func set_motion(_moving: bool, _speed: float = 1.0) -> void:
	pass

## Horizontal speed (m/s) used for locomotion, smoothed. Exposed for tests/tools.
func current_move_speed() -> float:
	return _move_speed

func _update_locomotion(delta: float) -> void:
	var cur := position   # local == world: PlayerViews live under an identity-transformed Players root
	if not _has_prev or delta <= 0.0:
		_prev_pos = cur
		_has_prev = true
		return
	var dist := Vector2(cur.x - _prev_pos.x, cur.z - _prev_pos.z).length()
	_prev_pos = cur
	var mps := dist / delta
	if mps > TELEPORT_SPEED:
		_move_speed = 0.0
		_locomoting = false
		animation.set_state("idle", 0.0)
		return
	_move_speed = lerpf(_move_speed, mps, 1.0 - exp(-14.0 * delta))
	if mounted:
		_locomoting = false
		animation.set_state("ride", _move_speed)
		return
	if _fall_h > 0.0: return                                      # tumbling: no walk/idle pose until we land
	if _locomoting:
		if _move_speed < MOVE_STOP_SPEED: _locomoting = false
	elif _move_speed > MOVE_START_SPEED:
		_locomoting = true
	var depth := Rules.WATER_LEVEL - position.y
	swimming = depth > SWIM_DEPTH
	if is_instance_valid(avatar) and _fall_h <= 0.0:
		avatar.position.y = _swim_offset(depth) if swimming else seat_height
	if _locomoting:
		_idle_clock = 0.0
		sitting = false
		rest_state = ""
		if swimming:
			animation.set_state("swim", _move_speed)
		else:
			animation.set_state("run" if _move_speed > RUN_SPEED else "walk", _move_speed)
			animation.set_travel(dist, _move_speed)
	elif swimming:
		animation.set_state("swim", 0.0)
	elif sitting:
		animation.set_state(rest_state if rest_state != "" else "sit", 0.0)
	elif animation.is_busy():
		pass                                                       # an emote / action is still playing
	else:
		animation.set_state("idle", 0.0)
		_idle_clock += delta
		if _idle_clock > _next_fidget:   # standing around: now and then glance about or stretch
			_idle_clock = 0.0
			_next_fidget = 9.0 + float(abs(hash(str(get_instance_id()) + str(Time.get_ticks_msec() / 1000))) % 800) / 100.0
			animation.set_state("look" if int(Time.get_ticks_msec() / 1000) % 2 == 0 else "stretch", 0.0)

## Local height of the avatar inside the swimming view. Plain swimmers float at the surface; a diver floats there only
## while within ~1 m of it and sinks to his real depth below that.
func _swim_offset(depth: float) -> float:
	var surface := clampf(depth - SWIM_FLOAT, 0.0, 6.0)
	if not diving: return surface
	var top := 1.0 - SWIM_FLOAT                                   # DiveSystem.SURFACE_Y is 1 m under the water line
	return top * (1.0 - clampf((depth - 1.0) / 0.6, 0.0, 1.0))

func set_diving(value: bool) -> void:
	diving = value

## Seat the avatar on a mount (raised by `seat`, "ride" pose) or stand it back on the ground. Called by MountRider.
func set_mounted(value: bool, seat: float = 0.0) -> void:
	mounted = value
	seat_height = seat if value else 0.0
	if is_instance_valid(avatar) and _fall_h <= 0.0: avatar.position.y = seat_height
	if is_instance_valid(name_tag): name_tag.position.y = 2.25 + seat_height
	if value:
		animation.set_state("ride", _move_speed)
	elif animation.state == "ride":
		animation.set_state("idle", 0.0)

## The rider was knocked out of the saddle `height` metres up. The view itself is already at the landing spot (host position);
## only the avatar falls: tumbling under gravity (same constant as the host's MountKnockoff), then a hurt flinch on landing.
func play_fall(height: float) -> void:
	if not is_instance_valid(avatar) or height <= 0.05: return
	_fall_h = height
	_fall_v = 0.0
	_fall_spin = 5.5 if (Time.get_ticks_usec() / 997) % 2 == 0 else -5.5
	animation.set_state("hurt", 1.0)

func is_falling() -> bool:
	return _fall_h > 0.0

func _update_fall(delta: float) -> void:
	if _fall_h <= 0.0: return
	_fall_v += MountKnockoff.GRAVITY * delta
	_fall_h -= _fall_v * delta
	if _fall_h > 0.0:
		avatar.position.y = _fall_h
		avatar.rotation.x += _fall_spin * delta                 # head-over-heels
		avatar.rotation.z += 0.4 * _fall_spin * delta
		return
	var hard := _fall_v > 5.0                                    # faster than ~5 m/s = a real impact, not a hop
	_fall_h = 0.0
	_fall_v = 0.0
	avatar.position.y = seat_height
	avatar.rotation = Vector3.ZERO
	animation.set_state("hurt", 1.0)
	landed.emit(hard)

func set_action(action: String) -> void:
	# Map generic actions to richer one-shots when possible
	var a := action
	if a == "swing":
		a = "attack"
	sitting = a == "sit" or a == "sleep"
	rest_state = a if sitting else ""
	if a == "stand":
		animation.set_state("idle", 0.0)
		return
	animation.set_state(a, 1.0)

## Used by the controller to pick chop/mine vs generic attack.
func held_tool_kind() -> String:
	var id := _held_item.to_lower()
	if id == "": return ""
	if "pickaxe" in id: return "pickaxe"
	if "sickle" in id: return "sickle"
	if "fishing" in id or "rod" in id: return "rod"
	if "hammer" in id or "mallet" in id: return "hammer"
	if "crossbow" in id or "gun" in id or "rifle" in id or "musket" in id or "pistol" in id: return "gun"
	if "bow" in id: return "bow"
	if "spear" in id or "lance" in id or "trident" in id: return "spear"
	if "club" in id or "mace" in id or "war_axe" in id or "greataxe" in id: return "club"
	if "axe" in id: return "axe"
	if "sword" in id or "blade" in id or "saber" in id or "knife" in id or "dagger" in id: return "sword"
	return ""

## Animation state for a primary action ("swing" = attack button, "gather" = interact) with the held item.
static func action_anim(kind: String, gather: bool) -> String:
	if gather:
		match kind:
			"axe": return "chop"
			"pickaxe": return "mine"
			"sickle": return "sickle"
			"hammer": return "hammer"
			"rod": return "fish_cast"
		return "gather"
	match kind:
		"axe": return "chop"
		"pickaxe": return "mine"
		"sword": return "slash"
		"spear": return "thrust"
		"club": return "smash"
		"bow": return "bow"
		"gun": return "shoot"
		"rod": return "fish_cast"
		"sickle": return "sickle"
		"hammer": return "hammer"
	return "attack"

var _equip: Dictionary = {}
var _show_armor := true
var _sway_nodes: Array = []
var _sway_t := 0.0
var _held_slot := "weapon"
var _held_item := ""
var _held_node: Node3D = null
var _held_timer := 0.0

## Remember the equipped items (slot -> item id) and refresh the 3D item in the right hand.
func set_equipment(equip: Dictionary, data: GameData) -> void:
	_equip = equip.duplicate()
	_refresh_held(data)
	_refresh_worn(data)

## Armour is drawn by default; the backpack button (CMD_SHOW_ARMOR) hides it to show the bare body, for everyone nearby.
func set_show_armor(on: bool, data: GameData) -> void:
	if on == _show_armor: return
	_show_armor = on
	_refresh_worn(data)

func _refresh_worn(data: GameData) -> void:
	if not is_instance_valid(avatar) or data == null: return
	var parts := PlaceholderFactory.parts_of(avatar)
	if _show_armor: WornArmor.apply(parts, _equip, data)        # helmets, plates, boots, cloaks, shields
	else: WornArmor.clear(parts)
	_sway_nodes.clear()
	if _show_armor and is_instance_valid(avatar):
		for n in avatar.find_children("Worn_*", "MeshInstance3D", true, false):
			if n.has_meta("sway"): _sway_nodes.append(n)

## Cloaks stream backwards while running and flutter slightly.
func _update_sway(delta: float) -> void:
	if _sway_nodes.is_empty(): return
	_sway_t += delta * (2.0 + _move_speed * 1.5)
	var lean := clampf(_move_speed * 0.07, 0.0, 0.55)
	for n in _sway_nodes:
		if not is_instance_valid(n): continue
		var mi := n as Node3D
		mi.rotation.x = float(mi.get_meta("sway")) - lean - sin(_sway_t) * 0.03 * minf(_move_speed, 3.0)

## Switch which equipped item is shown in hand: "weapon" or "tool". Reverts to the weapon after 4 s.
func show_held(slot: String, data: GameData) -> void:
	_held_slot = slot
	_held_timer = 4.0
	_refresh_held(data)

## The Game autoload, resolved at runtime so this script also compiles in the standalone test runner.
func _game_data() -> GameData:
	var tree := Engine.get_main_loop() as SceneTree
	var game := tree.root.get_node_or_null("Game") if tree != null else null
	return game.get("data") as GameData if game != null else null

func _refresh_held(data: GameData) -> void:
	var item_id := str(_equip.get(_held_slot, ""))
	if item_id.is_empty(): item_id = str(_equip.get("weapon" if _held_slot == "tool" else "tool", ""))
	if item_id == _held_item and is_instance_valid(_held_node): return
	_held_item = item_id
	if is_instance_valid(_held_node): _held_node.queue_free()
	_held_node = null
	var parts: Dictionary = PlaceholderFactory.parts_of(avatar)
	# The item rides on the forearm (elbow) pivot when the rig has one, so it follows the bending arm; otherwise on the arm.
	var hand := parts.get("fore_r") as Node3D
	var arm := hand if hand != null else parts.get("arm_r") as Node3D
	if arm == null or item_id.is_empty() or data == null: return
	var model := HeldItemBuilder.build(item_id, data.get_def("items", item_id))
	if model == null: return
	# Hand sits at the bottom of the forearm (or arm) pivot; tilt so the blade points forward-up.
	model.position = Vector3(0, -0.32 if hand != null else -0.62, -0.02)
	model.rotation = Vector3(-1.25, 0, 0)
	arm.add_child(model)
	_held_node = model

func attach_equipment(slot: String, visual: Node3D) -> void:
	if not equipment_points.has(slot) or visual == null:
		return
	var socket := equipment_points[slot] as Node3D
	for child in socket.get_children():
		child.queue_free()
	socket.add_child(visual)

func _process(delta: float) -> void:
	if _held_timer > 0.0:
		_held_timer -= delta
		if _held_timer <= 0.0 and _held_slot != "weapon":
			_held_slot = "weapon"
			_refresh_held(_game_data())
	if _has_target:
		var weight := 1.0 - exp(-REMOTE_SMOOTH * delta)
		global_position = global_position.lerp(_target_position, weight)
		rotation.y = lerp_angle(rotation.y, _target_yaw, weight)
	_update_locomotion(delta)
	_update_sway(delta)
	_update_fall(delta)
	animation.update(delta)
	_update_idle_scenario(delta)

## Small ambient gestures make a stationary avatar feel present without taking control away from
## AnimationDriver. They are additive overlays, applied after its pose is evaluated and naturally cleared
## by the driver's next _reset_pose() when movement, an emote, or an action begins.
func _update_idle_scenario(delta: float) -> void:
	var can_play := is_instance_valid(avatar) and not mounted and not sitting and not swimming \
		and _fall_h <= 0.0 and not _locomoting and _move_speed <= MOVE_STOP_SPEED \
		and animation.state == "idle" and not animation.is_busy()
	if not can_play:
		_idle_scene = ""
		_idle_scene_time = 0.0
		_idle_scene_delay = maxf(_idle_scene_delay, 2.0)
		return

	if _idle_scene.is_empty():
		_idle_scene_delay -= maxf(delta, 0.0)
		if _idle_scene_delay <= 0.0:
			_start_idle_scene()
		return

	_idle_scene_time += maxf(delta, 0.0)
	var t := clampf(_idle_scene_time / maxf(_idle_scene_duration, 0.001), 0.0, 1.0)
	var envelope := _idle_scene_envelope(t)
	match _idle_scene:
		"glance":
			_apply_idle_overlay("head", Vector3(-0.025 * envelope, 0.34 * _idle_scene_direction * envelope, 0.015 * envelope))
			_apply_idle_overlay("body", Vector3(0.0, -0.045 * _idle_scene_direction * envelope, 0.0))
		"shoulder_stretch":
			var stretch := sin(PI * t)
			_apply_idle_overlay("arm_l", Vector3(-0.04 * stretch, 0.0, -0.28 * stretch))
			_apply_idle_overlay("arm_r", Vector3(-0.04 * stretch, 0.0, 0.28 * stretch))
			_apply_idle_overlay("fore_l", Vector3(0.12 * stretch, 0.0, 0.0))
			_apply_idle_overlay("fore_r", Vector3(0.12 * stretch, 0.0, 0.0))
			_apply_idle_overlay("head", Vector3(-0.025 * stretch, 0.0, 0.0))
		"look_down":
			_apply_idle_overlay("head", Vector3(0.2 * envelope, 0.025 * _idle_scene_direction * envelope, 0.0))
			_apply_idle_overlay("body", Vector3(-0.02 * envelope, 0.0, 0.0))

	if _idle_scene_time >= _idle_scene_duration:
		_idle_scene = ""
		_idle_scene_time = 0.0
		_idle_scene_duration = 0.0
		_idle_scene_delay = _idle_rng.randf_range(IDLE_SCENE_MIN_DELAY, IDLE_SCENE_MAX_DELAY)

func _start_idle_scene() -> void:
	var scenes: Array[String] = ["glance", "shoulder_stretch", "look_down"]
	_idle_scene = scenes[_idle_rng.randi_range(0, scenes.size() - 1)]
	_idle_scene_direction = -1.0 if _idle_rng.randi_range(0, 1) == 0 else 1.0
	_idle_scene_time = 0.0
	match _idle_scene:
		"glance":
			_idle_scene_duration = _idle_rng.randf_range(1.35, 1.8)
		"shoulder_stretch":
			_idle_scene_duration = _idle_rng.randf_range(1.8, 2.25)
		"look_down":
			_idle_scene_duration = _idle_rng.randf_range(1.1, 1.45)

func _idle_scene_envelope(t: float) -> float:
	var enter := smoothstep(0.0, 0.2, t)
	var leave := 1.0 - smoothstep(0.72, 1.0, t)
	return enter * leave

func _apply_idle_overlay(part: String, offset: Vector3) -> void:
	var pivot := _anim_parts.get(part) as Node3D
	if pivot != null and is_instance_valid(pivot):
		pivot.rotation += offset

func _create_name_tag() -> void:
	name_tag = Label3D.new()
	name_tag.name = "NameTag"
	name_tag.text = display_name
	name_tag.position = Vector3(0, 2.25, 0)
	name_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	name_tag.font_size = 30
	name_tag.outline_size = 6
	WorldLod.add_near_child(self, name_tag)

func _create_equipment_points() -> void:
	for slot in ["head", "back", "hand_r", "hand_l"]:
		var socket := Node3D.new()
		socket.name = "Equipment_" + slot
		match slot:
			"head": socket.position = Vector3(0, 2.0, 0)
			"back": socket.position = Vector3(0, 1.2, 0.25)
			"hand_r": socket.position = Vector3(0.48, 1.25, 0)
			"hand_l": socket.position = Vector3(-0.48, 1.25, 0)
		WorldLod.add_near_child(self, socket)
		equipment_points[slot] = socket

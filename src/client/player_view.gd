# STATUS: DONE
# PHASE: 1
# DEPENDS: client/placeholder_factory.gd, client/animation_driver.gd
# SPEC: Visual player avatar with name tag, equipment sockets, animation and smoothed remote movement.
class_name PlayerView
extends Node3D

signal animation_phase(action: String, phase: String, progress: float)
signal animation_finished(action: String)
signal animation_state_changed(previous: String, current: String)
signal footstep(side: String, intensity: float)

const REMOTE_SMOOTH := 12.0
var player_id := ""
var display_name := ""
var avatar: Node3D
var name_tag: Label3D
var equipment_points: Dictionary = {}
var animation := AnimationDriver.new()
var secondary_motion := SecondaryMotionRig.new()
var _secondary_prev_position := Vector3.ZERO
var _secondary_velocity := Vector3.ZERO
var _secondary_prev_yaw := 0.0
var _secondary_has_prev := false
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
var _locomoting := false

func setup(p_id: String, p_name: String = "", gender: String = "male", outfit_id: String = "starter", appearance: Dictionary = {}) -> void:
	player_id = p_id
	display_name = p_name if not p_name.is_empty() else p_id
	if avatar != null:
		avatar.queue_free()
	if _footstep_vfx != null: _footstep_vfx.queue_free()
	if _weapon_trail != null: _weapon_trail.queue_free()
	if name_tag != null: name_tag.queue_free()
	for visual in _equipment_visuals:
		if is_instance_valid(visual): visual.queue_free()
	_equipment_visuals.clear()
	for socket in equipment_points.values():
		if is_instance_valid(socket): socket.queue_free()
	equipment_points.clear()
	_held_node = null
	avatar = PlaceholderFactory.make_player(p_id, gender, outfit_id)
	add_child(avatar)
	AvatarCustomizationFactory.apply(avatar, appearance)
	_footstep_vfx = FootstepVFXDriver.new()
	_footstep_vfx.name = "FootstepVFX"
	add_child(_footstep_vfx)
	_weapon_trail = WeaponTrailDriver.new()
	_weapon_trail.name = "WeaponTrail"
	add_child(_weapon_trail)
	_weapon_trail.setup(self)
	animation.bind(PlaceholderFactory.parts_of(avatar))
	if not animation.action_phase.is_connected(_on_animation_phase): animation.action_phase.connect(_on_animation_phase)
	if not animation.action_finished.is_connected(_on_animation_finished): animation.action_finished.connect(_on_animation_finished)
	if not animation.state_changed.is_connected(_on_animation_state_changed): animation.state_changed.connect(_on_animation_state_changed)
	if not animation.footstep.is_connected(_on_footstep): animation.footstep.connect(_on_footstep)
	secondary_motion.bind(avatar, PlaceholderFactory.parts_of(avatar), "player")
	_secondary_has_prev = false
	_secondary_velocity = Vector3.ZERO
	_move_speed = 0.0
	_locomoting = false
	_has_prev = false
	_create_name_tag()
	_create_equipment_points()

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
	if _locomoting:
		if _move_speed < MOVE_STOP_SPEED: _locomoting = false
	elif _move_speed > MOVE_START_SPEED:
		_locomoting = true
	if _locomoting:
		var locomotion_state := "run" if _move_speed > RUN_SPEED else "walk"
		if animation._locomotion_mode != "ground":
			locomotion_state = "fly" if animation._locomotion_mode == "glide" else animation._locomotion_mode
		animation.set_state(locomotion_state, _move_speed)
		animation.set_travel(dist, _move_speed)
	elif animation._locomotion_mode == "ground":
		animation.set_state("idle", 0.0)

func _on_animation_phase(action: String, phase: String, progress: float) -> void:
	animation_phase.emit(action, phase, progress)
	if AnimationActionProfiles.trail_enabled(action):
		if phase in ["action", "impact"]:
			_weapon_trail.start(action, animation.combat_style())
			if phase == "impact": _weapon_trail.trigger_impact(0.9)
		elif phase in ["finish", "recover"]:
			_weapon_trail.stop()

func _on_animation_finished(action: String) -> void:
	animation_finished.emit(action)
	if _weapon_trail != null: _weapon_trail.stop()

func _on_footstep(side: String, intensity: float) -> void:
	footstep.emit(side, intensity)
	if _footstep_vfx != null: _footstep_vfx.trigger_step(side, intensity)

func set_surface_type(surface: String) -> void:
	if _footstep_vfx != null: _footstep_vfx.set_surface_type(surface)

func set_visual_quality(level: String) -> void:
	if _footstep_vfx != null: _footstep_vfx.set_quality(level)
	if _weapon_trail != null: _weapon_trail.set_quality(level)

func _on_animation_state_changed(previous: String, current: String) -> void:
	animation_state_changed.emit(previous, current)

func current_animation_progress() -> float:
	return animation.action_progress()

func set_action(action: String) -> void:
	# Preserve old action names while exposing the larger reusable pose library.
	var a := AnimationActionProfiles.resolve(action)
	match a:
		"swing", "strike", "melee": a = "attack"
		"consume", "consume_food": a = "eat"
		"use_potion": a = "drink"
		"fishing", "cast_line": a = "fish"
		"harvest": a = "gather"
		"chopping": a = "chop"
		"mining": a = "mine"
		"roll_dodge": a = "roll"
		"defend": a = "block"
		"celebrate": a = "cheer"
		"wave_hello": a = "wave"
		"applause": a = "clap"
		"point_at": a = "point"
		"digging": a = "dig"
		"praying": a = "pray"
		"laughing": a = "laugh"
	animation.set_state(a, 1.0)

## Optional movement mode supplied by traversal/mount controllers; visuals never alter movement authority.
func set_traversal_mode(mode: String, depth: float = 0.0) -> void:
	animation.set_locomotion_mode(mode)
	animation.set_swim_depth(depth)
	if mode in ["swim", "glide", "climb", "ride", "sneak", "crawl", "hover"]:
		animation.set_state(mode, _move_speed)

func set_combat_style(style: String) -> void:
	animation.set_combat_style(style)

func set_gait_style(style: String, multiplier: float = 1.0) -> void:
	animation.set_gait_style(style, multiplier)

func set_aim_pose(yaw_radians: float, pitch_radians: float) -> void:
	animation.set_aim(yaw_radians, pitch_radians)

func set_secondary_motion_enabled(enabled: bool) -> void:
	secondary_motion.set_enabled(enabled)

## Used by the controller to pick chop/mine vs generic attack.
func held_tool_kind() -> String:
	var id := _held_item.to_lower()
	if id.ends_with("pickaxe") or "pickaxe" in id:
		return "pickaxe"
	if id.ends_with("axe") or "axe" in id:
		return "axe"
	if "bow" in id or "crossbow" in id:
		return "bow"
	if id.ends_with("sword") or "sword" in id:
		return "sword"
	if "spear" in id or "lance" in id:
		return "spear"
	if "staff" in id or "wand" in id or "orb" in id:
		return "staff"
	if "dagger" in id or "dual" in id:
		return "dual"
	return ""

var _equip: Dictionary = {}
var _held_slot := "weapon"
var _held_item := ""
var _held_node: Node3D = null
var _held_timer := 0.0
var _equipment_visuals: Array[Node3D] = []
var _footstep_vfx: FootstepVFXDriver
var _weapon_trail: WeaponTrailDriver

## Remember the equipped items (slot -> item id) and refresh the 3D item in the right hand.
func visual_diagnostics() -> Dictionary:
	var report := RigDiagnostics.audit_player(avatar)
	report["animation_state"] = animation.state
	report["animation_progress"] = animation.action_progress()
	report["animation_tuning"] = animation.creature_tuning_snapshot()
	report["equipment_visuals"] = _equipment_visuals.size()
	report["weapon_trail"] = _weapon_trail.diagnostics() if _weapon_trail != null else {}
	report["footsteps"] = _footstep_vfx.diagnostics() if _footstep_vfx != null else {}
	return report

func set_equipment(equip: Dictionary, data: GameData) -> void:
	_equip = equip.duplicate(true)
	_refresh_held(data)
	_refresh_equipment(data)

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
	if _weapon_trail != null: _weapon_trail.set_weapon(null)
	var parts: Dictionary = PlaceholderFactory.parts_of(avatar)
	var arm := parts.get("arm_r") as Node3D
	if arm == null or item_id.is_empty() or data == null: return
	var model := HeldItemBuilder.build(item_id, data.get_def("items", item_id))
	if model == null: return
	# Hand sits at the bottom of the arm pivot; tilt so the blade points forward-up.
	model.position = Vector3(0, -0.62, -0.02)
	model.rotation = Vector3(-1.25, 0, 0)
	arm.add_child(model)
	_held_node = model
	if _weapon_trail != null: _weapon_trail.set_weapon(_held_node)

## Rebuilds visual-only gear from the existing equipped item IDs and data definitions.
## Missing models/slots are skipped; the simulation equipment dictionary remains authoritative.
func _refresh_equipment(data: GameData) -> void:
	for visual in _equipment_visuals:
		if is_instance_valid(visual): visual.queue_free()
	_equipment_visuals.clear()
	if data == null or avatar == null: return
	var parts := PlaceholderFactory.parts_of(avatar)
	for equip_key in _equip:
		var item_value: Variant = _equip[equip_key]
		var item_id := str(item_value.get("item_id", item_value.get("id", ""))) if item_value is Dictionary else str(item_value)
		if item_id.is_empty() or item_id in ["", "none", "null"]: continue
		if str(equip_key) in ["weapon", "tool"]: continue
		var definition := data.get_def("items", item_id)
		if definition.is_empty(): continue
		var slot := EquipmentModelFactory.slot_for(item_id, definition, str(equip_key))
		if not EquipmentModelFactory.supports_slot(slot): continue
		if slot in ["gloves", "hands"]:
			for side in ["l", "r"]:
				var arm := parts.get("arm_" + side) as Node3D
				if arm == null: continue
				var hand_model := EquipmentModelFactory.build(item_id, definition, slot, side)
				if hand_model != null:
					arm.add_child(hand_model)
					_equipment_visuals.append(hand_model)
			continue
		var target: Node3D = null
		match slot:
			"head": target = parts.get("head") as Node3D
			"chest", "back", "neck", "waist", "accessory": target = parts.get("body") as Node3D
			"legs", "feet": target = parts.get("root") as Node3D
			"shield", "offhand": target = parts.get("arm_l") as Node3D
			"ring": target = parts.get("arm_r") as Node3D
		if target == null: continue
		var model := EquipmentModelFactory.build(item_id, definition, slot)
		if model == null: continue
		target.add_child(model)
		_equipment_visuals.append(model)

## External callers may refresh the appearance after an outfit or gear change.
func refresh_equipment_visuals(data: GameData) -> void:
	_refresh_equipment(data)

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
	animation.update(delta)
	if delta > 0.0:
		var current_position := global_position
		var velocity := Vector3.ZERO
		var acceleration := Vector3.ZERO
		var turn_rate := 0.0
		if _secondary_has_prev:
			velocity = (current_position - _secondary_prev_position) / delta
			acceleration = (velocity - _secondary_velocity) / delta
			turn_rate = angle_difference(_secondary_prev_yaw, rotation.y) / delta
		secondary_motion.set_motion(velocity, acceleration.limit_length(30.0), turn_rate, velocity.y)
		secondary_motion.update(delta)
		_secondary_prev_position = current_position
		_secondary_prev_yaw = rotation.y
		_secondary_velocity = velocity
		_secondary_has_prev = true

func _create_name_tag() -> void:
	name_tag = Label3D.new()
	name_tag.name = "NameTag"
	name_tag.text = display_name
	name_tag.position = Vector3(0, 2.25, 0)
	name_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	name_tag.font_size = 30
	name_tag.outline_size = 6
	add_child(name_tag)

func _create_equipment_points() -> void:
	for slot in ["head", "back", "hand_r", "hand_l"]:
		var socket := Node3D.new()
		socket.name = "Equipment_" + slot
		match slot:
			"head": socket.position = Vector3(0, 2.0, 0)
			"back": socket.position = Vector3(0, 1.2, 0.25)
			"hand_r": socket.position = Vector3(0.48, 1.25, 0)
			"hand_l": socket.position = Vector3(-0.48, 1.25, 0)
		add_child(socket)
		equipment_points[slot] = socket

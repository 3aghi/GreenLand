# STATUS: DONE
# PHASE: 2
# DEPENDS: client/placeholder_factory.gd, client/animation_driver.gd
# SPEC: Creature placeholder visual with smooth remote motion, health display and hit feedback.
class_name CreatureView
extends Node3D

signal animation_phase(action: String, phase: String, progress: float)
signal animation_finished(action: String)
signal animation_state_changed(previous: String, current: String)
signal footstep(side: String, intensity: float)

const SMOOTH := 10.0
const ARRIVAL_DISTANCE := 0.06
const RUN_SPEED := 5.6
const MIN_TRAVEL := 0.00001
var creature_id := ""
var creature_type := ""
var avatar: Node3D
var animation := AnimationDriver.new()
var secondary_motion := SecondaryMotionRig.new()
var _motion_mode := "ground"
var _motion_profile: Dictionary = {}
var _secondary_prev_position := Vector3.ZERO
var _secondary_velocity := Vector3.ZERO
var _secondary_prev_yaw := 0.0
var _secondary_has_prev := false
var _footstep_vfx: FootstepVFXDriver
var health_label: Label3D
var tamed_label: Label3D
var _target := Vector3.ZERO
var _target_yaw := 0.0
var _has_target := false
var _death_remaining := 0.0

func setup(id: String, type_id: String) -> void:
	creature_id = id
	creature_type = type_id
	if avatar != null: avatar.queue_free()
	if _footstep_vfx != null: _footstep_vfx.queue_free()
	if health_label != null: health_label.queue_free()
	if tamed_label != null: tamed_label.queue_free()
	avatar = PlaceholderFactory.make("creature", type_id)
	add_child(avatar)
	_footstep_vfx = FootstepVFXDriver.new()
	_footstep_vfx.name = "CreatureFootstepVFX"
	add_child(_footstep_vfx)
	var def: Dictionary = {}
	var game_data: Variant = _get_game_data()
	if game_data != null:
		def = game_data.get_def("creatures", type_id)
	CreatureAccessoryFactory.apply(avatar, type_id, def)
	animation.bind(PlaceholderFactory.parts_of(avatar))
	if not animation.action_phase.is_connected(_on_animation_phase): animation.action_phase.connect(_on_animation_phase)
	if not animation.action_finished.is_connected(_on_animation_finished): animation.action_finished.connect(_on_animation_finished)
	if not animation.state_changed.is_connected(_on_animation_state_changed): animation.state_changed.connect(_on_animation_state_changed)
	if not animation.footstep.is_connected(_on_footstep): animation.footstep.connect(_on_footstep)
	secondary_motion.bind(avatar, PlaceholderFactory.parts_of(avatar), "creature")
	_secondary_has_prev = false
	_secondary_velocity = Vector3.ZERO
	_death_remaining = 0.0
	_has_target = false
	_target = position
	_motion_profile = CreatureMotionProfiles.get_profile(type_id, def)
	_motion_mode = str(_motion_profile.get("travel_mode", "ground"))
	animation.set_creature_profile(str(_motion_profile.get("archetype", "quadruped")))
	animation.set_creature_tuning(_motion_profile)
	animation.set_locomotion_mode(_motion_mode)
	secondary_motion.set_strength(float(_motion_profile.get("secondary_strength", 1.0)))
	health_label = Label3D.new()
	health_label.position = Vector3(0, float(def.get("size", 1.0)) + 0.5, 0)
	health_label.font_size = 18
	health_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(health_label)
	tamed_label = Label3D.new()
	tamed_label.text = "♥"
	tamed_label.position = Vector3(0, float(def.get("size", 1.0)) + 0.9, 0)
	tamed_label.font_size = 22
	tamed_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tamed_label.visible = false
	add_child(tamed_label)
	set_health(float(def.get("hp", 1)), float(def.get("hp", 1)))

func _get_game_data() -> Variant:
	# Resolve the autoload through the SceneTree instead of a compile-time
	# singleton identifier so this view can also be loaded by the headless test runner.
	var main_loop := Engine.get_main_loop()
	if main_loop is SceneTree:
		var tree := main_loop as SceneTree
		if tree.root != null:
			var game_node := tree.root.get_node_or_null("Game")
			if game_node != null:
				return game_node.get("data")
	return null

## Starts smooth movement and turns the creature toward its destination.
## Animation is switched in _process so an active one-shot action can finish first.
func set_target(pos: Vector3) -> void:
	_target = pos
	var direction := pos - position
	direction.y = 0.0
	_has_target = direction.length_squared() > ARRIVAL_DISTANCE * ARRIVAL_DISTANCE
	if _has_target:
		_target_yaw = atan2(-direction.x, -direction.z)
	elif not animation.is_busy():
		animation.set_state("idle", 0.0)

## Explicit visual traversal override for special creature states (swim, glide, climb, ride).
func _on_footstep(side: String, intensity: float) -> void:
	footstep.emit(side, intensity)
	if _footstep_vfx != null: _footstep_vfx.trigger_step(side, intensity)

func set_surface_type(surface: String) -> void:
	if _footstep_vfx != null: _footstep_vfx.set_surface_type(surface)

func set_visual_quality(level: String) -> void:
	if _footstep_vfx != null: _footstep_vfx.set_quality(level)

func _on_animation_phase(action: String, phase: String, progress: float) -> void:
	animation_phase.emit(action, phase, progress)

func _on_animation_finished(action: String) -> void:
	animation_finished.emit(action)

func _on_animation_state_changed(previous: String, current: String) -> void:
	animation_state_changed.emit(previous, current)

func current_animation_progress() -> float:
	return animation.action_progress()

func visual_diagnostics() -> Dictionary:
	var report := RigDiagnostics.audit_creature(avatar)
	report["creature_id"] = creature_id
	report["motion_mode"] = _motion_mode
	report["motion_profile"] = _motion_profile.duplicate(true)
	report["animation_state"] = animation.state
	report["animation_tuning"] = animation.creature_tuning_snapshot()
	report["secondary_motion"] = secondary_motion.status()
	report["footsteps"] = _footstep_vfx.diagnostics() if _footstep_vfx != null else {}
	return report

func set_motion_mode(mode: String) -> void:
	_motion_mode = mode if mode in ["ground", "swim", "glide", "climb", "ride", "crawl", "hover"] else "ground"
	animation.set_locomotion_mode(_motion_mode)

func set_action(action: String) -> void:
	var value := action.to_lower()
	if value == "bite" or value == "headbutt": value = "attack"
	if value == "fly": value = "glide"
	animation.set_state(value, 1.0)

func set_secondary_motion_enabled(enabled: bool) -> void:
	secondary_motion.set_enabled(enabled)

func set_health(current: float, maximum: float) -> void:
	if health_label == null: return
	health_label.text = "%d / %d" % [int(current), int(maximum)]
	health_label.visible = current < maximum

var _tame_label: Label3D

## Shows "zzz" while stunned and a hearts bar for the taming progress (0..1).
func set_tame_state(stunned: bool, progress: float) -> void:
	if _tame_label == null:
		_tame_label = Label3D.new()
		_tame_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_tame_label.no_depth_test = true
		_tame_label.pixel_size = 0.008
		_tame_label.font_size = 64
		_tame_label.outline_size = 12
		_tame_label.position = Vector3(0, 2.4, 0)
		add_child(_tame_label)
	var hearts := int(round(progress * 5.0))
	var bar := ""
	for i in 5: bar += "#" if i < hearts else "-"
	_tame_label.text = "♥ READY" if progress >= 1.0 else (("ZZZ  " if stunned else "") + "[" + bar + "]")
	_tame_label.modulate = Color(1.0, 0.5, 0.65) if progress > 0.0 else Color(1, 1, 1)
	_tame_label.visible = stunned or progress > 0.0

func set_tamed(value: bool) -> void:
	if value and _tame_label != null: _tame_label.visible = false
	if tamed_label != null: tamed_label.visible = value

func show_damage(amount: float, crit: bool) -> void:
	var l := Label3D.new()
	l.text = ("%d!" % int(amount)) if crit else str(int(amount))
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.pixel_size = 0.012 if crit else 0.009
	l.font_size = 64
	l.outline_size = 14
	l.modulate = Color(1.0, 0.82, 0.2) if crit else Color(1, 1, 1)
	l.position = Vector3(randf_range(-0.3, 0.3), 1.8, 0.0)
	add_child(l)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y + 1.1, 0.8)
	tw.tween_property(l, "modulate:a", 0.0, 0.8)
	tw.chain().tween_callback(l.queue_free)

## Plays the existing hurt one-shot without changing authoritative combat state.
func play_hurt() -> void:
	if _death_remaining > 0.0: return
	animation.set_state("hurt", 1.0)

## Plays the death pose before removing the defeated creature from the visible world.
## Loot, health and alive/dead state remain authoritative in the simulation.
func play_death() -> void:
	_has_target = false
	_death_remaining = AnimationDriver.DEATH_TIME
	animation.set_state("death", 0.0)

func hit() -> void:
	if _death_remaining > 0.0: return
	play_hurt()
	if avatar == null: return
	var tween := create_tween()
	avatar.scale = Vector3(1.15, 0.85, 1.15)
	tween.tween_property(avatar, "scale", Vector3.ONE, 0.18)

func _process(delta: float) -> void:
	if _death_remaining > 0.0:
		_death_remaining = maxf(0.0, _death_remaining - delta)
		animation.update(delta)
		if _death_remaining <= 0.0:
			visible = false
		return
	var previous_position := position
	if _has_target:
		var direction := _target - position
		direction.y = 0.0
		if direction.length_squared() > 0.0004:
			_target_yaw = atan2(-direction.x, -direction.z)
		var weight := 1.0 - exp(-SMOOTH * delta)
		position = position.lerp(_target, weight)
		rotation.y = lerp_angle(rotation.y, _target_yaw, weight)
		if position.distance_to(_target) <= ARRIVAL_DISTANCE:
			position = _target
			_has_target = false

	# Drive the gait from actual displacement, not the requested target or elapsed time.
	# This keeps remote creatures' feet planted when they slow down or are blocked.
	var travel := Vector2(position.x - previous_position.x, position.z - previous_position.z).length()
	var travel_speed := travel / delta if delta > 0.0 else 0.0
	if not animation.is_busy():
		if _has_target and travel > MIN_TRAVEL:
			var locomotion := "run" if travel_speed >= RUN_SPEED else "walk"
			if _motion_mode != "ground":
				locomotion = "fly" if _motion_mode == "glide" else _motion_mode
			animation.set_state(locomotion, travel_speed)
		elif not _has_target and animation.state in ["walk", "run", "swim", "glide", "fly", "climb"]:
			animation.set_state("idle", 0.0)

	if animation.state in ["walk", "run", "swim", "glide", "fly", "climb"]:
		animation.set_travel(travel, travel_speed)
	animation.update(delta)

	# Resume the appropriate locomotion after a one-shot completes.
	if not animation.is_busy() and _has_target and animation.state == "idle":
		var locomotion_after_action := "run" if travel_speed >= RUN_SPEED else "walk"
		if _motion_mode != "ground":
			locomotion_after_action = "fly" if _motion_mode == "glide" else _motion_mode
		animation.set_state(locomotion_after_action, travel_speed)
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

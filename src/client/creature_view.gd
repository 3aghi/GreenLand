# STATUS: DONE
# PHASE: 2
# DEPENDS: client/placeholder_factory.gd, client/animation_driver.gd
# SPEC: Creature placeholder visual with smooth remote motion, health display and hit feedback.
class_name CreatureView
extends Node3D

const SMOOTH := 10.0
const ARRIVAL_DISTANCE := 0.06
const RUN_SPEED := 5.6
const MIN_TRAVEL := 0.00001
const DEAD_LINGER := 1.6          # seconds a corpse stays visible after the fall animation
var _dead := false
var creature_id := ""
var creature_type := ""
var avatar: Node3D
var animation := AnimationDriver.new()
var health_label: Label3D
var tamed_label: Label3D
var _target := Vector3.ZERO
var _target_yaw := 0.0
var _turn_hold := 0.0
var _has_target := false
var _death_remaining := 0.0

func setup(id: String, type_id: String) -> void:
	creature_id = id
	creature_type = type_id
	avatar = PlaceholderFactory.make("creature", type_id)
	WorldLod.add_near_child(self, avatar)
	animation.bind(PlaceholderFactory.parts_of(avatar))
	var def: Dictionary = {}
	var game_data: Variant = _get_game_data()
	if game_data != null:
		def = game_data.get_def("creatures", type_id)
	configure_animation(def)
	health_label = Label3D.new()
	health_label.position = Vector3(0, float(def.get("size", 1.0)) + 0.5, 0)
	health_label.font_size = 18
	health_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	WorldLod.add_near_child(self, health_label)
	tamed_label = Label3D.new()
	tamed_label.text = "♥"
	tamed_label.position = Vector3(0, float(def.get("size", 1.0)) + 0.9, 0)
	tamed_label.font_size = 22
	tamed_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tamed_label.visible = false
	WorldLod.add_near_child(self, tamed_label)
	level = Rules.creature_level(def)
	set_health(float(def.get("hp", 1)), float(def.get("hp", 1)))
	WorldLod.attach(self, "creature", type_id, maxf(float(def.get("size", 1.0)) + 0.9, 1.8))

## Species-dependent animation inputs from the creature definition: flight, body scale for lunges and hops, wing beat.
func configure_animation(def: Dictionary) -> void:
	var size := float(def.get("size", 1.0))
	animation.flying = bool(def.get("can_fly", false))
	animation.reach = clampf(size * 0.35, 0.12, 1.2)
	animation.wing_hz = clampf(6.5 - size * 2.2, 1.8, 7.0)      # small birds beat fast, dragons slowly

## Turns the creature to face a world position (an enemy hits / is hit while standing still: it must look at the target,
## not keep the heading of its last walk).
func face_toward(world_pos: Vector3, snap := false) -> void:
	if _dead: return
	var d := world_pos - global_position
	d.y = 0.0
	if d.length_squared() < 0.0001: return
	_target_yaw = atan2(-d.x, -d.z)
	_turn_hold = 0.8                      # keep this heading while it fights; _process then eases to it
	if snap: rotation.y = _target_yaw

## A creature bites / pounces / slams (WorldView calls this when it hurts a player).
func play_attack() -> void:
	if _dead: return
	animation.set_state("attack", 0.0)

## Plays the death animation, then hides the body a moment later (it stays down until then, not instantly gone).
func die() -> void:
	if _dead: return
	_dead = true
	_has_target = false
	if tamed_label != null: tamed_label.visible = false
	if health_label != null: health_label.visible = false
	animation.set_state("death", 0.0)
	var timer := get_tree().create_timer(AnimationDriver.DEATH_TIME + DEAD_LINGER) if is_inside_tree() else null
	if timer != null: timer.timeout.connect(_hide_if_still_dead)

func _hide_if_still_dead() -> void:
	if _dead and is_instance_valid(self): visible = false

## Respawned / revived creature: stand up again.
func revive() -> void:
	if not _dead: return
	_dead = false
	animation.state = "idle"
	animation.set_state("idle", 0.0)

func is_dead() -> bool:
	return _dead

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
	_has_target = direction.length_squared() > ARRIVAL_DISTANCE * ARRIVAL_DISTANCE or absf(pos.y - position.y) > 0.15     # swimmers / flyers also move vertically
	if _has_target:
		if _turn_hold <= 0.0: _target_yaw = atan2(-direction.x, -direction.z)    # a fight look-at keeps priority (see _process)
	elif not animation.is_busy():
		animation.set_state("idle", 0.0)

var level := 0

func set_health(current: float, maximum: float) -> void:
	if health_label == null: return
	health_label.text = "%d / %d" % [int(current), int(maximum)]
	if level > 0:
		health_label.text = "%s %d   %s" % [Localization.tr_key("ui.lv"), level, health_label.text]
		health_label.modulate = level_color(level, _local_player_level())
	health_label.visible = level > 0 or current < maximum

## Green = easy, yellow = even match, red = dangerous, purple = far beyond you.
static func level_color(creature_lv: int, player_lv: int) -> Color:
	var gap := creature_lv - player_lv
	if gap <= -6: return Color(0.6, 1.0, 0.6)
	if gap <= 3: return Color(1.0, 0.95, 0.6)
	if gap <= 12: return Color(1.0, 0.55, 0.45)
	return Color(0.85, 0.5, 1.0)

func _local_player_level() -> int:
	var main_loop := Engine.get_main_loop()
	if main_loop is SceneTree and (main_loop as SceneTree).root != null:
		var game_node := (main_loop as SceneTree).root.get_node_or_null("Game")
		if game_node != null and game_node.get("client") != null:
			var c: Variant = game_node.get("client")
			return int(c.mirror.players.get(c.player_id, {}).get("level", 1))
	return 1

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
		WorldLod.add_near_child(self, _tame_label)
	var hearts := int(round(progress * 5.0))
	var bar := ""
	for i in 5: bar += "#" if i < hearts else "-"
	_tame_label.text = Localization.tr_key("ui.tame_ready") if progress >= 1.0 else (("ZZZ  " if stunned else "") + "[" + bar + "]")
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
	WorldLod.add_near_child(self, l)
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
	if avatar == null or _dead: return
	if not animation.is_busy(): animation.set_state("hurt", 0.0)     # flinch; an attack already under way is not cut short
	var tween := create_tween()
	avatar.scale = Vector3(1.08, 0.92, 1.08)
	tween.tween_property(avatar, "scale", Vector3.ONE, 0.18)

func _process(delta: float) -> void:
	if _death_remaining > 0.0:
		_death_remaining = maxf(0.0, _death_remaining - delta)
		animation.update(delta)
		if _death_remaining <= 0.0:
			visible = false
		return
	if _dead:
		animation.update(delta)       # keep falling over; never stand up into a walk cycle
		return
	var previous_position := position
	if _turn_hold > 0.0 and _has_target and not animation.is_busy():
		# Owner bug: a creature that was just hit kept facing the player (turn hold) while it ran away, so it
		# backed off facing me. When it is travelling more than ~100 degrees away from its facing, it turns to run.
		var run_dir := _target - position
		run_dir.y = 0.0
		if run_dir.length_squared() > 0.01:
			var forward := Vector3(-sin(rotation.y), 0.0, -cos(rotation.y))
			if forward.dot(run_dir.normalized()) < -0.17: _turn_hold = 0.0
	if _turn_hold > 0.0:
		_turn_hold -= delta
		rotation.y = lerp_angle(rotation.y, _target_yaw, 1.0 - exp(-14.0 * delta))
	if _has_target:
		var direction := _target - position
		direction.y = 0.0
		if direction.length_squared() > 0.0004 and _turn_hold <= 0.0:
			_target_yaw = atan2(-direction.x, -direction.z)
		var weight := 1.0 - exp(-SMOOTH * delta)
		position = position.lerp(_target, weight)
		if _turn_hold <= 0.0: rotation.y = lerp_angle(rotation.y, _target_yaw, weight)
		if position.distance_to(_target) <= ARRIVAL_DISTANCE:
			position = _target
			_has_target = false

	# Owner bug: a creature that flees / is shoved / chases while facing the other way played its walk cycle backwards.
	# If the real displacement points away from where it faces, drop any look-at hold and turn to the travel direction fast.
	var disp := Vector3(position.x - previous_position.x, 0.0, position.z - previous_position.z)
	if delta > 0.0 and disp.length() / delta > 0.5 and not animation.is_busy():
		var fwd := Vector3(-sin(rotation.y), 0.0, -cos(rotation.y))
		if fwd.dot(disp.normalized()) < 0.35:
			_turn_hold = 0.0
			_target_yaw = atan2(-disp.x, -disp.z)
			rotation.y = lerp_angle(rotation.y, _target_yaw, 1.0 - exp(-16.0 * delta))

	# Drive the gait from actual displacement, not the requested target or elapsed time.
	# This keeps remote creatures' feet planted when they slow down or are blocked.
	var travel := Vector2(position.x - previous_position.x, position.z - previous_position.z).length()
	var travel_speed := travel / delta if delta > 0.0 else 0.0
	if not animation.is_busy():
		if _has_target and travel > MIN_TRAVEL:
			var locomotion := "run" if travel_speed >= RUN_SPEED else "walk"
			animation.set_state(locomotion, travel_speed)
		elif not _has_target and animation.state in ["walk", "run"]:
			animation.set_state("idle", 0.0)

	if animation.state in ["walk", "run"]:
		animation.set_travel(travel, travel_speed)
	animation.update(delta)

	# A one-shot may have ended inside update(); resume locomotion without cutting it short.
	if not animation.is_busy() and _has_target and animation.state == "idle":
		var locomotion_after_action := "run" if travel_speed >= RUN_SPEED else "walk"
		animation.set_state(locomotion_after_action, travel_speed)

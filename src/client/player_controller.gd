# STATUS: DONE
# PHASE: 1
# DEPENDS: ui/virtual_joystick.gd, client/camera_rig.gd, net/game_client.gd
# SPEC: Converts touch/keyboard input into local prediction and authoritative CMD_MOVE updates.
class_name PlayerController
extends Node

signal sprint_changed(active: bool)

const SEND_INTERVAL := 1.0 / 15.0
var client: GameClient
var camera_rig: CameraRig
var joystick: TouchJoystick
var local_view: PlayerView
var _event_bus: Node
const WALK_SPEED := 4.6
const SPRINT_SPEED := 6.7          # must stay below Rules.MAX_MOVE_SPEED (server speed limit)
const JUMP_TIME := 0.75
const JUMP_HEIGHT := 1.1
var speed := WALK_SPEED
var sprint_on := false
var jump_clock := -1.0             # >= 0 while a (cosmetic, client-side) jump is playing
var predicted_position := Vector3.ZERO
var prediction := ClientPrediction.new()
var _last_sent_position := Vector3.ZERO
var facing_yaw := 0.0
var _send_timer := 0.0
var _moving := false
var _was_mounted := false

func bind(p_client: GameClient, p_camera: CameraRig, p_joystick: TouchJoystick, p_view: PlayerView) -> void:
	if client != null:
		if client.event_received.is_connected(_on_event): client.event_received.disconnect(_on_event)
		if client.rejected.is_connected(_on_rejected): client.rejected.disconnect(_on_rejected)
	if local_view != null and local_view.footstep.is_connected(_on_footstep):
		local_view.footstep.disconnect(_on_footstep)
	client = p_client
	camera_rig = p_camera
	joystick = p_joystick
	local_view = p_view
	_event_bus = get_node_or_null("/root/EventBus")
	if local_view != null:
		predicted_position = local_view.global_position
		_last_sent_position = predicted_position
		facing_yaw = local_view.rotation.y
	if _event_bus != null and _event_bus.has_signal("hud_action"):
		var hud_callback := Callable(self, "_on_hud_action")
		if not _event_bus.is_connected("hud_action", hud_callback):
			_event_bus.connect("hud_action", hud_callback)
	if client != null and not client.event_received.is_connected(_on_event):
		client.event_received.connect(_on_event)
	if client != null and not client.rejected.is_connected(_on_rejected):
		client.rejected.connect(_on_rejected)

## Read movement from touch/keyboard, but never move behind a modal or chat keyboard.
func _movement_input() -> Vector2:
	if UiKit.blocked:
		if joystick != null:
			joystick.cancel_touch()
		return Vector2.ZERO
	var input_dir := joystick.value if joystick != null else Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): input_dir.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): input_dir.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): input_dir.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): input_dir.y += 1.0
	return input_dir.limit_length(1.0)

func _process(delta: float) -> void:
	if client == null or not client.connected or local_view == null or not is_instance_valid(local_view): return
	var input_dir := _movement_input()
	_moving = input_dir.length_squared() > 0.01
	if jump_clock >= 0.0:
		jump_clock += delta
		if jump_clock >= JUMP_TIME:
			jump_clock = -1.0
			local_view.set_action("land")
			if camera_rig != null: camera_rig.trigger_feedback("land", 1.0)
	var mount_speed := _mount_speed()
	var mounted_now := mount_speed > 0.0
	if mounted_now != _was_mounted:
		local_view.set_traversal_mode("ride" if mounted_now else "ground")
		local_view.set_action("mount" if mounted_now else "dismount")
		if camera_rig != null: camera_rig.set_motion_mode("ride" if mounted_now else "ground")
		_was_mounted = mounted_now
	if _moving:
		var basis := camera_rig.move_basis() if camera_rig != null else Basis.IDENTITY
		var direction3 := basis * Vector3(input_dir.x, 0.0, input_dir.y)
		var direction := Vector3(direction3.x, 0.0, direction3.z).normalized()
		var top_speed := mount_speed if mount_speed > 0.0 else (SPRINT_SPEED if (sprint_on or (joystick != null and joystick.sprint_latched)) else WALK_SPEED)
		if client.mirror.players.get(client.player_id, {}).get("effects", {}).has("swift"): top_speed *= Rules.SWIFT_MULT
		top_speed *= Encumbrance.speed_mult(Game.data, client.mirror.players.get(client.player_id, {}))
		speed = top_speed * clampf(input_dir.length(), 0.45, 1.0)
		_step(direction * speed * delta)
		facing_yaw = atan2(-direction.x, -direction.z)
	# Walk/run animation follows the avatar's real displacement (PlayerView._update_locomotion).
	var jump_offset := 0.0
	if jump_clock >= 0.0: jump_offset = sin(PI * jump_clock / JUMP_TIME) * JUMP_HEIGHT
	local_view.global_position = predicted_position + Vector3(0.0, jump_offset, 0.0)
	local_view.rotation.y = facing_yaw
	if camera_rig != null: camera_rig.follow(predicted_position, facing_yaw, _moving)
	_send_timer += delta
	if _send_timer >= SEND_INTERVAL:
		_send_timer = 0.0
		var delta_pos := predicted_position - _last_sent_position
		var seq := client.send_command({"type": Ids.CMD_MOVE, "pos": predicted_position, "yaw": facing_yaw})
		prediction.record(seq, delta_pos)
		_last_sent_position = predicted_position

## Moves the predicted position, refusing to enter water (the server would reject it) but sliding along the shore.
func _step(move: Vector3) -> void:
	var world_seed := client.mirror.world_seed
	var candidates := [move, Vector3(move.x, 0.0, 0.0), Vector3(0.0, 0.0, move.z)]
	for c in candidates:
		var next: Vector3 = predicted_position + (c as Vector3)
		if (c as Vector3).length_squared() < 0.000001: continue
		if TerrainSampler.is_water(world_seed, next.x, next.z): continue
		predicted_position = next
		predicted_position.y = TerrainSampler.height_at(world_seed, next.x, next.z)
		return

func _mount_speed() -> float:
	var me: Dictionary = client.mirror.players.get(client.player_id, {})
	var mount_id := str(me.get("mount_id", ""))
	if mount_id.is_empty() or not client.mirror.creatures.has(mount_id): return 0.0
	var type_id := str(client.mirror.creatures[mount_id].get("type", ""))
	return minf(float(Game.data.get_def("creatures", type_id).get("speed", WALK_SPEED)), Rules.MAX_MOVE_SPEED) * 0.95

func _on_hud_action(action_id: String) -> void:
	match action_id:
		"jump":
			if jump_clock < 0.0:
				jump_clock = 0.0
				if local_view != null: local_view.set_action("jump")
				if camera_rig != null: camera_rig.trigger_feedback("jump", 0.8)
		"sprint_toggle":
			sprint_on = not sprint_on
			if _event_bus != null and _event_bus.has_signal("toast_requested"):
				_event_bus.emit_signal("toast_requested", "ui.sprint_on" if sprint_on else "ui.sprint_off", [])
			sprint_changed.emit(sprint_on)
		"camera_cycle":
			if camera_rig != null: camera_rig.cycle_distance()
		"swing":
			if local_view != null:
				var anim := "attack"
				var style := "melee"
				# Reuse the equipped item identity to select a matching attack pose.
				if local_view.has_method("held_tool_kind"):
					var kind := str(local_view.held_tool_kind())
					style = AnimationActionProfiles.weapon_style(kind)
					match kind:
						"axe": anim = "chop"; style = "heavy"
						"pickaxe": anim = "mine"; style = "heavy"
						"bow": style = "bow"
						"spear": style = "spear"
						"staff": style = "magic"
						"dual": style = "dual"
						_: style = "melee"
				local_view.set_combat_style(style)
				local_view.set_action(anim)
				if camera_rig != null: camera_rig.trigger_feedback("attack", 0.35)
		"climb":
			if local_view != null: local_view.set_traversal_mode("climb")
			if camera_rig != null: camera_rig.set_motion_mode("climb")
			if client != null:
				client.send_command({"type": Ids.CMD_CLIMB})
		"gather":
			if local_view != null:
				var ganim := "gather"
				if local_view.has_method("held_tool_kind"):
					var kind2 := str(local_view.held_tool_kind())
					if kind2 == "axe": ganim = "chop"
					elif kind2 == "pickaxe": ganim = "mine"
				local_view.set_action(ganim)
		"emote":
			if local_view != null: local_view.set_action("wave")
		"cast":
			if local_view != null: local_view.set_action("cast")
		"swim", "dive":
			if local_view != null: local_view.set_traversal_mode("swim", 0.8 if action_id == "dive" else 0.2)
			if camera_rig != null: camera_rig.set_motion_mode("swim")
		"glide", "fly":
			if local_view != null: local_view.set_traversal_mode("glide")
			if camera_rig != null: camera_rig.set_motion_mode("glide")
		"ground":
			if local_view != null: local_view.set_traversal_mode("ground")
			if camera_rig != null: camera_rig.set_motion_mode("ground")
		"crawl", "hover":
			if local_view != null: local_view.set_traversal_mode(action_id)
			if camera_rig != null: camera_rig.set_motion_mode("glide" if action_id == "hover" else "ground")
		"dodge", "roll", "block", "guard", "parry", "bow_draw", "eat", "drink", "fish", "cheer", "dance", "sit", "sleep", "craft", "pet", "salute", "throw", "interact", "push", "pull", "dig", "clap", "point", "laugh", "cry", "kneel", "pray", "carry":
			if local_view != null: local_view.set_action(action_id)

func _on_footstep(side: String, intensity: float) -> void:
	if camera_rig != null: camera_rig.trigger_feedback("step", intensity, side)

func _on_event(ev: Dictionary) -> void:
	if str(ev.get("player", "")) != client.player_id: return
	if str(ev.get("type", "")) == Ids.EVT_PLAYER_MOVED and ev.has("ack_seq"):
		predicted_position = prediction.reconcile(ev.get("pos", predicted_position), int(ev.ack_seq))
		_last_sent_position = predicted_position
		if local_view != null: local_view.global_position = predicted_position
	elif str(ev.get("type", "")) == Ids.EVT_PLAYER_HURT:
		if camera_rig != null:
			var damage := float(ev.get("damage", 1.0))
			camera_rig.trigger_feedback("hurt", clampf(damage / 18.0, 0.35, 1.4))
	elif str(ev.get("type", "")) == Ids.EVT_PLAYER_DIED:
		if camera_rig != null: camera_rig.trigger_feedback("impact", 1.0)
	elif str(ev.get("type", "")) == Ids.EVT_PLAYER_TELEPORT:
		prediction.reset()
		if camera_rig != null: camera_rig.trigger_feedback("teleport", 1.0)
		predicted_position = ev.get("pos", predicted_position)
		_last_sent_position = predicted_position
		facing_yaw = float(ev.get("yaw", facing_yaw))
		if local_view != null:
			local_view.global_position = predicted_position
			local_view.rotation.y = facing_yaw
		if camera_rig != null: camera_rig.snap_to_target()

func _on_rejected(seq: int, _error: String) -> void:
	if not prediction.has_sequence(seq): return
	prediction.reset()
	var player: Dictionary = client.mirror.players.get(client.player_id, {})
	predicted_position = player.get("pos", predicted_position)
	_last_sent_position = predicted_position
	if local_view != null: local_view.global_position = predicted_position

func _exit_tree() -> void:
	if _event_bus != null and _event_bus.has_signal("hud_action"):
		var hud_callback := Callable(self, "_on_hud_action")
		if _event_bus.is_connected("hud_action", hud_callback):
			_event_bus.disconnect("hud_action", hud_callback)
	if client != null and client.event_received.is_connected(_on_event): client.event_received.disconnect(_on_event)
	if client != null and client.rejected.is_connected(_on_rejected): client.rejected.disconnect(_on_rejected)
	if local_view != null and local_view.footstep.is_connected(_on_footstep): local_view.footstep.disconnect(_on_footstep)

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
const WALK_SPEED := 2.4           # natural walking pace (was 4.6: far too fast, owner feedback 2026-11-16)
const SPRINT_SPEED := 5.8          # must stay below Rules.MAX_MOVE_SPEED (server speed limit)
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
var air_alt_target := 8.0   # airship height above ground (air_up / air_down buttons); the host clamps it to AIR_MIN..AIR_MAX
var air_alt_now := 8.0
const AIR_CLIMB_SPEED := 6.0
var dive_target_y := DiveSystem.SURFACE_Y   # where a diver is heading vertically (set by the dive_up / dive_down buttons)

func _event_bus() -> Node:
	# Resolve the autoload at runtime so headless script tests can compile this controller
	# without depending on the editor's autoload class registry.
	return get_node_or_null("/root/EventBus")

func bind(p_client: GameClient, p_camera: CameraRig, p_joystick: TouchJoystick, p_view: PlayerView) -> void:
	client = p_client
	camera_rig = p_camera
	joystick = p_joystick
	local_view = p_view
	if local_view != null:
		predicted_position = local_view.global_position
		_last_sent_position = predicted_position
		facing_yaw = local_view.rotation.y
		if not local_view.landed.is_connected(_on_local_landed):
			local_view.landed.connect(_on_local_landed)
	if not EventBus.hud_action.is_connected(_on_hud_action):
		EventBus.hud_action.connect(_on_hud_action)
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

## Preserve true analog precision: the stick already removes its deadzone, so do not impose
## a minimum speed that makes the avatar jump to a brisk pace on the first tiny thumb movement.
static func speed_for_input(top_speed: float, input_magnitude: float) -> float:
	return maxf(top_speed, 0.0) * clampf(input_magnitude, 0.0, 1.0)

## The joystick has already applied its radial deadzone; only suppress numerical noise here.
static func has_movement_input(input_dir: Vector2) -> bool:
	return input_dir.length_squared() > 0.000001

func _process(delta: float) -> void:
	if client == null or not client.connected or local_view == null or not is_instance_valid(local_view): return
	var input_dir := _movement_input()
	_moving = has_movement_input(input_dir)
	if jump_clock >= 0.0:
		jump_clock += delta
		if jump_clock >= JUMP_TIME: jump_clock = -1.0
	var mount_speed := _mount_speed()
	if _moving:
		var basis := camera_rig.move_basis() if camera_rig != null else Basis.IDENTITY
		var direction3 := basis * Vector3(input_dir.x, 0.0, input_dir.y)
		var direction := Vector3(direction3.x, 0.0, direction3.z).normalized()
		var drive := _driven_vessel()
		var top_speed := float(VesselDeck.def_of(Game.data, drive).get("speed", 6.0)) * 0.97 if not drive.is_empty() else Rules.BOAT_SPEED * 0.97 if _is_sailing() else DiveSystem.CLIENT_SPEED if _is_diving() else mount_speed if mount_speed > 0.0 else (SPRINT_SPEED if _sprinting() else WALK_SPEED)
		if client.mirror.players.get(client.player_id, {}).get("effects", {}).has("swift"): top_speed *= Rules.SWIFT_MULT
		if not _is_sailing() and drive.is_empty(): top_speed *= Encumbrance.speed_mult(Game.data, client.mirror.players.get(client.player_id, {}))
		speed = speed_for_input(top_speed, input_dir.length())
		_step(direction * speed * delta)
		facing_yaw = atan2(-direction.x, -direction.z)
	_update_dive_vertical(delta)
	_update_air_vertical(delta)
	# Walk/run animation follows the avatar's real displacement (PlayerView._update_locomotion).
	var jump_offset := 0.0
	if jump_clock >= 0.0: jump_offset = sin(PI * jump_clock / JUMP_TIME) * JUMP_HEIGHT
	local_view.global_position = predicted_position + Vector3(0.0, jump_offset, 0.0)
	_update_boat_hull()
	local_view.rotation.y = facing_yaw
	if camera_rig != null:
		var camera_sprinting := _moving and not _is_sailing() and _sprinting()
		var camera_mode := CameraRig.select_camera_mode(
			_is_sailing(),
			local_view.is_falling(),
			local_view.swimming,
			local_view.mounted,
			camera_sprinting
		)
		camera_rig.follow(predicted_position, facing_yaw, _moving, camera_sprinting, camera_mode)
	_send_timer += delta
	if _send_timer >= SEND_INTERVAL:
		_send_timer = 0.0
		var delta_pos := predicted_position - _last_sent_position
		var seq := client.send_command({"type": Ids.CMD_MOVE, "pos": predicted_position, "yaw": facing_yaw, "fly_y": predicted_position.y})
		prediction.record(seq, delta_pos)
		_last_sent_position = predicted_position

## Moves the predicted position, refusing to enter water (the server would reject it) but sliding along the shore.
## The vessel (structure dict from the mirror) the local player is driving, or {}.
func _driven_vessel() -> Dictionary:
	var me: Dictionary = client.mirror.players.get(client.player_id, {})
	var sid := str(me.get("vessel_id", ""))
	return client.mirror.structures.get(sid, {}) if not sid.is_empty() else {}

func _is_sailing() -> bool:
	return str(client.mirror.players.get(client.player_id, {}).get("vehicle", "")) == "boat"

var _boat_hull: Node3D = null

## A simple hull under the avatar while sailing (placeholder until Lyra supplies a boat model).
func _update_boat_hull() -> void:
	var sailing := _is_sailing()
	if sailing and (_boat_hull == null or not is_instance_valid(_boat_hull)):
		_boat_hull = PlaceholderFactory.make("structure", "boat_hull")
		local_view.add_child(_boat_hull)
	if _boat_hull != null and is_instance_valid(_boat_hull): _boat_hull.visible = sailing

## While flying an airship the height above ground eases toward air_alt_target and follows the terrain.
func _update_air_vertical(delta: float) -> void:
	var drive := _driven_vessel()
	if drive.is_empty() or str(VesselDeck.def_of(Game.data, drive).get("medium", "sea")) != "air":
		air_alt_target = 8.0
		air_alt_now = 8.0
		return
	var before := air_alt_now
	air_alt_now = move_toward(air_alt_now, air_alt_target, AIR_CLIMB_SPEED * delta)
	if is_equal_approx(before, air_alt_now): return
	var g := maxf(TerrainSampler.height_at(client.mirror.world_seed, predicted_position.x, predicted_position.z), Rules.BOAT_WATER_Y)
	predicted_position.y = g + air_alt_now

func _is_diving() -> bool:
	return bool(client.mirror.players.get(client.player_id, {}).get("diving", false))

## While diving the height follows dive_target_y at VERTICAL_SPEED, held between the seabed and the surface (same clamp as the host).
func _update_dive_vertical(delta: float) -> void:
	if not _is_diving():
		dive_target_y = DiveSystem.SURFACE_Y
		return
	var seed := client.mirror.world_seed
	var p := predicted_position
	if not TerrainSampler.is_water(seed, p.x, p.z): return
	var y := move_toward(p.y, dive_target_y, DiveSystem.VERTICAL_SPEED * delta)
	predicted_position = DiveSystem.clamp_target(seed, Vector3(p.x, y, p.z))

func _step(move: Vector3) -> void:
	var world_seed := client.mirror.world_seed
	if _is_diving():
		# Swimming: water is passable in 3D (DiveSystem); land is entered at its own height, which ends the dive on the host.
		for c in [move, Vector3(move.x, 0.0, 0.0), Vector3(0.0, 0.0, move.z)]:
			if (c as Vector3).length_squared() < 0.000001: continue
			var nxt: Vector3 = predicted_position + (c as Vector3)
			predicted_position = DiveSystem.clamp_target(world_seed, Vector3(nxt.x, predicted_position.y, nxt.z))
			return
	var drive := _driven_vessel()
	if not drive.is_empty():
		var vd := VesselDeck.def_of(Game.data, drive)
		var vnext := predicted_position + move
		match str(vd.get("medium", "sea")):
			"sea":
				var r := float(vd.get("radius", 2.0)) * 0.6
				for off in [Vector3.ZERO, Vector3(r, 0, 0), Vector3(-r, 0, 0), Vector3(0, 0, r), Vector3(0, 0, -r)]:
					if not TerrainSampler.is_water(world_seed, vnext.x + off.x, vnext.z + off.z): return
				predicted_position = Vector3(vnext.x, Rules.BOAT_WATER_Y, vnext.z)
			"land":
				if TerrainSampler.is_water(world_seed, vnext.x, vnext.z) or TerrainSampler.slope_at(world_seed, vnext.x, vnext.z) > 0.9: return
				predicted_position = Vector3(vnext.x, TerrainSampler.height_at(world_seed, vnext.x, vnext.z), vnext.z)
			_:
				var ground := maxf(TerrainSampler.height_at(world_seed, vnext.x, vnext.z), Rules.BOAT_WATER_Y)
				predicted_position = Vector3(vnext.x, ground + air_alt_now, vnext.z)
		return
	if _is_sailing():
		# Boats ride the water surface; steering into the shore steps out (the server confirms).
		var nxt := predicted_position + move
		if TerrainSampler.is_water(world_seed, nxt.x, nxt.z):
			predicted_position = Vector3(nxt.x, Rules.BOAT_WATER_Y, nxt.z)
		else:
			predicted_position = Vector3(nxt.x, TerrainSampler.height_at(world_seed, nxt.x, nxt.z), nxt.z)
		return
	# Straight, then along each axis, then glancing off round obstacles (trees, rocks, pillars) so the player slides around
	# them instead of sticking when heading straight at the middle of one.
	var candidates := [move, Vector3(move.x, 0.0, 0.0), Vector3(0.0, 0.0, move.z),
		move.rotated(Vector3.UP, 0.7) * 0.8, move.rotated(Vector3.UP, -0.7) * 0.8, move.rotated(Vector3.UP, 1.3) * 0.5, move.rotated(Vector3.UP, -1.3) * 0.5]
	for c in candidates:
		var next: Vector3 = predicted_position + (c as Vector3)
		if (c as Vector3).length_squared() < 0.000001: continue
		var deck := VesselDeck.vessel_at(client.mirror.structures, Game.data, next.x, next.z, predicted_position.y)
		if not deck.is_empty():
			predicted_position = Vector3(next.x, VesselDeck.deck_y(deck), next.z)   # walking on a ship's deck
			return
		if TerrainSampler.is_water(world_seed, next.x, next.z): continue
		if _solid_at(next) and not _solid_at(predicted_position): continue   # buildings / walls of landmarks (leaving one is always allowed)
		predicted_position = next
		predicted_position.y = TerrainSampler.height_at(world_seed, next.x, next.z)
		return

func _solid_at(pos: Vector3) -> bool:
	var lv := get_tree().get_first_node_in_group("landmark_view") as LandmarkView if is_inside_tree() else null
	if lv != null and lv.is_blocked(pos.x, pos.z): return true
	return SolidObstacles.blocked(client.mirror.structures, client.mirror.nodes, pos.x, pos.z)

## Sprint requested AND allowed: a tired runner (stamina hit zero) can only walk until it recovers.
func _sprinting() -> bool:
	var wants := sprint_on or (joystick != null and joystick.sprint_latched)
	if not wants: return false
	var me: Dictionary = client.mirror.players.get(client.player_id, {})
	return not bool(me.get("tired", false))

func _mount_speed() -> float:
	var me: Dictionary = client.mirror.players.get(client.player_id, {})
	var mount_id := str(me.get("mount_id", ""))
	if mount_id.is_empty() or not client.mirror.creatures.has(mount_id): return 0.0
	var type_id := str(client.mirror.creatures[mount_id].get("type", ""))
	var def_speed := float(Game.data.get_def("creatures", type_id).get("speed", WALK_SPEED))
	# Sprint toggle = gallop (drains the mount's stamina on the host); an exhausted mount only walks. Constants are shared
	# with MovementSystem through MountStamina, so prediction and host agree.
	var gallop := sprint_on or (joystick != null and joystick.sprint_latched)
	return MountStamina.client_speed(def_speed, gallop, bool(me.get("mount_exhausted", false)), bool(me.get("mount_can_fly", false)))

func _on_hud_action(action_id: String) -> void:
	if action_id.begins_with("emote:"):   # chosen on the emote wheel
		if local_view != null and not local_view.mounted: local_view.set_action(action_id.substr(6))
		return
	match action_id:
		"dive_up":
			dive_target_y = DiveSystem.SURFACE_Y
		"dive_down":
			dive_target_y = Seabed.height_at(client.mirror.world_seed, predicted_position.x, predicted_position.z) + DiveSystem.FLOOR_CLEARANCE
		"jump":
			if jump_clock < 0.0:
				jump_clock = 0.0
				if local_view != null and not local_view.mounted: local_view.set_action("jump")
		"air_up": air_alt_target = minf(air_alt_target + 6.0, VesselSystem.AIR_MAX)
		"air_down": air_alt_target = maxf(air_alt_target - 6.0, VesselSystem.AIR_MIN)
		"sprint_toggle":
			sprint_on = not sprint_on
			var bus := _event_bus()
			if bus != null:
				bus.emit_signal("toast_requested", "ui.sprint_on" if sprint_on else "ui.sprint_off", [])
			sprint_changed.emit(sprint_on)
		"camera_cycle":
			if camera_rig != null: camera_rig.cycle_distance()
		"swing":
			if local_view != null:
				var anim := "attack"
				# weapon / tool specific action animation (sword combo, bow draw, pickaxe swing, ...)
				if local_view.has_method("held_tool_kind"):
					var held_kind := str(local_view.held_tool_kind())
					anim = PlayerView.action_anim(held_kind, false)
					if held_kind == "rod": anim = _fishing_press()
				local_view.set_action(anim)
		"climb":
			if local_view != null and not local_view.mounted: local_view.set_action("climb")
			if client != null:
				client.send_command({"type": Ids.CMD_CLIMB})
		"gather":
			if local_view != null:
				var ganim := "gather"
				if local_view.has_method("held_tool_kind"):
					var gkind := str(local_view.held_tool_kind())
					ganim = PlayerView.action_anim(gkind, true)
					if gkind == "rod": ganim = _fishing_press()
				local_view.set_action(ganim)
		"emote":
			if local_view != null: local_view.set_action(next_emote())
		"cast":
			if local_view != null: local_view.set_action("cast")

var _fishing := false
var _emote_i := -1

## Emote button cycles: wave, cheer, dance, the hero's own emote (flex / curtsy), then sitting down; one more press stands up.
func next_emote() -> String:
	var wheel: Array = HumanoidMoves.EMOTES.duplicate()
	var own := str(OwnerHeroes.get_def(OwnerHeroes.selected_id()).get("emote", ""))
	if own != "": wheel.append(own)
	wheel.append("sit")
	_emote_i = (_emote_i + 1) % (wheel.size() + 1)
	return "stand" if _emote_i >= wheel.size() else str(wheel[_emote_i])

## Rod in hand: first press casts the line (animation holds the rod out), the next press reels it in.
func _fishing_press() -> String:
	if client == null: return "fish_cast"
	if not _fishing:
		_fishing = true
		client.send_command({"type": Ids.CMD_FISH_CAST})
		return "fish_cast"
	_fishing = false
	client.send_command({"type": Ids.CMD_FISH_REEL})
	return "fish_catch"

func _on_event(ev: Dictionary) -> void:
	if str(ev.get("player", "")) != client.player_id: return
	var event_type := str(ev.get("type", ""))
	if event_type == Ids.EVT_PLAYER_HURT:
		if camera_rig != null:
			camera_rig.trigger_impact(CameraRig.impact_strength_for_damage(float(ev.get("damage", 0.0))), 0.38)
	elif event_type == Ids.EVT_RIDER_UNSEATED:
		if camera_rig != null:
			var fall_height := float(ev.get("height", 0.0))
			if local_view != null:
				fall_height += local_view.seat_height
			camera_rig.trigger_impact(CameraRig.impact_strength_for_fall(fall_height), 0.52)
	elif event_type == Ids.EVT_PLAYER_DIED:
		if camera_rig != null:
			camera_rig.trigger_impact(1.0, 0.72)
	elif event_type == Ids.EVT_PLAYER_MOVED and ev.has("ack_seq"):
		predicted_position = prediction.reconcile(ev.get("pos", predicted_position), int(ev.ack_seq))
		_last_sent_position = predicted_position
		if local_view != null: local_view.global_position = predicted_position
	elif str(ev.get("type", "")) == Ids.EVT_PLAYER_TELEPORT:
		prediction.reset()
		predicted_position = ev.get("pos", predicted_position)
		_last_sent_position = predicted_position
		facing_yaw = float(ev.get("yaw", facing_yaw))
		if local_view != null:
			local_view.global_position = predicted_position
			local_view.rotation.y = facing_yaw
		if camera_rig != null: camera_rig.snap_to_target()

func _on_local_landed(hard: bool) -> void:
	if camera_rig != null:
		camera_rig.trigger_impact(0.68 if hard else 0.3, 0.46 if hard else 0.3)

func _on_rejected(seq: int, error: String) -> void:
	var reject_key := "reject." + error          # explain why a gather/use was refused (night only, wrong weather, tool too weak...)
	if Localization.tr_key(reject_key) != reject_key: EventBus.toast_requested.emit(reject_key, [])
	if not prediction.has_sequence(seq): return
	prediction.reset()
	var player: Dictionary = client.mirror.players.get(client.player_id, {})
	predicted_position = player.get("pos", predicted_position)
	_last_sent_position = predicted_position
	if local_view != null: local_view.global_position = predicted_position

func _exit_tree() -> void:
	if local_view != null and is_instance_valid(local_view) and local_view.landed.is_connected(_on_local_landed):
		local_view.landed.disconnect(_on_local_landed)
	if EventBus.hud_action.is_connected(_on_hud_action): EventBus.hud_action.disconnect(_on_hud_action)
	if client != null and client.event_received.is_connected(_on_event): client.event_received.disconnect(_on_event)
	if client != null and client.rejected.is_connected(_on_rejected): client.rejected.disconnect(_on_rejected)

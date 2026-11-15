# STATUS: DONE
# PHASE: 1
# DEPENDS:
# SPEC: Third-person orbit camera: touch drag to rotate, pinch to zoom, smoothing, terrain-aware
#   boom retraction, never below terrain, auto-recentre behind the avatar while moving.
# API:
#   var camera: Camera3D
#   var terrain_height: Callable               # (x: float, z: float) -> float ; optional terrain sampler
#   func follow(pos: Vector3, facing_yaw: float, moving: bool) -> void
#   func move_basis() -> Basis
#   func snap_to_target() -> void
# NOTES: facing_yaw uses the same convention as player yaw: forward = Basis(UP, yaw) * -Z.
#   Only unhandled touches rotate the camera, so accepted UI touches do not turn it.
#   Terrain sampling retracts the boom before the camera enters a hillside. Wall/ceiling physics
#   obstruction requires collision geometry; the current streamed world has no physics colliders.
class_name CameraRig
extends Node3D

const MIN_DISTANCE := 3.0
const MAX_DISTANCE := 16.0
const MIN_COLLISION_DISTANCE := 1.0
const MIN_PITCH := 0.12
const MAX_PITCH := 1.35
const PIVOT_HEIGHT := 1.6
const DRAG_SENSITIVITY := 0.006
const PINCH_SENSITIVITY := 0.03
const RECENTRE_DELAY := 1.5
const RECENTRE_SPEED := 2.0
const FOLLOW_SMOOTH := 10.0
const GROUND_MARGIN := 0.6
const BOOM_TERRAIN_CLEARANCE := 0.45
const BOOM_SAMPLE_SPACING := 0.75
const BOOM_RETRACT_PADDING := 0.2
const BOOM_RETRACT_SPEED := 24.0
const BOOM_EXTEND_SPEED := 5.0

var camera: Camera3D = null
var terrain_height: Callable = Callable()
var sensitivity_multiplier := 1.0

var yaw: float = 0.0
var pitch: float = 0.48
var distance: float = 7.2

var _target: Vector3 = Vector3.ZERO
var _smoothed: Vector3 = Vector3.ZERO
var _facing_yaw: float = 0.0
var _moving: bool = false
var _idle_drag_time: float = 99.0
var _touches: Dictionary = {}      # finger index -> position
var _pinch_last: float = -1.0
var _first: bool = true
var _resolved_distance: float = 7.2

func _ready() -> void:
	_resolved_distance = distance
	camera = Camera3D.new()
	camera.far = 400.0
	camera.near = 0.1
	camera.fov = 62.0
	add_child(camera)
	camera.make_current()

func follow(pos: Vector3, facing_yaw: float, moving: bool) -> void:
	_target = pos
	_facing_yaw = facing_yaw
	_moving = moving
	if _first:
		_first = false
		yaw = facing_yaw
		_smoothed = pos

func snap_to_target() -> void:
	_smoothed = _target
	_update_camera_transform()

## Visual-only camera feedback; never changes the authoritative player transform.
func set_motion_mode(mode: String) -> void:
	_motion_mode = mode if mode in ["ground", "swim", "ride", "glide", "climb"] else "ground"

func trigger_feedback(kind: String, strength: float = 1.0, side: String = "left") -> void:
	var amount := clampf(strength, 0.0, 2.0)
	_feedback_events += 1
	match kind:
		"step":
			_motion_target.y += 0.018 * amount
			_motion_roll_target += -0.004 if side == "left" else 0.004
		"jump":
			_motion_target.y += 0.075 * amount
			_motion_velocity.y += 0.22 * amount
		"land":
			_motion_velocity.y -= 0.75 * amount
			_shake_strength = minf(1.0, _shake_strength + 0.2 * amount)
			_motion_roll_target *= 0.35
		"attack":
			_motion_roll_target += -0.012 * amount if side == "left" else 0.012 * amount
		"impact", "hurt":
			_shake_strength = minf(1.4, _shake_strength + 0.42 * amount)
			_motion_velocity += Vector3(0, -0.08 * amount, 0.04 * amount)
		"teleport":
			_shake_strength = minf(1.2, _shake_strength + 0.35 * amount)
			_motion_velocity.y += 0.16 * amount

func _update_motion_feedback(delta: float) -> void:
	_motion_clock += delta
	var idle_bob := 0.0
	match _motion_mode:
		"swim":
			idle_bob = sin(_motion_clock * 1.7) * 0.028
		"ride":
			idle_bob = sin(_motion_clock * 6.2) * 0.035
		"glide":
			idle_bob = sin(_motion_clock * 1.35) * 0.022
		"climb":
			idle_bob = sin(_motion_clock * 4.0) * 0.018
		_:
			idle_bob = sin(_motion_clock * 1.0) * 0.006
	var target := _motion_target + Vector3(0, idle_bob, 0)
	var acceleration := (target - _motion_offset) * 28.0 - _motion_velocity * 9.0
	_motion_velocity += acceleration * delta
	_motion_offset += _motion_velocity * delta
	var roll_acceleration := (_motion_roll_target - _motion_roll) * 30.0 - _motion_roll_velocity * 8.5
	_motion_roll_velocity += roll_acceleration * delta
	_motion_roll += _motion_roll_velocity * delta
	_motion_target = _motion_target.lerp(Vector3.ZERO, 1.0 - exp(-3.2 * delta))
	_motion_roll_target = lerpf(_motion_roll_target, 0.0, 1.0 - exp(-4.0 * delta))
	_shake_strength = maxf(0.0, _shake_strength - delta * 2.8)

func feedback_status() -> Dictionary:
	return {"mode": _motion_mode, "offset": _motion_offset, "roll": _motion_roll, "shake": _shake_strength, "events": _feedback_events}

func move_basis() -> Basis:
	return Basis(Vector3.UP, yaw)

func _process(delta: float) -> void:
	_idle_drag_time += delta
	var safe_delta := maxf(delta, 0.0)
	var follow_weight := 1.0 - exp(-FOLLOW_SMOOTH * safe_delta)
	_smoothed = _smoothed.lerp(_target, follow_weight)
	if _moving and _idle_drag_time > RECENTRE_DELAY:
		var recenter_weight := 1.0 - exp(-RECENTRE_SPEED * safe_delta)
		yaw = lerp_angle(yaw, _facing_yaw, recenter_weight)
	_update_motion_feedback(safe_delta)
	_update_camera_transform(safe_delta)

func _update_camera_transform(delta: float = 0.0) -> void:
	if camera == null or not camera.is_inside_tree():
		return
	var pivot := _smoothed + Vector3(0, PIVOT_HEIGHT, 0)
	var dir := Basis(Vector3.UP, yaw) * Vector3(0, sin(pitch), cos(pitch))
	var safe_distance := _terrain_safe_distance(pivot, dir, distance)
	if delta <= 0.0:
		_resolved_distance = safe_distance
	else:
		var retracting := safe_distance < _resolved_distance
		var response_speed := BOOM_RETRACT_SPEED if retracting else BOOM_EXTEND_SPEED
		var boom_weight := 1.0 - exp(-response_speed * delta)
		_resolved_distance = lerpf(_resolved_distance, safe_distance, boom_weight)
	var cam_pos := pivot + dir * _resolved_distance
	var floor_y := Rules.WATER_LEVEL + 0.3
	if terrain_height.is_valid():
		floor_y = maxf(floor_y, float(terrain_height.call(cam_pos.x, cam_pos.z)) + GROUND_MARGIN)
	if cam_pos.y < floor_y:
		cam_pos.y = floor_y
	camera.global_position = cam_pos + _motion_offset + Vector3(sin(_motion_clock * 31.0) * _shake_strength * 0.025, sin(_motion_clock * 43.0) * _shake_strength * 0.035, 0)
	camera.look_at(pivot, Vector3.UP)
	camera.rotate_object_local(Vector3.FORWARD, _motion_roll + sin(_motion_clock * 27.0) * _shake_strength * 0.006)

## Finds the first terrain ridge along the camera boom and retracts before it.
## Sampling is bounded so the cost stays predictable on mobile devices.
func _terrain_safe_distance(pivot: Vector3, direction: Vector3, desired_distance: float) -> float:
	if not terrain_height.is_valid() or desired_distance <= MIN_COLLISION_DISTANCE:
		return desired_distance
	var sample_count := clampi(int(ceil(desired_distance / BOOM_SAMPLE_SPACING)), 4, 32)
	for sample_index in range(1, sample_count + 1):
		var fraction := float(sample_index) / float(sample_count)
		var sample_pos := pivot + direction * desired_distance * fraction
		var terrain_y := float(terrain_height.call(sample_pos.x, sample_pos.z))
		if sample_pos.y < terrain_y + BOOM_TERRAIN_CLEARANCE:
			var last_safe_fraction := float(sample_index - 1) / float(sample_count)
			return clampf(
				desired_distance * last_safe_fraction - BOOM_RETRACT_PADDING,
				MIN_COLLISION_DISTANCE,
				desired_distance
			)
	return desired_distance

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			_touches[st.index] = st.position
		else:
			_touches.erase(st.index)
		_pinch_last = -1.0
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if not _touches.has(sd.index):
			return
		_touches[sd.index] = sd.position
		var sensitivity := maxf(sensitivity_multiplier, 0.0)
		if _touches.size() == 1:
			rotate_by(-sd.relative.x * DRAG_SENSITIVITY * sensitivity, sd.relative.y * DRAG_SENSITIVITY * sensitivity)
		elif _touches.size() >= 2:
			var pts: Array = _touches.values()
			var d := (pts[0] as Vector2).distance_to(pts[1] as Vector2)
			if _pinch_last > 0.0:
				zoom_by(-(d - _pinch_last) * PINCH_SENSITIVITY * sensitivity)
			_pinch_last = d
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_by(-1.0)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_by(1.0)

## Cycles close / medium / far camera distance (HUD eye button).
func cycle_distance() -> void:
	var steps := [4.5, 8.0, 13.0]
	var next: float = steps[0]
	for v in steps:
		if distance < float(v) - 0.5:
			next = float(v)
			break
	distance = next

func rotate_by(d_yaw: float, d_pitch: float) -> void:
	yaw += d_yaw
	pitch = clampf(pitch + d_pitch, MIN_PITCH, MAX_PITCH)
	_idle_drag_time = 0.0

func zoom_by(amount: float) -> void:
	distance = clampf(distance + amount, MIN_DISTANCE, MAX_DISTANCE)

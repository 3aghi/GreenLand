# STATUS: DONE
# PHASE: 1
# DEPENDS:
# SPEC: Third-person orbit camera: touch drag to rotate, pinch to zoom, smoothing, never below
#   terrain, auto-recentre behind the avatar while moving.
# API:
#   var camera: Camera3D                       # created in _ready and made current
#   var terrain_height: Callable               # (x: float, z: float) -> float ; optional, keeps the camera above ground
#   func follow(pos: Vector3, facing_yaw: float, moving: bool) -> void   # call every frame from the controller
#   func move_basis() -> Basis                 # joystick basis: stick up = -Z of this basis (flat, yaw only)
#   func snap_to_target() -> void              # jump without smoothing (after teleport / spawn)
# NOTES: facing_yaw uses the same convention as the player "yaw" field: forward = Basis(UP, yaw) * -Z.
#   Only touches that reach _unhandled_input rotate the camera, so UI controls (joystick, buttons)
#   that accept their touches never turn it. Mouse wheel zooms on desktop.
class_name CameraRig
extends Node3D

const MIN_DISTANCE := 3.0
const MAX_DISTANCE := 16.0
const MIN_PITCH := 0.12
const MAX_PITCH := 1.35
const PIVOT_HEIGHT := 1.6
const DRAG_SENSITIVITY := 0.006
const PINCH_SENSITIVITY := 0.03
const RECENTRE_DELAY := 1.5
const RECENTRE_SPEED := 2.0
const FOLLOW_SMOOTH := 10.0
const GROUND_MARGIN := 0.6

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

func _ready() -> void:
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

func move_basis() -> Basis:
	return Basis(Vector3.UP, yaw)

func _process(delta: float) -> void:
	_idle_drag_time += delta
	var follow_weight := 1.0 - exp(-FOLLOW_SMOOTH * maxf(delta, 0.0))
	_smoothed = _smoothed.lerp(_target, follow_weight)
	if _moving and _idle_drag_time > RECENTRE_DELAY:
		var recenter_weight := 1.0 - exp(-RECENTRE_SPEED * maxf(delta, 0.0))
		yaw = lerp_angle(yaw, _facing_yaw, recenter_weight)
	_update_camera_transform()

func _update_camera_transform() -> void:
	if camera == null or not camera.is_inside_tree():
		return
	var pivot := _smoothed + Vector3(0, PIVOT_HEIGHT, 0)
	var dir := Basis(Vector3.UP, yaw) * Vector3(0, sin(pitch), cos(pitch))
	var cam_pos := pivot + dir * distance
	var floor_y := Rules.WATER_LEVEL + 0.3
	if terrain_height.is_valid():
		floor_y = maxf(floor_y, float(terrain_height.call(cam_pos.x, cam_pos.z)) + GROUND_MARGIN)
	if cam_pos.y < floor_y:
		cam_pos.y = floor_y
	camera.global_position = cam_pos
	camera.look_at(pivot, Vector3.UP)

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

# STATUS: DONE
# PHASE: 1
# DEPENDS:
# SPEC: Third-person orbit camera: touch drag to rotate, pinch to zoom, smoothing, terrain-aware
#   boom retraction, never below terrain, auto-recentre behind the avatar while moving.
# API:
#   var camera: Camera3D
#   var terrain_height: Callable               # (x: float, z: float) -> float ; optional terrain sampler
#   func follow(pos: Vector3, facing_yaw: float, moving: bool, sprinting: bool = false, mode: String = "") -> void
#   func move_basis() -> Basis
#   func snap_to_target() -> void
#   func trigger_impact(strength: float, duration: float = 0.42) -> void
# NOTES: facing_yaw uses the same convention as player yaw: forward = Basis(UP, yaw) * -Z.
#   Only unhandled touches rotate the camera, so accepted UI touches do not turn it.
#   Terrain sampling retracts the boom before the camera enters a hillside. Wall/ceiling obstruction
#   remains a separate task until camera-queryable 3D collision geometry is available.
#   Touch gestures are discarded whenever a modal blocks input or the app loses focus.
class_name CameraRig
extends Node3D

const MIN_DISTANCE := 3.0
const MAX_DISTANCE := 16.0
const MIN_COLLISION_DISTANCE := 1.0
const MIN_PITCH := -0.7            # below GROUND_PITCH the camera stays at ground level and tilts up towards the sky
const GROUND_PITCH := 0.12
const MAX_PITCH := 0.95            # ~54 degrees: never a top-down view (Utopia-Origin style chase camera)
const DEFAULT_PITCH := 0.42
const PITCH_DRAG_FACTOR := 0.5     # vertical swipes are gentler than horizontal ones
const PITCH_RECENTRE_SPEED := 1.4
const PIVOT_HEIGHT := 1.6
const DRAG_SENSITIVITY := 0.006
const PINCH_SENSITIVITY := 0.03
const RECENTRE_DELAY := 1.5
const RECENTRE_SPEED := 2.0
const FOLLOW_SMOOTH := 10.0
const GROUND_MARGIN := 0.6
const BOOM_TERRAIN_CLEARANCE := 0.45
const BOOM_SAMPLE_SPACING := 1.25
const BOOM_CACHE_PIVOT_EPSILON := 0.002
const BOOM_CACHE_DIRECTION_DOT := 0.9999995
const BOOM_CACHE_DISTANCE_EPSILON := 0.002
const BOOM_CACHE_UNDERWATER_EPSILON := 0.002
const BOOM_REFINEMENT_STEPS := 4
const BOOM_RETRACT_PADDING := 0.2
const BASE_FOV := 62.0
const SPRINT_FOV := 67.0
const FOV_BLEND_SPEED := 5.0
const CAMERA_MODE_BLEND_SPEED := 4.5
const CAMERA_MODES := ["foot", "sprint", "mounted", "swimming", "sailing", "falling"]
const BOOM_EXTEND_SPEED := 5.0
const UNDERWATER_TRIGGER_DEPTH := 0.9
const UNDERWATER_PIVOT_DEPTH := 1.1
const UNDERWATER_SURFACE_MARGIN := 0.35
const UNDERWATER_CAMERA_BLEND_SPEED := 4.0

var camera: Camera3D = null
var terrain_height: Callable = Callable()
var sensitivity_multiplier := 1.0

var yaw: float = 0.0
var pitch: float = DEFAULT_PITCH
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
var _underwater_camera_blend := 0.0
var _sprinting := false
var _camera_mode := "foot"
var _mode_fov := BASE_FOV
var _target_mode_fov := BASE_FOV
var _mode_distance_offset := 0.0
var _target_mode_distance_offset := 0.0
var _mode_pivot_height := PIVOT_HEIGHT
var _target_mode_pivot_height := PIVOT_HEIGHT
var _impact_elapsed := -1.0
var _impact_duration := 0.0
var _impact_strength := 0.0
var _terrain_cache_valid := false
var _terrain_cache_pivot := Vector3.ZERO
var _terrain_cache_direction := Vector3.FORWARD
var _terrain_cache_desired_distance := 0.0
var _terrain_cache_result := 0.0
var _terrain_cache_underwater_blend := 0.0
var _terrain_cache_callable_hash := 0

func _ready() -> void:
	_resolved_distance = distance
	camera = Camera3D.new()
	camera.far = 400.0
	camera.near = 0.1
	camera.fov = 62.0
	add_child(camera)
	camera.make_current()

func follow(pos: Vector3, facing_yaw: float, moving: bool, sprinting: bool = false, mode: String = "") -> void:
	_target = pos
	_facing_yaw = facing_yaw
	_moving = moving
	_sprinting = moving and sprinting
	var requested_mode := mode.strip_edges().to_lower()
	if requested_mode.is_empty():
		requested_mode = "sprint" if _sprinting else "foot"
	_set_camera_mode(requested_mode)
	if _first:
		_first = false
		yaw = facing_yaw
		_smoothed = pos

func snap_to_target() -> void:
	_smoothed = _target
	_terrain_cache_valid = false
	_update_camera_transform()

## Adds a short, damped camera impulse without changing player movement or authoritative state.
func trigger_impact(strength: float, duration: float = 0.42) -> void:
	var requested := clampf(strength, 0.0, 1.0)
	if requested <= 0.0:
		return
	_impact_strength = maxf(_impact_strength, requested)
	_impact_duration = maxf(_impact_duration, maxf(duration, 0.05))
	_impact_elapsed = 0.0

## Sprint camera widens slightly to communicate speed while keeping the default view unchanged.
static func camera_fov_target(sprinting: bool) -> float:
	return SPRINT_FOV if sprinting else BASE_FOV

## Select a framing profile from the existing player presentation state. This never changes simulation.
static func select_camera_mode(sailing: bool, falling: bool, swimming: bool, mounted: bool, sprinting: bool) -> String:
	if falling:
		return "falling"
	if sailing:
		return "sailing"
	if swimming:
		return "swimming"
	if mounted:
		return "mounted"
	if sprinting:
		return "sprint"
	return "foot"

## Pure, data-only camera framing profiles. Distance and pivot offsets are added to user zoom/base height.
static func camera_profile_for(mode: String) -> Dictionary:
	match mode.strip_edges().to_lower():
		"sprint":
			return {"fov": SPRINT_FOV, "distance_offset": 0.55, "pivot_height": 1.68}
		"mounted":
			return {"fov": 65.0, "distance_offset": 1.1, "pivot_height": 2.0}
		"swimming":
			return {"fov": 64.0, "distance_offset": -0.35, "pivot_height": 1.4}
		"sailing":
			return {"fov": 66.0, "distance_offset": 1.25, "pivot_height": 1.42}
		"falling":
			return {"fov": 68.0, "distance_offset": 0.7, "pivot_height": 1.72}
		_:
			return {"fov": BASE_FOV, "distance_offset": 0.0, "pivot_height": PIVOT_HEIGHT}

func _set_camera_mode(mode: String) -> void:
	var next_mode := mode if CAMERA_MODES.has(mode) else "foot"
	if next_mode == _camera_mode:
		return
	_camera_mode = next_mode
	var profile := camera_profile_for(_camera_mode)
	_target_mode_fov = float(profile["fov"])
	_target_mode_distance_offset = float(profile["distance_offset"])
	_target_mode_pivot_height = float(profile["pivot_height"])

func _update_camera_mode(delta: float) -> void:
	var weight := 1.0 - exp(-CAMERA_MODE_BLEND_SPEED * maxf(delta, 0.0))
	_mode_fov = lerpf(_mode_fov, _target_mode_fov, weight)
	_mode_distance_offset = lerpf(_mode_distance_offset, _target_mode_distance_offset, weight)
	_mode_pivot_height = lerpf(_mode_pivot_height, _target_mode_pivot_height, weight)

## Deterministic damped impact rotation; kept pure so the response can be regression-tested.
static func impact_rotation_at(elapsed: float, strength: float) -> Vector2:
	if elapsed < 0.0 or strength <= 0.0:
		return Vector2.ZERO
	var envelope := exp(-7.5 * elapsed) * clampf(strength, 0.0, 1.0)
	return Vector2(sin(elapsed * 42.0) * 0.024, sin(elapsed * 34.0 + 0.7) * 0.018) * envelope

static func impact_strength_for_damage(damage: float) -> float:
	return 0.0 if damage <= 0.0 else clampf(0.22 + minf(damage, 24.0) * 0.025, 0.22, 0.82)

static func impact_strength_for_fall(height: float) -> float:
	return 0.0 if height <= 0.05 else clampf(0.28 + height * 0.045, 0.28, 0.92)

func move_basis() -> Basis:
	return Basis(Vector3.UP, yaw)

func _process(delta: float) -> void:
	# A modal can consume finger-up; never let an old gesture resume after it closes.
	if UiKit.blocked and not _touches.is_empty():
		_clear_touch_gesture()
	_idle_drag_time += delta
	var safe_delta := maxf(delta, 0.0)
	var follow_weight := 1.0 - exp(-FOLLOW_SMOOTH * safe_delta)
	_smoothed = _smoothed.lerp(_target, follow_weight)
	if _moving and _idle_drag_time > RECENTRE_DELAY:
		var recenter_weight := 1.0 - exp(-RECENTRE_SPEED * safe_delta)
		yaw = lerp_angle(yaw, _facing_yaw, recenter_weight)
		# While running, the tilt eases back to the comfortable default (like Utopia Origin).
		pitch = lerpf(pitch, DEFAULT_PITCH, 1.0 - exp(-PITCH_RECENTRE_SPEED * safe_delta))
	_update_underwater_camera_blend(safe_delta)
	_update_camera_mode(safe_delta)
	_update_camera_transform(safe_delta)

func _update_camera_transform(delta: float = 0.0) -> void:
	if camera == null or not camera.is_inside_tree():
		return
	var pivot := _camera_pivot_for(_smoothed)
	var eff_pitch := maxf(pitch, GROUND_PITCH)
	var dir := Basis(Vector3.UP, yaw) * Vector3(0, sin(eff_pitch), cos(eff_pitch))
	var requested_distance := clampf(distance + _mode_distance_offset, MIN_DISTANCE, MAX_DISTANCE)
	var safe_distance := _terrain_safe_distance(pivot, dir, requested_distance)
	_resolved_distance = resolve_boom_distance(_resolved_distance, safe_distance, delta)
	var cam_pos := pivot + dir * _resolved_distance
	cam_pos = _constrain_camera_position(pivot, cam_pos)
	camera.global_position = cam_pos
	camera.look_at(look_target_for(pivot, cam_pos, pitch), Vector3.UP)
	_apply_camera_presentation(delta)

## Where the camera aims. Normally at the pivot (the character); once the player drags below GROUND_PITCH
## the camera stays put and the aim climbs towards the sky (up to ~70 degrees), so you can lie back and look up.
static func look_target_for(pivot: Vector3, cam_pos: Vector3, p_pitch: float) -> Vector3:
	if p_pitch >= GROUND_PITCH: return pivot
	var t := clampf((GROUND_PITCH - p_pitch) / (GROUND_PITCH - MIN_PITCH), 0.0, 1.0)
	var flat := Vector3(pivot.x - cam_pos.x, 0.0, pivot.z - cam_pos.z)
	flat = flat.normalized() if flat.length() > 0.001 else Vector3.FORWARD
	var far := cam_pos + flat * 10.0 * cos(1.2) + Vector3.UP * 10.0 * sin(1.2)
	return pivot.lerp(far, t)

## Apply low-cost cinematic FOV and transient impact feedback after the stable look-at transform.
## The impact is rotational only, so it cannot push the camera through terrain or the water surface.
func _apply_camera_presentation(delta: float) -> void:
	var weight := 1.0 if delta <= 0.0 else 1.0 - exp(-FOV_BLEND_SPEED * maxf(delta, 0.0))
	camera.fov = lerpf(camera.fov, _mode_fov, weight)
	if _impact_elapsed < 0.0:
		return
	var rotation_offset := impact_rotation_at(_impact_elapsed, _impact_strength)
	camera.rotate_object_local(Vector3.RIGHT, rotation_offset.x)
	camera.rotate_object_local(Vector3.FORWARD, rotation_offset.y)
	_impact_elapsed += maxf(delta, 0.0)
	if _impact_elapsed >= _impact_duration:
		_impact_elapsed = -1.0
		_impact_duration = 0.0
		_impact_strength = 0.0

## Keep the camera target below the surface while the avatar is swimming deeply enough
## for the existing PlayerView swim threshold. This lets SkyView's underwater blend follow
## the actual camera instead of leaving it stranded above the water plane.
func _update_underwater_camera_blend(delta: float) -> void:
	var target := 1.0 if _smoothed.y <= Rules.WATER_LEVEL - UNDERWATER_TRIGGER_DEPTH else 0.0
	var weight := 1.0 - exp(-UNDERWATER_CAMERA_BLEND_SPEED * maxf(delta, 0.0))
	_underwater_camera_blend = lerpf(_underwater_camera_blend, target, weight)

func _camera_pivot_for(player_position: Vector3) -> Vector3:
	var pivot := player_position + Vector3(0.0, _mode_pivot_height, 0.0)
	var underwater_pivot_y := minf(pivot.y, Rules.WATER_LEVEL - UNDERWATER_PIVOT_DEPTH)
	pivot.y = lerpf(pivot.y, underwater_pivot_y, clampf(_underwater_camera_blend, 0.0, 1.0))
	return pivot

## Water is a floor only for an above-water avatar. Underwater, keep the camera below
## the surface while still respecting the sampled seabed/terrain clearance.
func _constrain_camera_position(pivot: Vector3, desired_position: Vector3) -> Vector3:
	var result := desired_position
	var underwater := pivot.y < Rules.WATER_LEVEL - UNDERWATER_SURFACE_MARGIN
	var floor_y := pivot.y - 0.5 if underwater else Rules.WATER_LEVEL + 0.3
	if terrain_height.is_valid():
		floor_y = maxf(floor_y, float(terrain_height.call(result.x, result.z)) + GROUND_MARGIN)
	if underwater:
		result.y = minf(result.y, Rules.WATER_LEVEL - UNDERWATER_SURFACE_MARGIN)
	if result.y < floor_y:
		result.y = floor_y
	return result

## Resolve terrain clearance without allowing the camera to ease through an obstruction.
## Retraction is an immediate safety clamp; only extension is smoothed to avoid visible popping
## when the player clears a ridge. A zero delta is used by snap_to_target and resolves exactly.
static func resolve_boom_distance(current_distance: float, safe_distance: float, delta: float) -> float:
	if delta <= 0.0 or safe_distance < current_distance:
		return safe_distance
	var extend_weight := 1.0 - exp(-BOOM_EXTEND_SPEED * delta)
	return lerpf(current_distance, safe_distance, extend_weight)

## Finds the first terrain ridge along the camera boom and retracts before it.
## The canonical terrain relief is smooth at metre scale, so a 1.25 m broad phase plus
## four local refinement steps keeps mobile query count lower without dropping ridge refinement.
func _terrain_safe_distance(pivot: Vector3, direction: Vector3, desired_distance: float) -> float:
	if not terrain_height.is_valid() or desired_distance <= MIN_COLLISION_DISTANCE:
		_terrain_cache_valid = false
		return desired_distance
	var normalized_direction := direction.normalized()
	var callable_hash := terrain_height.hash()
	# Once the camera is effectively stationary, reuse its last bounded terrain result.
	# Tight tolerances prevent the cache from hiding movement across a ridge or a dive transition.
	var cache_matches := (
		_terrain_cache_valid
		and callable_hash == _terrain_cache_callable_hash
		and pivot.distance_to(_terrain_cache_pivot) <= BOOM_CACHE_PIVOT_EPSILON
		and normalized_direction.dot(_terrain_cache_direction) >= BOOM_CACHE_DIRECTION_DOT
		and absf(desired_distance - _terrain_cache_desired_distance) <= BOOM_CACHE_DISTANCE_EPSILON
		and absf(_underwater_camera_blend - _terrain_cache_underwater_blend) <= BOOM_CACHE_UNDERWATER_EPSILON
	)
	if cache_matches:
		return _terrain_cache_result

	var safe_distance := desired_distance
	var sample_count := clampi(int(ceil(desired_distance / BOOM_SAMPLE_SPACING)), 4, 32)
	for sample_index in range(1, sample_count + 1):
		var fraction := float(sample_index) / float(sample_count)
		var sample_pos := pivot + normalized_direction * desired_distance * fraction
		var terrain_y := float(terrain_height.call(sample_pos.x, sample_pos.z))
		if sample_pos.y < terrain_y + BOOM_TERRAIN_CLEARANCE:
			var low_distance := desired_distance * float(sample_index - 1) / float(sample_count)
			var high_distance := desired_distance * fraction
			# Refine only an actual obstruction. Four bounded samples reduce visible over-retraction
			# without turning the mobile camera check into an unbounded terrain query.
			for _step in BOOM_REFINEMENT_STEPS:
				var mid_distance := (low_distance + high_distance) * 0.5
				var mid_pos := pivot + normalized_direction * mid_distance
				var mid_terrain := float(terrain_height.call(mid_pos.x, mid_pos.z))
				if mid_pos.y < mid_terrain + BOOM_TERRAIN_CLEARANCE:
					high_distance = mid_distance
				else:
					low_distance = mid_distance
			safe_distance = clampf(
				low_distance - BOOM_RETRACT_PADDING,
				MIN_COLLISION_DISTANCE,
				desired_distance
			)
			break

	_terrain_cache_valid = true
	_terrain_cache_pivot = pivot
	_terrain_cache_direction = normalized_direction
	_terrain_cache_desired_distance = desired_distance
	_terrain_cache_result = safe_distance
	_terrain_cache_underwater_blend = _underwater_camera_blend
	_terrain_cache_callable_hash = callable_hash
	return safe_distance

## Android may interrupt a gesture without delivering the matching finger-up event.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_clear_touch_gesture()

func _clear_touch_gesture() -> void:
	_touches.clear()
	_pinch_last = -1.0

func _unhandled_input(event: InputEvent) -> void:
	if UiKit.blocked:
		_clear_touch_gesture()
		return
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
			rotate_by(-sd.relative.x * DRAG_SENSITIVITY * sensitivity, sd.relative.y * DRAG_SENSITIVITY * sensitivity * PITCH_DRAG_FACTOR)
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

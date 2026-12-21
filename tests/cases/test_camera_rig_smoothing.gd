extends RefCounted
## Camera follow, input sensitivity and auto-recentre should behave consistently.

func run(t: TestCtx) -> void:
	run_look_up(t)
	var coarse := CameraRig.new()
	var fine := CameraRig.new()

	coarse.follow(Vector3.ZERO, 0.0, false)
	fine.follow(Vector3.ZERO, 0.0, false)
	coarse.follow(Vector3(10.0, 2.0, -4.0), 0.0, false)
	fine.follow(Vector3(10.0, 2.0, -4.0), 0.0, false)
	coarse._process(0.1)
	for i in 10:
		fine._process(0.01)
	t.check(coarse._smoothed.is_equal_approx(fine._smoothed), "camera position follow is frame-rate independent")

	coarse.follow(Vector3(10.0, 2.0, -4.0), PI * 0.5, true)
	fine.follow(Vector3(10.0, 2.0, -4.0), PI * 0.5, true)
	coarse._process(0.1)
	for i in 10:
		fine._process(0.01)
	t.check(absf(angle_difference(coarse.yaw, fine.yaw)) < 0.001, "camera auto-recentre is frame-rate independent")

	var normal := CameraRig.new()
	var reduced := CameraRig.new()
	normal.sensitivity_multiplier = 1.0
	reduced.sensitivity_multiplier = 0.5
	normal._touches[0] = Vector2.ZERO
	reduced._touches[0] = Vector2.ZERO
	var drag := InputEventScreenDrag.new()
	drag.index = 0
	drag.position = Vector2(100.0, 50.0)
	drag.relative = Vector2(100.0, 50.0)
	normal._unhandled_input(drag)
	reduced._unhandled_input(drag)
	t.check(absf(normal.yaw - reduced.yaw * 2.0) < 0.001, "camera drag respects sensitivity setting")
	t.check(absf((normal.pitch - CameraRig.DEFAULT_PITCH) - (reduced.pitch - CameraRig.DEFAULT_PITCH) * 2.0) < 0.001, "camera pitch drag respects sensitivity setting")

	# Reset the first finger after the drag assertion so the pinch fixture starts
	# from a known 100 px separation in both rigs.
	normal._touches[0] = Vector2.ZERO
	reduced._touches[0] = Vector2.ZERO
	normal._touches[1] = Vector2(100.0, 0.0)
	reduced._touches[1] = Vector2(100.0, 0.0)
	normal.distance = 7.2
	reduced.distance = 7.2
	normal._pinch_last = 100.0
	reduced._pinch_last = 100.0
	var pinch := InputEventScreenDrag.new()
	pinch.index = 1
	pinch.position = Vector2(120.0, 0.0)
	pinch.relative = Vector2(20.0, 0.0)
	normal._unhandled_input(pinch)
	reduced._unhandled_input(pinch)
	var normal_zoom := 7.2 - normal.distance
	var reduced_zoom := 7.2 - reduced.distance
	t.check(absf(normal_zoom - reduced_zoom * 2.0) < 0.001, "camera pinch zoom delta scales with sensitivity")

	# A modal must discard existing gestures and ignore new touches until it closes.
	var was_blocked := UiKit.blocked
	UiKit.blocked = false
	var modal_rig := CameraRig.new()
	modal_rig._touches[3] = Vector2(20.0, 30.0)
	modal_rig._touches[4] = Vector2(120.0, 30.0)
	modal_rig._pinch_last = 100.0
	UiKit.blocked = true
	modal_rig._process(0.016)
	t.check(modal_rig._touches.is_empty(), "modal opening clears active camera fingers")
	t.check(is_equal_approx(modal_rig._pinch_last, -1.0), "modal opening resets pinch baseline")
	var blocked_touch := InputEventScreenTouch.new()
	blocked_touch.index = 8
	blocked_touch.pressed = true
	modal_rig._unhandled_input(blocked_touch)
	t.check(modal_rig._touches.is_empty(), "camera ignores new touch starts while UI is blocked")
	UiKit.blocked = was_blocked

	# Android focus loss can omit finger-up; the next gesture must start cleanly.
	var focus_rig := CameraRig.new()
	focus_rig._touches[1] = Vector2(10.0, 10.0)
	focus_rig._touches[2] = Vector2(110.0, 10.0)
	focus_rig._pinch_last = 100.0
	focus_rig._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	t.check(focus_rig._touches.is_empty(), "application focus loss clears camera fingers")
	t.check(is_equal_approx(focus_rig._pinch_last, -1.0), "application focus loss resets pinch baseline")

	# A terrain obstruction must retract the camera before it can clip through a ridge;
	# the boom should only ease outward again after the obstruction clears.
	var blocked_boom := CameraRig.resolve_boom_distance(10.0, 4.0, 1.0 / 60.0)
	t.check(is_equal_approx(blocked_boom, 4.0), "camera boom clamps immediately to newly detected terrain clearance")
	var recovering_boom := CameraRig.resolve_boom_distance(4.0, 10.0, 0.1)
	t.check(recovering_boom > 4.0 and recovering_boom < 10.0, "camera boom extends smoothly after terrain obstruction clears")
	t.check(is_equal_approx(CameraRig.resolve_boom_distance(4.0, 10.0, 0.0), 10.0), "camera snap resolves the full safe boom distance immediately")

	var terrain_clear := CameraRig.new()
	var clear_sample_calls := [0]
	terrain_clear.terrain_height = func(_x: float, _z: float) -> float:
		clear_sample_calls[0] += 1
		return 0.0
	var boom_pivot := Vector3(0.0, CameraRig.PIVOT_HEIGHT, 0.0)
	var boom_direction := Vector3(0.0, sin(0.48), cos(0.48))
	var clear_distance := terrain_clear._terrain_safe_distance(boom_pivot, boom_direction, 7.2)
	t.check(is_equal_approx(clear_distance, 7.2), "camera boom keeps requested distance over flat terrain")
	t.check(clear_sample_calls[0] <= 6, "clear camera boom uses at most six terrain samples at 7.2 m")

	var terrain_ridge := CameraRig.new()
	terrain_ridge.terrain_height = func(_x: float, z: float) -> float:
		return 4.0 if z > 2.0 and z < 5.0 else 0.0
	var ridge_distance := terrain_ridge._terrain_safe_distance(boom_pivot, boom_direction, 7.2)
	t.check(ridge_distance < 7.2, "camera boom retracts before crossing a terrain ridge")
	t.check(ridge_distance >= CameraRig.MIN_COLLISION_DISTANCE, "camera boom preserves a safe minimum distance")
	var ridge_edge_distance := 2.0 / cos(0.48)
	var refined_limit := ridge_edge_distance - CameraRig.BOOM_RETRACT_PADDING
	var refinement_error := CameraRig.BOOM_SAMPLE_SPACING / pow(2.0, CameraRig.BOOM_REFINEMENT_STEPS)
	t.check(ridge_distance <= refined_limit + 0.001, "camera boom never extends beyond the refined ridge clearance")
	t.check(ridge_distance >= refined_limit - refinement_error - 0.01, "camera boom binary refinement avoids coarse over-retraction")

	# Sprint FOV and impact feedback are subtle, deterministic camera-only presentation.
	var sprint_fov := CameraRig.camera_fov_target(true)
	var walk_fov := CameraRig.camera_fov_target(false)
	t.check(sprint_fov > walk_fov, "sprint camera widens FOV without changing the normal view")
	var foot_profile := CameraRig.camera_profile_for("foot")
	var mount_profile := CameraRig.camera_profile_for("mounted")
	var swim_profile := CameraRig.camera_profile_for("swimming")
	var sail_profile := CameraRig.camera_profile_for("sailing")
	var fall_profile := CameraRig.camera_profile_for("falling")
	t.check(float(mount_profile["pivot_height"]) > float(foot_profile["pivot_height"]), "mounted camera frames the rider from a higher pivot")
	t.check(float(mount_profile["distance_offset"]) > 0.0, "mounted camera moves farther back for mount framing")
	t.check(float(swim_profile["pivot_height"]) < float(foot_profile["pivot_height"]), "swimming camera lowers its framing")
	t.check(float(sail_profile["distance_offset"]) > float(mount_profile["distance_offset"]), "sailing camera gives the boat a wider view")
	t.check(float(fall_profile["fov"]) > float(mount_profile["fov"]), "falling camera widens more than mounted framing")
	t.eq(CameraRig.select_camera_mode(false, true, true, true, true), "falling", "fall framing takes priority during mount knock-off")
	t.eq(CameraRig.select_camera_mode(true, false, false, true, false), "sailing", "sailing framing takes priority over mount framing")
	t.eq(CameraRig.select_camera_mode(false, false, true, false, false), "swimming", "swimming selects its dedicated camera framing")
	var mode_rig := CameraRig.new()
	mode_rig.follow(Vector3.ZERO, 0.0, false, false, "mounted")
	mode_rig.distance = 8.0
	mode_rig._update_camera_mode(0.1)
	t.check(mode_rig._mode_pivot_height > CameraRig.PIVOT_HEIGHT and mode_rig._mode_pivot_height < float(mount_profile["pivot_height"]), "camera mode changes are eased rather than snapped")
	t.check(is_equal_approx(mode_rig.distance, 8.0), "camera mode framing does not overwrite the player's selected zoom")
	var mode_coarse := CameraRig.new()
	var mode_fine := CameraRig.new()
	mode_coarse.follow(Vector3.ZERO, 0.0, false, false, "sailing")
	mode_fine.follow(Vector3.ZERO, 0.0, false, false, "sailing")
	mode_coarse._update_camera_mode(0.1)
	for i in 10:
		mode_fine._update_camera_mode(0.01)
	t.check(is_equal_approx(mode_coarse._mode_fov, mode_fine._mode_fov), "camera mode FOV transition is frame-rate independent")
	t.check(is_equal_approx(mode_coarse._mode_distance_offset, mode_fine._mode_distance_offset), "camera mode distance transition is frame-rate independent")
	t.check(is_equal_approx(mode_coarse._mode_pivot_height, mode_fine._mode_pivot_height), "camera mode pivot transition is frame-rate independent")
	mode_rig.free()
	mode_coarse.free()
	mode_fine.free()
	t.check(is_zero_approx(CameraRig.impact_strength_for_damage(0.0)), "zero damage produces no camera impact")
	t.check(CameraRig.impact_strength_for_damage(18.0) > CameraRig.impact_strength_for_damage(2.0), "larger hits produce stronger camera feedback")
	t.check(is_zero_approx(CameraRig.impact_strength_for_fall(0.0)), "a zero-height dismount does not create a fall impact")
	t.check(CameraRig.impact_strength_for_fall(8.0) > CameraRig.impact_strength_for_fall(1.0), "higher mount falls produce stronger camera feedback")
	var impact_offset := CameraRig.impact_rotation_at(0.08, 0.8)
	t.check(impact_offset.length_squared() > 0.0, "camera impact creates a transient rotational impulse")
	t.check(CameraRig.impact_rotation_at(-0.1, 1.0).is_zero_approx(), "camera impact is inactive before it is triggered")


	# The mobile camera should reuse the bounded terrain result only while its full query state is stable.
	var cached_calls := [0]
	var terrain_cached := CameraRig.new()
	terrain_cached.terrain_height = func(_x: float, _z: float) -> float:
		cached_calls[0] += 1
		return 0.0
	var cached_first := terrain_cached._terrain_safe_distance(boom_pivot, boom_direction, 7.2)
	var calls_after_first: int = int(cached_calls[0])
	var cached_second := terrain_cached._terrain_safe_distance(boom_pivot, boom_direction, 7.2)
	t.check(is_equal_approx(cached_first, cached_second), "cached terrain boom keeps the same safe distance")
	t.check(cached_calls[0] == calls_after_first, "stationary camera reuses terrain samples instead of querying every frame")
	terrain_cached._underwater_camera_blend = 0.5
	terrain_cached._terrain_safe_distance(boom_pivot, boom_direction, 7.2)
	t.check(cached_calls[0] > calls_after_first, "underwater transition invalidates the terrain sample cache")

	# The actual Camera3D transform must retain its boom geometry near the far edge of the canonical world.
	# This exercises the live Node3D/Camera3D transform path, not only the pure follow math above.
	var far_tree := Engine.get_main_loop() as SceneTree
	var far_rig := CameraRig.new()
	(far_tree.current_scene if far_tree.current_scene != null else far_tree.root).add_child(far_rig)   # root is still busy setting up children while the runner scene is _ready
	far_rig.terrain_height = func(_x: float, _z: float) -> float: return -100000.0
	var far_pivot := Vector3(65000.0, 0.0, -34000.0)
	far_rig.follow(far_pivot, 0.0, false)
	far_rig.snap_to_target()
	t.check(far_rig.camera != null and is_instance_valid(far_rig.camera), "far-world camera rig creates its live camera")
	if far_rig.camera != null and is_instance_valid(far_rig.camera):
		var far_boom := far_rig.camera.global_position.distance_to(far_pivot + Vector3(0.0, CameraRig.PIVOT_HEIGHT, 0.0))
		t.check(absf(far_boom - far_rig.distance) < 0.05,
			"far-world camera preserves boom distance within float precision (%.4f m)" % far_boom)
		var far_camera_offset := far_rig.camera.global_position - far_pivot
		t.check(far_camera_offset.is_finite(), "far-world camera transform remains finite")
	far_rig.queue_free()

	# Deep swimming moves the camera pivot below the waterline so SkyView can fade underwater.
	var water_level := Rules.WATER_LEVEL
	var water_rig := CameraRig.new()
	var dive_coarse := CameraRig.new()
	var dive_fine := CameraRig.new()
	water_rig._underwater_camera_blend = 0.0
	dive_coarse._smoothed = Vector3(0.0, water_level - 1.0, 0.0)
	dive_fine._smoothed = dive_coarse._smoothed
	dive_coarse._update_underwater_camera_blend(0.1)
	for i in 10:
		dive_fine._update_underwater_camera_blend(0.01)
	t.check(dive_coarse._underwater_camera_blend > 0.0 and dive_coarse._underwater_camera_blend < 1.0, "underwater camera transition is eased instead of snapping")
	t.check(is_equal_approx(dive_coarse._underwater_camera_blend, dive_fine._underwater_camera_blend), "underwater camera transition is frame-rate independent")
	var surface_pivot := water_rig._camera_pivot_for(Vector3(0.0, water_level + 0.2, 0.0))
	water_rig._underwater_camera_blend = 1.0
	var dive_pivot := water_rig._camera_pivot_for(Vector3(0.0, water_level - 1.0, 0.0))
	t.check(surface_pivot.y > water_level, "above-water camera keeps its normal shoulder-height pivot")
	t.check(is_equal_approx(dive_pivot.y, water_level - CameraRig.UNDERWATER_PIVOT_DEPTH), "deep-swim camera pivot moves below the waterline")
	var underwater_position := water_rig._constrain_camera_position(dive_pivot, Vector3(0.0, water_level + 2.0, 0.0))
	var underwater_limit := water_level - CameraRig.UNDERWATER_SURFACE_MARGIN
	t.check(underwater_position.y <= underwater_limit + 0.001, "underwater camera remains below the surface (got %.3f, limit %.3f, pivot %.3f)" % [underwater_position.y, underwater_limit, dive_pivot.y])
	water_rig._underwater_camera_blend = 0.0
	var above_water_position := water_rig._constrain_camera_position(surface_pivot, Vector3(0.0, water_level - 2.0, 0.0))
	t.check(above_water_position.y >= water_level + 0.3, "above-water camera still respects the water-plane floor")
	water_rig._underwater_camera_blend = 1.0
	water_rig.terrain_height = func(_x: float, _z: float) -> float: return water_level - 8.0
	var seabed_safe_position := water_rig._constrain_camera_position(dive_pivot, Vector3(0.0, water_level + 2.0, 0.0))
	t.check(seabed_safe_position.y >= water_level - 8.0 + CameraRig.GROUND_MARGIN, "underwater camera preserves seabed clearance")

	# Underwater atmosphere should deepen gradually rather than switch to a fixed fog value.
	var shallow_depth := SkyView.underwater_depth_factor(1.0)
	var mid_depth := SkyView.underwater_depth_factor(7.25)
	var deep_depth := SkyView.underwater_depth_factor(SkyView.UNDERWATER_DEEP_FULL)
	t.check(is_zero_approx(shallow_depth), "shallow water keeps the base underwater fog profile")
	t.check(mid_depth > 0.0 and mid_depth < 1.0, "underwater fog darkening blends progressively with depth")
	t.check(is_equal_approx(deep_depth, 1.0), "deep water reaches the full depth attenuation")
	t.check(SkyView.underwater_fog_multiplier(deep_depth) > SkyView.underwater_fog_multiplier(shallow_depth), "deep water receives denser fog than shallow water")
	t.check(not SkyView.underwater_bubbles_active(1.0, false), "underwater bubbles stay disabled without a bound follow camera")
	t.check(not SkyView.underwater_bubbles_active(0.1, true), "underwater bubbles stay off during the surface transition")
	t.check(SkyView.underwater_bubbles_active(0.5, true), "underwater bubbles activate after the camera submerges")

	coarse.follow(Vector3(3.0, 1.0, 7.0), 0.0, true, true)
	t.check(coarse._sprinting, "camera follow records sprint presentation state")
	coarse.snap_to_target()
	t.check(coarse._smoothed.is_equal_approx(Vector3(3.0, 1.0, 7.0)), "snap_to_target immediately updates the follow pivot")

	coarse.free()
	fine.free()
	normal.free()
	reduced.free()
	terrain_clear.free()
	terrain_ridge.free()
	terrain_cached.free()
	modal_rig.free()
	focus_rig.free()
	water_rig.free()
	dive_coarse.free()
	dive_fine.free()

func run_look_up(t: TestCtx) -> void:
	var piv := Vector3(0, 1.5, 0)
	var cam := Vector3(0, 0.6, 4)
	t.check(CameraRig.look_target_for(piv, cam, 0.48) == piv, "normal pitch aims at the character")
	var up := CameraRig.look_target_for(piv, cam, CameraRig.MIN_PITCH)
	t.check(up.y > cam.y + 8.0, "lowest pitch aims at the sky (%s)" % str(up))
	var rig := CameraRig.new()
	rig.rotate_by(0.0, -10.0)
	t.check(is_equal_approx(rig.pitch, CameraRig.MIN_PITCH), "pitch can go below the horizon down to MIN_PITCH")
	rig.rotate_by(0.0, 10.0)
	t.check(is_equal_approx(rig.pitch, CameraRig.MAX_PITCH) and CameraRig.MAX_PITCH < 1.0, "camera can never go near top-down")
	rig.free()
	var job := WorldMapUI.TileJob.new()
	job.center = Vector2.ZERO
	job.scale = 1.2
	job.cell_px = 14.0
	job.cols = 6
	job.rows = 4
	WorldMapUI._render_job(job, 12345, {})
	t.check(job.image != null and job.image.get_width() == 6, "static map tile renderer works off-instance")

extends RefCounted
## Humanoid gait (AnimationDriver._pose_gait): planted feet stay on the ground and do not slide, the swing foot clears
## the ground, knees only bend one way, and everything holds for different leg lengths (the new hero characters).

func _rig(thigh: float, shin: float, hip_y: float) -> Dictionary:
	var parts := {}
	var root := Node3D.new()
	parts["root"] = root
	for n in ["body", "head", "hair", "cape", "tail", "hips", "chest"]:
		var nd := Node3D.new(); root.add_child(nd); parts[n] = nd
	for side in ["l", "r"]:
		var sx := -1.0 if side == "l" else 1.0
		var arm := Node3D.new(); root.add_child(arm); arm.position = Vector3(sx * 0.2, hip_y + 0.5, 0); parts["arm_" + side] = arm
		var fore := Node3D.new(); arm.add_child(fore); fore.position = Vector3(0, -0.3, 0); parts["fore_" + side] = fore
		var leg := Node3D.new(); root.add_child(leg); leg.position = Vector3(sx * 0.07, hip_y, 0); parts["leg_" + side] = leg
		var sh := Node3D.new(); leg.add_child(sh); sh.position = Vector3(0, -thigh, 0); parts["shin_" + side] = sh
		var ft := Node3D.new(); sh.add_child(ft); ft.position = Vector3(0, -shin, 0); parts["foot_" + side] = ft
	parts["_thigh_len"] = thigh
	parts["_shin_len"] = shin
	return parts

func _ankle_world(parts: Dictionary, side: String) -> Vector3:
	var root := parts["root"] as Node3D
	var leg := parts["leg_" + side] as Node3D
	var sh := parts["shin_" + side] as Node3D
	var ft := parts["foot_" + side] as Node3D
	return (root.transform * leg.transform * sh.transform * ft.transform).origin

func _free(parts: Dictionary) -> void:
	(parts["root"] as Node3D).free()

func run(t: TestCtx) -> void:
	for legs in [[0.40, 0.38], [0.44, 0.42], [0.50, 0.47]]:
		for speed in [1.5, 2.5, 3.6, 5.0, 6.7]:
			_check_gait(t, float(legs[0]), float(legs[1]), float(speed))
	_check_ik(t)

func _check_ik(t: TestCtx) -> void:
	for x in [-0.4, -0.2, 0.0, 0.2, 0.4]:
		var sol := AnimationDriver.solve_leg(x, 0.72, 0.44, 0.42)
		var hip: float = sol[0]
		var knee: float = sol[1]
		var fx := 0.44 * sin(hip) + 0.42 * sin(hip - knee)
		var fd := 0.44 * cos(hip) + 0.42 * cos(hip - knee)
		t.check(absf(fx - x) < 0.003 and absf(fd - 0.72) < 0.003, "IK reaches the target x=%s (got %s,%s)" % [x, fx, fd])
		t.check(knee >= -0.001, "knee never bends backwards (x=%s knee=%s)" % [x, knee])

func _check_gait(t: TestCtx, thigh: float, shin: float, speed: float) -> void:
	var hip_y := thigh + shin + 0.05
	var parts := _rig(thigh, shin, hip_y)
	var drv := AnimationDriver.new()
	drv.bind(parts)
	var st := "run" if speed > 5.6 else "walk"
	var dt := 1.0 / 60.0
	var ground := 0.0
	var stand_ankle_y := hip_y - (thigh + shin)
	var body_z := 0.0
	var prev := [Vector3.ZERO, Vector3.ZERO]
	var planted := 0
	var slide_bad := 0
	var frames := 0
	var min_clear := 9.0
	var max_swing_lift := 0.0
	var worst_knee := 0.0
	for i in 420:
		drv.set_state(st, speed)
		drv.set_travel(speed * dt, speed)
		drv.update(dt)
		body_z -= speed * dt
		var root := parts["root"] as Node3D
		var cur := []
		for side in ["l", "r"]:
			var a := _ankle_world(parts, side)
			a.z += body_z
			cur.append(a)
			worst_knee = minf(worst_knee, (parts["shin_" + side] as Node3D).rotation.x * -1.0 * -1.0 + 0.0)
		if i > 150:
			frames += 1
			for k in 2:
				var clear: float = float(cur[k].y) - stand_ankle_y
				min_clear = minf(min_clear, clear)
				var prev_clear: float = float(prev[k].y) - stand_ankle_y
				# Swing start/end frames touch the ground for one tick while moving; only count a foot that
				# was on the ground on both consecutive frames as "planted".
				if absf(clear) < 0.0003 and absf(prev_clear) < 0.0003:
					planted += 1
					var vz: float = (float(cur[k].z) - float(prev[k].z)) / dt
					if absf(vz) > 0.12 * speed + 0.06:
						slide_bad += 1
				max_swing_lift = maxf(max_swing_lift, clear)
		prev = cur
		var knee_l := (parts["shin_l"] as Node3D).rotation.x
		var knee_r := (parts["shin_r"] as Node3D).rotation.x
		if knee_l > 0.01 or knee_r > 0.01:
			worst_knee = 1.0
	var tag := "leg %.2f+%.2f @ %.1f m/s" % [thigh, shin, speed]
	t.check(planted > frames * 2 * 0.12, "%s: feet really touch the ground (%d planted samples)" % [tag, planted])
	t.check(slide_bad <= int(planted * 0.08), "%s: planted feet do not skate (%d/%d bad)" % [tag, slide_bad, planted])
	t.check(min_clear > -0.015, "%s: feet never sink into the ground (%s)" % [tag, min_clear])
	t.check(max_swing_lift > 0.03, "%s: the swing foot clears the ground (%s)" % [tag, max_swing_lift])
	t.check(worst_knee < 0.5, "%s: knees never bend backwards" % tag)
	_free(parts)

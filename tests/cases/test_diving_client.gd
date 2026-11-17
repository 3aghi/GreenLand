# STATUS: DONE
extends RefCounted
## Client side of diving: buttons, breath bar, underwater look, seabed mesh, avatar depth, strings.

func run(t: TestCtx) -> void:
	# buttons
	var near := DiveControlsUI.layout_state({"diving": false}, true)
	t.check(bool(near["dive"]) and not bool(near["vertical"]), "near water: only the dive button")
	var far := DiveControlsUI.layout_state({"diving": false}, false)
	t.check(not bool(far["dive"]), "far from water: no dive button")
	var wet := DiveControlsUI.layout_state({"diving": true}, false)
	t.check(bool(wet["dive"]) and bool(wet["vertical"]), "while diving: leave button plus up/down")
	t.check(not bool(DiveControlsUI.layout_state({"mount_id": "m"}, true)["dive"]), "no dive button on a mount")
	# breath bar
	t.check(not bool(OxygenBarUI.read({})["shown"]), "no breath bar on foot")
	t.check(not bool(OxygenBarUI.read({"diving": true, "oxygen": 100.0, "pos": Vector3(0, -1.0, 0)})["shown"]), "no bar while floating with a full breath")
	var deep := OxygenBarUI.read({"diving": true, "oxygen": 60.0, "pos": Vector3(0, -5.0, 0)})
	t.check(bool(deep["shown"]) and is_equal_approx(float(deep["frac"]), 0.6) and bool(deep["submerged"]), "bar shows the breath when submerged")
	t.check(bool(OxygenBarUI.read({"diving": true, "oxygen": 40.0, "pos": Vector3(0, -1.0, 0)})["shown"]), "bar stays while the breath refills at the surface")
	t.check(bool(OxygenBarUI.read({"diving": true, "oxygen": 0.0, "pos": Vector3(0, -5.0, 0)})["drowning"]), "drowning flag at 0")
	# underwater look
	t.check(UnderwaterView.tint_for_depth(0.0).a == 0.0, "no tint above the surface")
	t.check(UnderwaterView.tint_for_depth(15.0).a > UnderwaterView.tint_for_depth(1.0).a, "deeper = darker")
	t.check(UnderwaterView.fog_density_for(15.0) > UnderwaterView.fog_density_for(1.0) and UnderwaterView.fog_density_for(0.0) == 0.0, "deeper = denser fog")
	# seabed mesh
	var data := GameData.new()
	data.load_all()
	var sim := Simulation.new(data)
	var mesh := UnderwaterView.build_seabed_mesh(sim.world.world_seed, 0.0, 0.0)
	var n := UnderwaterView.GRID + 1
	t.check(mesh.get_surface_count() == 1 and (mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() == n * n, "seabed mesh has %d vertices" % (n * n))
	t.check((mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() == UnderwaterView.GRID * UnderwaterView.GRID * 6, "and two triangles per cell")
	t.check(UnderwaterView.seabed_color(-12.0).get_luminance() < UnderwaterView.seabed_color(-1.0).get_luminance(), "the deep floor is darker than the shallows")
	# avatar depth
	var v := PlayerView.new()
	v.setup("p1", "Swimmer", "male", "starter")
	t.check(is_equal_approx(v._swim_offset(3.0), 3.0 - PlayerView.SWIM_FLOAT), "a plain swimmer always floats at the surface")
	v.set_diving(true)
	t.check(is_equal_approx(v._swim_offset(1.0), 1.0 - PlayerView.SWIM_FLOAT), "a diver at the surface floats like a swimmer")
	t.check(is_equal_approx(v._swim_offset(3.0), 0.0), "a diver below the surface stays at his depth")
	v.free()
	# strings (en + fa)
	for key in ["ui.dive", "ui.oxygen", "ui.drowning", "ui.dive_no_water", "ui.dive_swim_to_shore", "item.air_bubble_potion"]:
		t.check(Localization.tr_key(key) != key, "translated: " + key)
	t.check(DiveControlsUI.REFUSALS.size() == 2, "both refusal reasons have toasts")

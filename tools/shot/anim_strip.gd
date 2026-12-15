extends Node3D
## Renders N frames of a driver state on an owner hero, side view, into one PNG strip.
## usage: -- hero state out.png [yaw] [frames] [holdkind]
var _frames: Array = []
var _i := 0
var _out := ""
var _drv: AnimationDriver
var _char: Node3D
var _dur := 0.6
var _n := 8
var _sync: Node
var _pose_spec := ""
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	_out = a[2]
	var yaw := float(a[3]) if a.size() > 3 else 90.0
	_n = int(a[4]) if a.size() > 4 else 8
	_char = OwnerHeroes.build(a[0])
	add_child(_char)
	if OS.has_environment("OUTFIT"):
		for gid in OS.get_environment("OUTFIT").split(","): print("garment ", gid, OwnerHeroes.attach_garment(_char, gid))
	_sync = _char.get_node("RigSync")
	if OS.has_environment("SUPPORT"): _sync.set_breast_support(float(OS.get_environment("SUPPORT")))
	_drv = AnimationDriver.new()
	var parts := _char.get_meta("parts") as Dictionary
	_drv.bind(parts)
	_dur = float(AnimationDriver.ONE_SHOT_TIME.get(a[1], 1.2))
	if a.size() > 5:
		var stick := MeshInstance3D.new()
		var cm := CylinderMesh.new(); cm.top_radius = 0.02; cm.bottom_radius = 0.02; cm.height = 1.0
		stick.mesh = cm
		stick.rotation_degrees = Vector3(90, 0, 0) if a[5] == "fwd" else Vector3.ZERO
		stick.position = Vector3(0, -0.32, 0) if a[5] != "fwd" else Vector3(0, -0.32, -0.4)
		(parts["fore_r"] as Node3D).add_child(stick)
	if a[1].begins_with("pose:"): _pose_spec = a[1].substr(5)
	_drv.set_state("idle" if _pose_spec != "" else a[1], 1.0)
	var cam := Camera3D.new(); cam.fov = 30; add_child(cam)
	var d := Vector3(sin(deg_to_rad(yaw)), 0.1, cos(deg_to_rad(yaw))).normalized()
	cam.position = Vector3(0, 1.0, 0) + d * 4.2
	cam.look_at(Vector3(0, 0.95, 0), Vector3.UP)
	if OS.has_environment("FACE"):   # head close-up for hair / face checks
		cam.fov = 18; cam.position = Vector3(0, 1.55, 0) + d * 1.5; cam.look_at(Vector3(0, 1.52, 0), Vector3.UP)
	if OS.has_environment("ZOOM"):   # ZOOM=<height>,<fov>: framing on a body height (m) for garment checks
		var zz := OS.get_environment("ZOOM").split(",")
		cam.fov = float(zz[1]); cam.position = Vector3(0, float(zz[0]), 0) + d * 2.2; cam.look_at(Vector3(0, float(zz[0]), 0), Vector3.UP)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-35, 30, 0); add_child(sun)
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.55, 0.62, 0.7)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(0.8, 0.8, 0.85)
	add_child(env)
	set_process(true)
var _t := 0.0
var _next := 0
func _process(_d: float) -> void:
	# deterministic stepping: advance the driver by a fixed dt each rendered frame
	var dt := _dur / float(_n * 6)
	_drv.update(dt)
	if _pose_spec != "":
		for item in _pose_spec.split(";"):
			var kv := item.split("=")
			var v := kv[1].split(",")
			var n := (_char.get_meta("parts") as Dictionary).get(kv[0]) as Node3D
			if n != null: n.rotation = Vector3(float(v[0]), float(v[1]), float(v[2]))
	_sync._process(dt)
	_t += dt
	if _t >= _dur * float(_next) / float(_n) - 0.0001 and _next < _n:
		_frames.append(get_viewport().get_texture().get_image())
		_next += 1
	if _next >= _n:
		var w := (_frames[0] as Image).get_width() / 2
		var h := (_frames[0] as Image).get_height()
		var strip := Image.create(w * _n, h, false, Image.FORMAT_RGB8)
		for k in _n:
			var im := (_frames[k] as Image).duplicate() as Image
			im.convert(Image.FORMAT_RGB8)
			strip.blit_rect(im, Rect2i(w / 2, 0, w, h), Vector2i(k * w, 0))
		strip.save_png(_out)
		get_tree().quit()

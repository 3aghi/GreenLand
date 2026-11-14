extends RefCounted
## The minimap terrain render runs on a worker thread and only when the player/camera moved enough,
## so the main thread never pays ~80 ms every 0.6 s again.

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "game data loads for the minimap test")
	var sim := Simulation.new(data)
	var pair := LoopbackTransport.create_pair()
	var host := GameHost.new(sim, pair[0])
	var client := GameClient.new(pair[1])
	pair[0].start_host(0)
	client.join("MapTester", "", 0)
	for i in 10:
		host.update(Simulation.TICK_DT)
		client.transport.poll()
	t.check(client.player_id != "", "minimap test client was welcomed")

	var m := MinimapUI.new()
	m.client = client
	m._generate_map()
	t.check(m.map_texture != null, "bind-time render produces a texture")
	t.check(not m._map_is_stale(), "a fresh texture is not stale")

	m.camera_yaw += MinimapUI.REGEN_YAW_RAD * 2.0
	t.check(m._map_is_stale(), "turning the camera makes the texture stale")
	m.camera_yaw = m._map_yaw
	t.check(not m._map_is_stale(), "same yaw is fresh again")
	m._map_center.x += MinimapUI.REGEN_MOVE_M * 2.0
	t.check(m._map_is_stale(), "moving away from the texture centre makes it stale")
	m._map_center = m._player_pos()
	m.expanded = true
	t.check(m._map_is_stale(), "expanding the map (different world radius) makes it stale")
	m.expanded = false

	# Background render: starts a worker task, completes, swaps the texture in.
	var before := m.map_texture
	m._start_map_task()
	t.check(m._map_task != -1, "async render starts a worker task")
	var waited := 0
	while m._map_task != -1 and waited < 500:
		OS.delay_msec(10)
		m._poll_map_task()
		waited += 1
	t.eq(m._map_task, -1, "async render finished and was collected")
	t.check(m.map_texture != null and m.map_texture != before, "async render replaced the texture")

	# Image content: disc with transparent corners and an opaque centre.
	var job := MinimapUI.MapJob.new()
	job.world_radius = MinimapUI.WORLD_RADIUS
	m._render_map_job(job, int(client.mirror.world_seed))
	t.eq(job.image.get_width(), MinimapUI.MAP_SIZE, "minimap image has the configured size")
	t.eq(job.image.get_pixel(0, 0).a, 0.0, "outside the disc is transparent")
	t.eq(job.image.get_pixel(MinimapUI.MAP_SIZE / 2, MinimapUI.MAP_SIZE / 2).a, 1.0, "disc centre is opaque")
	m.free()

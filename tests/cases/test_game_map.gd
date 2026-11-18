extends RefCounted
## Game map: fog-of-war memory + persistence, pins, discovered portal points synced to the client, map hit-testing/zoom.

func run(t: TestCtx) -> void:
	var path := "user://test_map_memory.json"
	MapMemory.reset_for_tests(path)
	var key := MapMemory.key_for(1, "p1")
	t.check(not MapMemory.is_revealed(key, 5000.0, 5000.0), "far ground starts unexplored")
	t.check(MapMemory.touch(key, Vector3(5000, 0, 5000)), "walking reveals cells")
	t.check(MapMemory.is_revealed(key, 5000.0, 5000.0), "ground under the player is revealed")
	t.check(MapMemory.is_revealed(key, 5100.0, 5000.0), "ground 100 m away is revealed")
	t.check(not MapMemory.is_revealed(key, 5300.0, 5000.0), "ground 300 m away stays hidden")
	t.check(not MapMemory.touch(key, Vector3(5000, 0, 5000)), "revisiting reveals nothing new")
	t.check(MapMemory.add_pin(key, Vector2(100, 200)), "pin added")
	MapMemory.flush()
	MapMemory.reset_for_tests(path)       # forget in-memory state, reload from disk
	t.check(MapMemory.is_revealed(key, 5100.0, 5000.0), "explored cells survive a restart")
	t.eq(MapMemory.pins(key).size(), 1, "pin survives a restart")
	t.check(not MapMemory.remove_pin_near(key, Vector2(500, 500), 20.0), "pin far away is not removed")
	t.check(MapMemory.remove_pin_near(key, Vector2(105, 195), 20.0), "pin near the tap is removed")
	t.check(not MapMemory.is_revealed(MapMemory.key_for(2, "p1"), 5000.0, 5000.0), "another world has its own fog")
	for i in MapMemory.MAX_PINS: MapMemory.add_pin(key, Vector2(i, i))
	t.check(not MapMemory.add_pin(key, Vector2(1, 1)), "pin count is capped")
	MapMemory.reset_for_tests(path)
	DirAccess.remove_absolute(path)

	# Discovered portals are synced as positions so the map can draw portals that are far outside the streamed area.
	var data := GameData.new()
	t.check(data.load_all(), "game data loads")
	var sim := Simulation.new(data)
	sim.add_player("m", "Mapper")
	sim.step()
	var beacon: Dictionary = {}
	for sid in sim.world.structures:
		var st: Dictionary = sim.world.structures[sid]
		if str(st.get("building_id", "")) == "beacon" and str(st.get("landmark", "")) != "": beacon = st; break
	t.check(not beacon.is_empty(), "an island beacon exists")
	var me: Dictionary = sim.world.players["m"]
	me["pos"] = beacon["pos"]
	for i in Simulation.TICK_RATE * 2: sim.step()
	t.check((me.get("beacons", []) as Array).has(str(beacon["id"])), "standing at a beacon discovers it")
	var points: Dictionary = me.get("beacon_points", {})
	t.check(points.has(str(beacon["id"])), "discovered portal position is stored for the map")
	t.check((points.get(str(beacon["id"]), Vector3.ZERO) as Vector3).distance_to(beacon["pos"]) < 0.1, "stored position is the portal's")

	# Map widget maths.
	var ui := WorldMapUI.new()
	ui.map_area = Control.new()
	ui.map_area.size = Vector2(800, 400)
	ui.view_center = Vector2(1000, 2000)
	ui.zoom = 0.5
	var w := Vector2(1100, 2100)
	t.check(ui.to_world(ui.to_screen(w)).distance_to(w) < 0.01, "screen/world conversion round-trips")
	var before := ui.to_world(Vector2(600, 100))
	ui._set_zoom(0.9, Vector2(600, 100))
	t.check(ui.to_world(Vector2(600, 100)).distance_to(before) < 0.05, "zooming keeps the point under the finger fixed")
	t.check(ui.zoom <= WorldMapUI.MAX_ZOOM and ui.zoom >= WorldMapUI.MIN_ZOOM, "zoom stays within limits")
	ui._set_zoom(100.0)
	t.eq(ui.zoom, WorldMapUI.MAX_ZOOM, "zoom is clamped at the maximum")
	ui.map_area.free()
	ui.free()

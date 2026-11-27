# STATUS: DONE
# PHASE: 6
# DEPENDS: sim/terrain_sampler.gd, net/game_client.gd
# SPEC: Round terrain minimap (top-left). Tap expands to full-screen world map.
#   Expanded map shows portal/beacon markers; tap a discovered portal to fast-travel.
# API: bind(client); open_full_map(); var camera_yaw
class_name MinimapUI
extends Control

const MAP_SIZE := 112
const WORLD_RADIUS := 70.0
var R := 62.0
var expanded := false
signal expanded_changed(is_expanded: bool)

var client: GameClient
var camera_yaw := 0.0
var map_texture: ImageTexture
var area_name := ""
var clock_text := "--:--"
var temp_text := ""
var _timer := 0.0
var _coord := ""
var _beacon_hits: Array = []  # {id, screen: Vector2}

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(R * 2.0 + 20.0, R * 2.0 + 60.0)
	_generate_map()

func bind(p_client: GameClient) -> void:
	client = p_client
	_generate_map()
	queue_redraw()

const REGEN_MIN_INTERVAL := 0.35   # s between terrain re-renders
const REGEN_MOVE_M := 2.5          # re-render after the player moved this far (world metres)
const REGEN_YAW_RAD := 0.12        # ... or the camera turned this much
const REDRAW_INTERVAL := 0.1       # markers/arrow redraw rate (10 Hz)

var _map_task := -1                # WorkerThreadPool task id, -1 when idle
var _map_job: MapJob = null
var _map_center := Vector3.ZERO    # world position the current texture is centred on
var _map_yaw := 0.0                # camera yaw the current texture was rendered with
var _map_world_radius := WORLD_RADIUS
var _since_regen := 0.0
var _redraw_timer := 0.0

## Result container for the background terrain render.
class MapJob:
	extends RefCounted
	var image: Image
	var center := Vector3.ZERO
	var yaw := 0.0
	var world_radius := 70.0

var _memory_timer := 0.0
var _memory_changed := 0

func _process(delta: float) -> void:
	_memory_timer += delta
	if _memory_timer >= 1.0 and client != null:
		_memory_timer = 0.0
		var key := MapMemory.key_for(int(client.mirror.world_seed), client.player_id)
		if MapMemory.touch(key, _player_pos()): _memory_changed += 1
		if _memory_changed >= 20:
			_memory_changed = 0
			MapMemory.flush()
	_since_regen += delta
	_poll_map_task()
	if _map_task == -1 and client != null and _since_regen >= REGEN_MIN_INTERVAL and _map_is_stale():
		_start_map_task()
	_redraw_timer += delta
	if _redraw_timer >= REDRAW_INTERVAL:
		_redraw_timer = 0.0
		queue_redraw()

func _player_pos() -> Vector3:
	if client == null: return Vector3.ZERO
	return client.mirror.players.get(client.player_id, {}).get("pos", Vector3.ZERO)

func _current_world_radius() -> float:
	return WORLD_RADIUS * (3.6 if expanded else 1.0)

func _map_is_stale() -> bool:
	if map_texture == null: return true
	if not is_equal_approx(_map_world_radius, _current_world_radius()): return true
	if absf(angle_difference(_map_yaw, camera_yaw)) > REGEN_YAW_RAD: return true
	var p := _player_pos()
	return Vector2(p.x - _map_center.x, p.z - _map_center.z).length() > REGEN_MOVE_M

func _start_map_task() -> void:
	_since_regen = 0.0
	var job := MapJob.new()
	job.center = _player_pos()
	job.yaw = camera_yaw
	job.world_radius = _current_world_radius()
	_map_job = job
	_coord = "%d, %d" % [int(job.center.x) + 5000, int(job.center.z) + 5000]
	var world_seed := int(client.mirror.world_seed)
	_map_task = WorkerThreadPool.add_task(Callable(self, "_render_map_job").bind(job, world_seed), false, "GreenLand minimap")

func _poll_map_task() -> void:
	if _map_task == -1 or not WorkerThreadPool.is_task_completed(_map_task): return
	WorkerThreadPool.wait_for_task_completion(_map_task)
	_map_task = -1
	var job := _map_job
	_map_job = null
	if job == null or job.image == null: return
	map_texture = ImageTexture.create_from_image(job.image)
	_map_center = job.center
	_map_yaw = job.yaw
	_map_world_radius = job.world_radius
	queue_redraw()

func _exit_tree() -> void:
	if _map_task != -1: WorkerThreadPool.wait_for_task_completion(_map_task)
	_map_task = -1

func _centre() -> Vector2:
	return Vector2(size.x * 0.5, size.y * 0.5 + (0.0 if expanded else 20.0))

func open_full_map() -> void:
	EventBus.ui_panel_requested.emit("map")

func _gui_input(event: InputEvent) -> void:
	var pressed := false
	var pos := Vector2.ZERO
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		pressed = true
		pos = event.position
	elif event is InputEventScreenTouch and event.pressed:
		pressed = true
		pos = event.position
	if not pressed:
		return
	accept_event()
	if expanded:
		# Tap portal marker to travel; otherwise close
		for hit in _beacon_hits:
			if pos.distance_to(hit["screen"]) <= 28.0:
				_request_travel(str(hit["id"]))
				return
		_set_expanded(false)
	else:
		EventBus.ui_panel_requested.emit("map")       # the real map (zoom, pins, portals, fog of war)

func _request_travel(structure_id: String) -> void:
	if client == null or structure_id.is_empty():
		return
	client.send_command({"type": Ids.CMD_BEACON_TRAVEL, "structure_id": structure_id})


func _set_expanded(value: bool) -> void:
	if expanded == value: return
	expanded = value
	if expanded:
		R = 142.0
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		custom_minimum_size = Vector2.ZERO
		z_index = 100
	else:
		R = 62.0
		anchor_left = 0.0
		anchor_top = 0.0
		anchor_right = 0.0
		anchor_bottom = 0.0
		position = Vector2(86.0, 100.0)
		size = Vector2(164.0, 190.0)
		custom_minimum_size = Vector2(144.0, 184.0)
		z_index = 0
	expanded_changed.emit(expanded)
	queue_redraw()

## Synchronous render, used on bind so the very first frame has a map. Later updates run in the background.
func _generate_map() -> void:
	if client == null: return
	var job := MapJob.new()
	job.center = _player_pos()
	job.yaw = camera_yaw
	job.world_radius = _current_world_radius()
	_coord = "%d, %d" % [int(job.center.x) + 5000, int(job.center.z) + 5000]
	_render_map_job(job, int(client.mirror.world_seed))
	map_texture = ImageTexture.create_from_image(job.image)
	_map_center = job.center
	_map_yaw = job.yaw
	_map_world_radius = job.world_radius
	_since_regen = 0.0

## Pure terrain sampling into an Image; safe to run on a worker thread (touches no scene nodes).
func _render_map_job(job: MapJob, world_seed: int) -> void:
	var img := Image.create(MAP_SIZE, MAP_SIZE, false, Image.FORMAT_RGBA8)
	var half := float(MAP_SIZE) * 0.5
	var s := sin(job.yaw)
	var co := cos(job.yaw)
	for y in MAP_SIZE:
		for x in MAP_SIZE:
			var dx := (float(x) + 0.5 - half) / half
			var dy := (float(y) + 0.5 - half) / half
			if dx * dx + dy * dy > 1.0:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			# rotate so that "up" on the map is the camera forward direction
			var wx := job.center.x + (dx * co + dy * s) * job.world_radius
			var wz := job.center.z + (-dx * s + dy * co) * job.world_radius
			var c := _color_for(TerrainSampler.biome_at(world_seed, wx, wz))
			var h := TerrainSampler.height_at(world_seed, wx, wz)
			if h > 0.0: c = c.lightened(clampf((h - 1.5) * 0.04, -0.1, 0.25))
			img.set_pixel(x, y, c)
	job.image = img

func _draw() -> void:
	if expanded:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.015, 0.035, 0.09, 0.88), true)
	var c := _centre()
	var font := get_theme_default_font()
	draw_string_outline(font, Vector2(6.0, 20.0), clock_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 5, Color(0, 0, 0, 0.9))
	draw_string(font, Vector2(6.0, 20.0), clock_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)
	draw_string_outline(font, Vector2(size.x - 62.0, 20.0), temp_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 5, Color(0, 0, 0, 0.9))
	draw_string(font, Vector2(size.x - 62.0, 20.0), temp_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)
	draw_circle(c, R + 4.0, Color(0.04, 0.12, 0.14, 0.85))
	if map_texture != null:
		# The texture lags the player/camera by at most one background render: compensate so it glides.
		var me := _player_pos()
		var shift := Vector2(_map_center.x - me.x, _map_center.z - me.z) / _map_world_radius
		shift = shift.rotated(camera_yaw) * R
		draw_set_transform(c + shift, camera_yaw - _map_yaw, Vector2.ONE)
		draw_texture_rect(map_texture, Rect2(-Vector2.ONE * R, Vector2.ONE * R * 2.0), false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_arc(c, R + 3.0, 0.0, TAU, 56, Color(0.7, 0.95, 0.9, 0.95), 3.0, true)
	if client != null:
		var player: Dictionary = client.mirror.players.get(client.player_id, {})
		var pos: Vector3 = player.get("pos", Vector3.ZERO)
		var s := sin(camera_yaw)
		var co := cos(camera_yaw)
		for nid in client.mirror.nodes:
			var node: Dictionary = client.mirror.nodes[nid]
			if not bool(node.get("alive", true)): continue
			_dot(c, pos, node.get("pos", Vector3.ZERO), s, co, Color(1.0, 0.9, 0.35), 2.0)
		for cid in client.mirror.creatures:
			var cr: Dictionary = client.mirror.creatures[cid]
			if not bool(cr.get("alive", true)): continue
			_dot(c, pos, cr.get("pos", Vector3.ZERO), s, co, Color(0.4, 1.0, 0.5) if bool(cr.get("tamed", false)) else Color(1.0, 0.35, 0.3), 2.6)
		_beacon_hits.clear()
		var known: Array = player.get("beacons", [])
		for sid in client.mirror.structures:
			var st: Dictionary = client.mirror.structures[sid]
			var bid := str(st.get("building_id", st.get("type", "")))
			var is_portal := bid == "beacon" or bid.ends_with("_beacon")
			if is_portal:
				var screen := _world_to_map(c, pos, st.get("pos", Vector3.ZERO), s, co)
				if screen != Vector2.INF:
					var discovered := known.has(str(sid))
					var col := Color(0.25, 0.85, 1.0) if discovered else Color(0.45, 0.45, 0.55)
					draw_circle(screen, 7.0 if expanded else 4.0, col)
					draw_arc(screen, 10.0 if expanded else 5.5, 0.0, TAU, 16, Color(1, 1, 1, 0.85 if discovered else 0.35), 2.0, true)
					if expanded and discovered:
						_beacon_hits.append({"id": str(sid), "screen": screen})
						draw_string(get_theme_default_font(), screen + Vector2(12, 4), Localization.tr_key("minimap.portal"), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.7, 0.95, 1.0))
			elif str(st.get("owner", "")) == str(client.player_id) and str(st.get("building_id", "")) in ["sleeping_bag", "bed", "home_sign", "hearth_cornerstone"]:
				var screen2 := _world_to_map(c, pos, st.get("pos", Vector3.ZERO), s, co)
				if screen2 != Vector2.INF:
					var is_bound := str(player.get("respawn_id", "")) == str(sid)
					draw_circle(screen2, 6.0 if expanded else 3.5, Color(0.35, 1.0, 0.55) if is_bound else Color(0.55, 0.9, 0.65))
					if expanded:
						draw_string(get_theme_default_font(), screen2 + Vector2(12, 4), Localization.tr_key("minimap.home") if is_bound else Localization.tr_key("minimap.bed"), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.7, 1.0, 0.8))
			else:
				_dot(c, pos, st.get("pos", Vector3.ZERO), s, co, Color.WHITE, 2.4)
		var facing := float(player.get("yaw", 0.0)) - camera_yaw
		var f := Vector2(-sin(facing), -cos(facing))
		var rgt := Vector2(-f.y, f.x)
		draw_colored_polygon(PackedVector2Array([c + f * 8.0, c - f * 5.0 + rgt * 5.5, c - f * 2.0, c - f * 5.0 - rgt * 5.5]), Color.WHITE)
	# Area name: shrink the font until it fits inside the minimap width (was clipped for long names).
	var afs := 15
	var aw := font.get_string_size(area_name, HORIZONTAL_ALIGNMENT_CENTER, -1, afs).x
	var amax := R * 2.0 - 8.0
	while aw > amax and afs > 9:
		afs -= 1
		aw = font.get_string_size(area_name, HORIZONTAL_ALIGNMENT_CENTER, -1, afs).x
	var aw_draw := minf(aw, amax)
	# Upper half of the circle: the mail/peace round buttons sit on the left/right edge of the lower half and hid the name.
	var ay := c.y - R * 0.5
	draw_string_outline(font, Vector2(c.x - aw_draw * 0.5, ay), area_name, HORIZONTAL_ALIGNMENT_LEFT, amax, afs, 5, Color(0, 0, 0, 0.9))
	draw_string(font, Vector2(c.x - aw_draw * 0.5, ay), area_name, HORIZONTAL_ALIGNMENT_LEFT, amax, afs, Color(1, 1, 1, 0.95))
	var cw := font.get_string_size(_coord, HORIZONTAL_ALIGNMENT_CENTER, -1, 13).x
	draw_string_outline(font, Vector2(c.x - cw * 0.5, c.y + R + 20.0), _coord, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color(0, 0, 0, 0.9))
	draw_string(font, Vector2(c.x - cw * 0.5, c.y + R + 20.0), _coord, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.85, 0.95, 1.0))
	if expanded:
		draw_string(font, Vector2(c.x - 110.0, c.y + R + 40.0), Localization.tr_key("minimap.tap_hint"), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.7, 0.88, 1.0, 0.9))

func _world_to_map(c: Vector2, me: Vector3, target: Vector3, s: float, co: float) -> Vector2:
	var radius_world := WORLD_RADIUS * (3.6 if expanded else 1.0)
	var dx := (target.x - me.x) / radius_world
	var dz := (target.z - me.z) / radius_world
	var u := dx * co - dz * s
	var v := dx * s + dz * co
	var p := Vector2(u, v)
	if p.length() > 0.96:
		return Vector2.INF
	return c + p * R

func _dot(c: Vector2, me: Vector3, target: Vector3, s: float, co: float, col: Color, r: float) -> void:
	var radius_world := WORLD_RADIUS * (3.6 if expanded else 1.0)
	var dx := (target.x - me.x) / radius_world
	var dz := (target.z - me.z) / radius_world
	var u := dx * co - dz * s
	var v := dx * s + dz * co
	var p := Vector2(u, v)
	if p.length() > 0.96: return
	draw_circle(c + p * R, r, col)

func _color_for(biome: String) -> Color:
	match biome:
		"meadow": return Color("#6CBB50")
		"shore": return Color("#E8D59A")
		"ember_isle": return Color("#6B4B3E")
		"rocky_hills": return Color("#8E949C")
		"pine_forest": return Color("#2E7A4A")
		"coral_reef": return Color("#2F8FD6")
		_: return Color("#315F91")

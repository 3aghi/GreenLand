# STATUS: DONE
# SPEC: The game map. Opened by tapping the minimap / the map button. Terrain painted per region theme with fog of war
#   (unexplored ground is dimmed), pinch + wheel + button zoom, drag pan, tap a marker for details / portal travel,
#   long-press anywhere to drop a pin (long-press a pin to remove it). Portals come from world.json (grey) and from
#   the player's discovered portals (cyan, tap -> travel for coins). Pins and explored cells live in MapMemory.
# API: bind(client)
class_name WorldMapUI
extends Control

class MapCanvas extends Control:
	var map_owner: WorldMapUI
	func _draw() -> void:
		if map_owner != null: map_owner._draw_map()
	func _gui_input(event: InputEvent) -> void:
		if map_owner != null: map_owner._on_map_input(event)

## Result of the background terrain render.
class TileJob:
	extends RefCounted
	var image: Image
	var center := Vector2.ZERO      # world centre of the image
	var scale := 1.0                # screen px per metre the image was rendered for
	var cols := 0
	var rows := 0
	var cell_px := 8.0

var client: GameClient
var map_area: Control
var coord_label: Label
var info_panel: PanelContainer
var info_label: Label
var info_travel: Button
var info_pin: Button
var filters := {"resources": true, "landmarks": true, "pins": true, "missions": true}

var view_center := Vector2.ZERO       # world metres at the centre of the map area
var zoom := 1.0
var _player_pos := Vector3.ZERO
var _world_seed := 1
var _mem_key := ""
var _selected: Dictionary = {}        # {kind, pos: Vector2, id, label}

var _pointers: Dictionary = {}        # pointer id -> Vector2 (screen)
var _press_start := Vector2.ZERO
var _press_time := 0.0
var _press_moved := 0.0
var _press_active := false
var _long_fired := false
var _pinch_last := 0.0

## The last rendered terrain tile survives panel instances, and `prewarm` renders one in the background
## right after the world starts, so opening the map shows terrain immediately instead of after a pause.
static var _cache_job: TileJob = null
static var _cache_seed := -1
static var _warm_task := -1
static var _warm_job: TileJob = null
static var _warm_seed := -1

static func prewarm(p_client: GameClient, view_size: Vector2) -> void:
	if p_client == null or _warm_task != -1: return
	var seed_value := int(p_client.mirror.world_seed)
	if _cache_job != null and _cache_seed == seed_value: return
	var me: Dictionary = p_client.mirror.players.get(p_client.player_id, {})
	var pos: Vector3 = me.get("pos", Vector3.ZERO)
	var job := TileJob.new()
	job.center = Vector2(pos.x, pos.z)
	job.scale = 2.0 * 0.6
	job.cell_px = CELL_PX * 2.0                     # coarse: the exact tile replaces it a moment after opening
	job.cols = int(ceil(view_size.x * 1.5 / job.cell_px))
	job.rows = int(ceil(view_size.y * 1.5 / job.cell_px))
	_warm_job = job
	_warm_seed = seed_value
	var revealed := MapMemory.revealed_copy(MapMemory.key_for(seed_value, p_client.player_id))
	_warm_task = WorkerThreadPool.add_task(Callable(WorldMapUI, "_render_job").bind(job, seed_value, revealed), false, "GreenLand map prewarm")

## Moves a finished prewarm into the cache (call from the main thread).
static func poll_prewarm() -> void:
	if _warm_task == -1 or not WorkerThreadPool.is_task_completed(_warm_task): return
	WorkerThreadPool.wait_for_task_completion(_warm_task)
	_warm_task = -1
	if _warm_job != null and _warm_job.image != null:
		_cache_job = _warm_job
		_cache_seed = _warm_seed
	_warm_job = null

var _tile_tex: ImageTexture
var _tile: TileJob
var _tile_task := -1
var _tile_job_pending: TileJob
var _tile_dirty := true
var _redraw_timer := 0.0

const MAP_BG := Color("#173D48")
const MIN_ZOOM := 0.0010          # whole canonical world (~130 km) fits the screen
const MAX_ZOOM := 3.5
const OVERVIEW_ZOOM := 0.12       # below this resource dots are hidden
const TAP_SLOP_PX := 14.0
const LONG_PRESS_S := 0.5
const CELL_PX := 7.0
const FOG_DARKEN := 0.55
const SEA_DEEP := Color("#173D48")
const SEA_SHALLOW := Color("#2A6A7C")
const BIOME_COLORS := {
	"meadow": Color("#91A96B"), "pine_forest": Color("#426F48"), "rocky_hills": Color("#8A8C7E"),
	"frost_highlands": Color("#D5E2E4"), "ember_isle": Color("#B5603A"), "shore": Color("#D9C58D"),
	"desert": Color("#C5A66C"), "oasis": Color("#6CBF63"), "wetland": Color("#5C7A45"), "snow_forest": Color("#C9DDE0"),
	"tundra": Color("#9FAE8E"), "volcanic": Color("#4A3A36"), "crystal_wild": Color("#8E86C8"),
}

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color("#101B20")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var outer := VBoxContainer.new()
	outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
	outer.add_theme_constant_override("separation", 6)
	add_child(outer)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	outer.add_child(header)
	var title := Label.new()
	title.text = Localization.tr_key("worldmap.title")
	title.add_theme_font_size_override("font_size", 20)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	coord_label = Label.new()
	header.add_child(coord_label)
	_add_filter(header, "resources", Localization.tr_key("worldmap.f_res"))
	_add_filter(header, "landmarks", Localization.tr_key("worldmap.f_land"))
	_add_filter(header, "pins", Localization.tr_key("worldmap.f_pin"))
	_add_filter(header, "missions", Localization.tr_key("worldmap.f_mis"))
	map_area = MapCanvas.new()
	(map_area as MapCanvas).map_owner = self
	map_area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_area.clip_contents = true
	map_area.mouse_filter = Control.MOUSE_FILTER_STOP
	map_area.resized.connect(func(): _tile_dirty = true)
	outer.add_child(map_area)
	_build_info_panel()
	var hint := Label.new()
	hint.text = Localization.tr_key("worldmap.hint")
	hint.add_theme_font_size_override("font_size", 12)
	hint.modulate = Color(1, 1, 1, 0.6)
	outer.add_child(hint)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 6)
	outer.add_child(footer)
	_footer_button(footer, Localization.tr_key("worldmap.center"), _center_player)
	_footer_button(footer, Localization.tr_key("worldmap.world"), func(): _set_zoom(0.0024))
	_footer_button(footer, Localization.tr_key("worldmap.island"), func(): _set_zoom(0.012))
	_footer_button(footer, Localization.tr_key("worldmap.local"), func(): _set_zoom(0.6))
	_footer_button(footer, "+", func(): _set_zoom(zoom * 1.6))
	_footer_button(footer, "−", func(): _set_zoom(zoom / 1.6))
	_footer_button(footer, Localization.tr_key("worldmap.journal"), func():
		EventBus.ui_panel_requested.emit("codex")
		queue_free())
	_footer_button(footer, Localization.tr_key("worldmap.close"), queue_free)
	set_process(true)

func _footer_button(parent: Control, text: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 40)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(cb)
	parent.add_child(b)

func _add_filter(parent: Control, key: String, caption: String) -> void:
	var cb := CheckButton.new()
	cb.text = caption
	cb.button_pressed = true
	cb.focus_mode = Control.FOCUS_NONE
	cb.toggled.connect(func(value: bool):
		filters[key] = value
		if map_area != null: map_area.queue_redraw()
	)
	parent.add_child(cb)

func _build_info_panel() -> void:
	info_panel = PanelContainer.new()
	info_panel.visible = false
	info_panel.anchor_left = 0.0
	info_panel.anchor_right = 1.0
	info_panel.anchor_top = 1.0
	info_panel.anchor_bottom = 1.0
	info_panel.offset_left = 8.0
	info_panel.offset_right = -8.0
	info_panel.offset_top = -64.0
	info_panel.offset_bottom = -8.0
	map_area.add_child(info_panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	info_panel.add_child(row)
	info_label = Label.new()
	info_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(info_label)
	info_travel = Button.new()
	info_travel.text = Localization.tr_key("worldmap.travel")
	info_travel.pressed.connect(_travel_selected)
	row.add_child(info_travel)
	info_pin = Button.new()
	info_pin.pressed.connect(_toggle_pin_selected)
	row.add_child(info_pin)
	var x := Button.new()
	x.text = "✕"
	x.pressed.connect(func(): _select({}))
	row.add_child(x)

# ---------------------------------------------------------------- state

func bind(p_client: GameClient) -> void:
	client = p_client
	if not client.event_received.is_connected(_on_event):
		client.event_received.connect(_on_event)
	_refresh_state()
	view_center = Vector2(_player_pos.x, _player_pos.z)
	_set_zoom(0.6)
	poll_prewarm()
	if _tile == null and _cache_job != null and _cache_seed == _world_seed and _cache_job.image != null:
		_tile = _cache_job
		_tile_tex = ImageTexture.create_from_image(_cache_job.image)
		_tile_dirty = true

func _refresh_state() -> void:
	if client == null: return
	_world_seed = client.mirror.world_seed
	_mem_key = MapMemory.key_for(_world_seed, client.player_id)
	var p: Dictionary = client.mirror.players.get(client.player_id, {})
	_player_pos = p.get("pos", Vector3.ZERO)
	if coord_label != null: coord_label.text = "X %.0f  Z %.0f" % [_player_pos.x, _player_pos.z]
	if MapMemory.touch(_mem_key, _player_pos): _tile_dirty = true
	if map_area != null: map_area.queue_redraw()

func _set_zoom(value: float, around: Vector2 = Vector2.INF) -> void:
	var old_scale := _scale()
	zoom = clampf(value, MIN_ZOOM, MAX_ZOOM)
	if map_area != null and around != Vector2.INF:
		var off := around - map_area.size * 0.5
		view_center += off * (1.0 / old_scale - 1.0 / _scale())
	_tile_dirty = true
	if map_area != null: map_area.queue_redraw()

func _center_player() -> void:
	_refresh_state()
	view_center = Vector2(_player_pos.x, _player_pos.z)
	_tile_dirty = true
	map_area.queue_redraw()

func _on_event(ev: Dictionary) -> void:
	if str(ev.get("type", "")) in [Ids.EVT_DISCOVERED, Ids.EVT_NODE_DEPLETED, Ids.EVT_NODE_RESPAWNED, Ids.EVT_PLAYER_MOVED, Ids.EVT_PLAYER_STATE, "gl_contract_accepted", "gl_contract_progress", "gl_contract_claimed", "gl_contract_abandoned"]:
		_refresh_state()

func _scale() -> float:
	return 2.0 * zoom                      # screen px per metre

func to_screen(world: Vector2) -> Vector2:
	return map_area.size * 0.5 + (world - view_center) * _scale()

func to_world(screen: Vector2) -> Vector2:
	return view_center + (screen - map_area.size * 0.5) / _scale()

# ---------------------------------------------------------------- terrain tile (worker thread)

func _process(delta: float) -> void:
	_redraw_timer += delta
	if _press_active and not _long_fired and _pointers.size() == 1 and _press_moved < TAP_SLOP_PX:
		_press_time += delta
		if _press_time >= LONG_PRESS_S:
			_long_fired = true
			_on_long_press(_press_start)
	if _tile_task != -1 and WorkerThreadPool.is_task_completed(_tile_task):
		WorkerThreadPool.wait_for_task_completion(_tile_task)
		_tile_task = -1
		var job := _tile_job_pending
		_tile_job_pending = null
		if job != null and job.image != null:
			_tile_tex = ImageTexture.create_from_image(job.image)
			_tile = job
			map_area.queue_redraw()
	if _tile_task == -1 and map_area != null and map_area.size.x > 10.0 and (_tile_dirty or _tile_stale()):
		_start_tile()
	if _redraw_timer > 0.25:
		_redraw_timer = 0.0
		_refresh_state()

func _tile_stale() -> bool:
	if _tile == null: return true
	if not is_equal_approx(_tile.scale, _scale()): return true
	# the visible rectangle left the rendered one
	var half := Vector2(_tile.cols, _tile.rows) * _tile.cell_px * 0.5 / _tile.scale
	var view_half := map_area.size * 0.5 / _scale()
	if _tile.cell_px > CELL_PX + 0.1: return true      # coarse placeholder: replace with the sharp tile
	return absf(view_center.x - _tile.center.x) + view_half.x > half.x or absf(view_center.y - _tile.center.y) + view_half.y > half.y

func _start_tile() -> void:
	_tile_dirty = false
	var job := TileJob.new()
	job.center = view_center
	job.scale = _scale()
	# first picture ever: draw coarse (9x cheaper) so something shows at once; the sharp one follows
	job.cell_px = CELL_PX * 2.0 if _tile == null else CELL_PX
	job.cols = int(ceil(map_area.size.x * 1.5 / CELL_PX))
	job.rows = int(ceil(map_area.size.y * 1.5 / CELL_PX))
	_tile_job_pending = job
	var revealed := MapMemory.revealed_copy(_mem_key)
	_tile_task = WorkerThreadPool.add_task(Callable(self, "_render_tile").bind(job, _world_seed, revealed), false, "GreenLand map")

func _render_tile(job: TileJob, world_seed: int, revealed: Dictionary) -> void:
	_render_job(job, world_seed, revealed)

static func _render_job(job: TileJob, world_seed: int, revealed: Dictionary) -> void:
	var img := Image.create(job.cols, job.rows, false, Image.FORMAT_RGB8)
	var m_per_cell := job.cell_px / job.scale
	var origin := job.center - Vector2(job.cols, job.rows) * 0.5 * m_per_cell
	for gy in job.rows:
		for gx in job.cols:
			var wx := origin.x + (float(gx) + 0.5) * m_per_cell
			var wz := origin.y + (float(gy) + 0.5) * m_per_cell
			var col := _ground_color(world_seed, wx, wz)
			if not revealed.has(MapMemory.cell_of(wx, wz)):
				col = col.darkened(FOG_DARKEN).lerp(Color("#1A2226"), 0.25)
			img.set_pixel(gx, gy, col)
	job.image = img

static func _ground_color(world_seed: int, x: float, z: float) -> Color:
	var h := TerrainSampler.height_at(world_seed, x, z)
	if h <= Rules.WATER_LEVEL:
		return SEA_DEEP.lerp(SEA_SHALLOW, clampf((h + 6.0) / 6.0, 0.0, 1.0)) if h > -6.0 else SEA_DEEP
	var look := TerrainSampler.look_at(world_seed, x, z)
	var base: Color = Color("#66865B")
	if TerrainMeshBuilder.LOOK_COLORS.has(look): base = Color(str(TerrainMeshBuilder.LOOK_COLORS[look]))
	else: base = BIOME_COLORS.get(str(TerrainSampler.biome_at(world_seed, x, z)), Color("#66865B"))
	if h < 0.9: base = base.lerp(Color("#E9D8A6"), 0.6)
	return base.lightened(clampf(h * 0.004, 0.0, 0.25))

# ---------------------------------------------------------------- drawing

func _draw_map() -> void:
	if client == null: return
	var area := Rect2(Vector2.ZERO, map_area.size)
	map_area.draw_rect(area, MAP_BG)
	if _tile_tex != null and _tile != null:
		var size_px := Vector2(_tile.cols, _tile.rows) * _tile.cell_px
		var k := _scale() / _tile.scale             # < or > 1 while a re-render is pending
		var top_left := to_screen(_tile.center) - size_px * 0.5 * k
		map_area.draw_texture_rect(_tile_tex, Rect2(top_left, size_px * k), false)
	_draw_labels(area)
	if bool(filters.get("landmarks", true)):
		_draw_landmarks(area)
		_draw_explored(area)
	if zoom >= OVERVIEW_ZOOM and bool(filters.get("resources", true)): _draw_resources(area)
	_draw_portals(area)
	_draw_world_events(area)
	_draw_residents(area)
	_draw_death_bags(area)
	if bool(filters.get("missions", true)): _draw_contract_sites(area)
	if bool(filters.get("pins", true)): _draw_pins(area)
	_draw_selected()
	_draw_player_marker()
	_draw_scale_bar()

func _draw_labels(area: Rect2) -> void:
	var def := WorldDef.shared()
	var font := ThemeDB.fallback_font
	for isl in def.islands():
		var pt := to_screen(Vector2(float(isl["center"][0]), float(isl["center"][1])))
		if zoom < 0.05 and area.has_point(pt):
			var big := bool(isl.get("primary", false))
			var text := str(isl["display_name"])
			map_area.draw_string(font, pt - Vector2(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20 if big else 13).x * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20 if big else 13, Color.WHITE)
	if zoom >= 0.004 and zoom < 0.3:
		for r in def.regions():
			var pr := to_screen(Vector2(float(r["center"][0]), float(r["center"][1])))
			if area.has_point(pr):
				var theme := str(r["theme"])
				map_area.draw_string(font, pr - Vector2(font.get_string_size(theme, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x * 0.5, 0), theme, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.78))

func landmark_label(lm: Dictionary) -> String:
	var raw := str(lm.get("id", "")).trim_prefix("lm_")
	var key := "landmark." + raw
	var t := Localization.tr_key(key)
	return t if t != key else raw.replace("_", " ").capitalize()

## Explorer's journal markers: every landform cell the player has walked through (peak, mesa, valley, river, crater, terrace) and
## every cave mouth they found, drawn at the feature's centre / mouth. Zoomed out they are small dots, zoomed in they carry the name.
func _draw_explored(area: Rect2) -> void:
	if client == null or zoom < 0.004: return
	var me: Dictionary = client.mirror.players.get(client.player_id, {})
	var explored: Dictionary = me.get("explored", {})
	if explored.is_empty(): return
	var font := ThemeDB.fallback_font
	var colors := {"peak": Color("#C9CED6"), "mesa": Color("#E0A060"), "valley": Color("#5FC27A"), "river": Color("#5AB0F0"), "crater": Color("#C06A50"), "terrace": Color("#D8D060"), "cave": Color("#B58CFF")}
	for key in explored:
		var parts := str(key).split(":")
		var kind := str(explored[key])
		var wp := Vector2.INF
		if parts[0] == "cell" and parts.size() == 3:
			var f := TerrainSampler.landform_cell(_world_seed, int(parts[1]), int(parts[2]))
			if not f.is_empty(): wp = f["center"]
		elif parts[0] == "cave" and parts.size() == 2:
			var sub := parts[1].split("_")          # "cave_<ix>_<iz>" (the key keeps the dungeon id)
			if sub.size() == 3:
				var cd := DungeonSystem.cave_def(int(sub[1]), int(sub[2]), _world_seed)
				if not cd.is_empty(): wp = cd["entrance"]
		if wp == Vector2.INF: continue
		var pl := to_screen(wp)
		if not area.grow(20).has_point(pl): continue
		var col: Color = colors.get(kind, Color.WHITE)
		map_area.draw_circle(pl, 4.5, col)
		map_area.draw_arc(pl, 5.5, 0.0, TAU, 14, Color("#18252B"), 1.5)
		if zoom >= 0.02:
			map_area.draw_string(font, pl + Vector2(8, 4), Localization.tr_key("codex.lf." + kind), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.9))

func _draw_landmarks(area: Rect2) -> void:
	if zoom < 0.006: return
	var font := ThemeDB.fallback_font
	for l in WorldDef.shared().landmarks():
		var kind := str(l["kind"])
		if kind == "beacon": continue                  # portals are drawn separately
		var wp := Vector2(float(l["pos"][0]), float(l["pos"][1]))
		var pl := to_screen(wp)
		if not area.grow(20).has_point(pl): continue
		var seen := MapMemory.is_revealed(_mem_key, wp.x, wp.y)
		var col := Color("#FFD166") if kind in ["settlement", "mine"] else (Color("#EF476F") if kind in ["dungeon", "boss_arena"] else Color("#9AD1D4"))
		if not seen: col.a = 0.55
		var r := 6.0 if kind in ["dungeon", "boss_arena"] else 5.0
		if kind in ["dungeon", "boss_arena"]:
			map_area.draw_colored_polygon(PackedVector2Array([pl + Vector2(0, -r - 2), pl + Vector2(r + 2, 0), pl + Vector2(0, r + 2), pl + Vector2(-r - 2, 0)]), col)
		else:
			map_area.draw_rect(Rect2(pl - Vector2(r, r), Vector2(r * 2, r * 2)), col)
			map_area.draw_rect(Rect2(pl - Vector2(r + 1, r + 1), Vector2(r * 2 + 2, r * 2 + 2)), Color("#18252B"), false, 1.5)
		if zoom >= 0.02:
			map_area.draw_string(font, pl + Vector2(9, 5), landmark_label(l), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 1, 1, 0.95 if seen else 0.55))

## Discovered portals of the player (travel targets) first; world.json portals the player has not found are grey.
func discovered_portals() -> Array:
	var out: Array = []
	if client == null: return out
	var player: Dictionary = client.mirror.players.get(client.player_id, {})
	var points: Dictionary = player.get("beacon_points", {})
	for sid in player.get("beacons", []):
		var p: Variant = points.get(str(sid), null)
		if p == null and client.mirror.structures.has(str(sid)): p = client.mirror.structures[str(sid)].get("pos", Vector3.ZERO)
		if p == null: continue
		var p3: Vector3 = p
		out.append({"id": str(sid), "pos": Vector2(p3.x, p3.z)})
	return out

## Every place a portal stands (world.json island beacons + the starter-island ring), discovered or not.
static func portal_sites() -> Array:
	var out: Array = []
	for l in WorldDef.shared().landmarks():
		if str(l["kind"]) == "beacon" and str(l["id"]) != "lm_world_beacon":
			out.append(Vector2(float(l["pos"][0]), float(l["pos"][1])))
	for xz in BeaconSystem.WORLD_BEACONS: out.append(xz)
	return out

func _draw_portals(area: Rect2) -> void:
	var font := ThemeDB.fallback_font
	var found := discovered_portals()
	var known_positions: Array[Vector2] = []
	for f in found: known_positions.append(f["pos"])
	for wp in portal_sites():
		var ok := false
		for kp in known_positions:
			if kp.distance_to(wp) < 80.0: ok = true
		var pl := to_screen(wp)
		if not area.grow(20).has_point(pl): continue
		_draw_portal_icon(pl, ok)
		if zoom >= 0.012: map_area.draw_string(font, pl + Vector2(11, 5), Localization.tr_key("worldmap.portal") if ok else Localization.tr_key("worldmap.portal_unk"), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.7, 0.95, 1.0) if ok else Color(0.7, 0.7, 0.75))
	for f in found:
		var pf := to_screen(f["pos"])
		if area.grow(20).has_point(pf) and not _near_landmark_beacon(f["pos"]): _draw_portal_icon(pf, true)

func _near_landmark_beacon(p: Vector2) -> bool:
	for site in portal_sites():
		if (site as Vector2).distance_to(p) < 80.0: return true
	return false

func _draw_portal_icon(pt: Vector2, discovered: bool) -> void:
	var col := Color(0.25, 0.85, 1.0) if discovered else Color(0.5, 0.5, 0.58)
	map_area.draw_circle(pt, 7.0, col)
	map_area.draw_arc(pt, 10.0, 0.0, TAU, 20, Color(1, 1, 1, 0.9 if discovered else 0.4), 2.0, true)
	map_area.draw_circle(pt, 2.5, Color("#102028"))

## Active random events (traveling merchant, meteors, flares, raids) near the player: gold star / red skull-ish diamond.
func _draw_death_bags(area: Rect2) -> void:
	var font := ThemeDB.fallback_font
	var bags: Dictionary = client.mirror.flags.get("death_bags", {})
	for bid in bags:
		var bag: Dictionary = bags[bid]
		if str(bag.get("owner", "")) != str(client.player_id): continue
		var pos: Vector3 = bag.get("pos", Vector3.ZERO)
		var pt := to_screen(Vector2(pos.x, pos.z))
		if not area.grow(20).has_point(pt): continue
		var col := Color("#FF8A4C")
		map_area.draw_circle(pt, 10.0, Color(col, 0.30))
		map_area.draw_rect(Rect2(pt - Vector2(5, 5), Vector2(10, 10)), col)
		map_area.draw_line(pt + Vector2(-4, -4), pt + Vector2(4, 4), Color("#1B1B1B"), 2.0)
		map_area.draw_line(pt + Vector2(4, -4), pt + Vector2(-4, 4), Color("#1B1B1B"), 2.0)
		map_area.draw_string(font, pt + Vector2(12, 5), Localization.tr_key("map.death_bag"), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, col)

## Active regional contracts: a violet ring + name at the exact site where the mission is finished.
func _draw_contract_sites(area: Rect2) -> void:
	var me: Dictionary = client.mirror.players.get(client.player_id, {})
	var active: Dictionary = me.get("gl_contracts_active", {})
	var font := ThemeDB.fallback_font
	for cid in active:
		var contract: Dictionary = active[cid]
		if int(contract.get("map_id", me.get("map_id", 1))) != int(me.get("map_id", 1)): continue
		var site: Dictionary = contract.get("site", {})
		if site.is_empty(): continue
		var pt := to_screen(Vector2(float(site.get("x", 0.0)), float(site.get("z", 0.0))))
		if not area.grow(20).has_point(pt): continue
		var col := Color("#C58AFF")
		map_area.draw_circle(pt, 12.0, Color(col, 0.28))
		map_area.draw_arc(pt, 9.0, 0, TAU, 24, Color("#F2D9FF"), 2.0)
		map_area.draw_circle(pt, 4.0, col)
		map_area.draw_string(font, pt + Vector2(14, 5), Localization.tr_key(str(site.get("name_key", cid))), HORIZONTAL_ALIGNMENT_LEFT, 190, 13, Color("#F4E7FF"))

## Colonies (a roof + name) and the AI players living in the world (small dots, name when zoomed in).
func _draw_residents(area: Rect2) -> void:
	var data: Dictionary = client.mirror.flags.get("ai_residents", {})
	if data.is_empty(): return
	var font := ThemeDB.fallback_font
	var fa := Localization.language == "fa"
	for c in data.get("colonies", []):
		var pt := to_screen(Vector2(float(c["x"]), float(c["z"])))
		if not area.grow(20).has_point(pt): continue
		var col := Color("#8FD6A0")
		map_area.draw_circle(pt, 13.0, Color(col, 0.25))
		map_area.draw_colored_polygon(PackedVector2Array([pt + Vector2(-8, 2), pt + Vector2(0, -7), pt + Vector2(8, 2)]), col)
		map_area.draw_rect(Rect2(pt + Vector2(-6, 2), Vector2(12, 6)), Color("#E8F6EA"))
		map_area.draw_string(font, pt + Vector2(14, 5), str(c["name_fa"] if fa else c["name"]), HORIZONTAL_ALIGNMENT_LEFT, 160, 13, Color("#DDF5E1"))
	for a in data.get("agents", []):
		var p := to_screen(Vector2(float(a["x"]), float(a["z"])))
		if not area.grow(10).has_point(p): continue
		var rc := Color("#FFD166") if bool(a.get("resident", false)) else Color("#9AD0FF")
		map_area.draw_circle(p, 4.0, rc)
		if zoom >= OVERVIEW_ZOOM or bool(a.get("resident", false)):
			map_area.draw_string(font, p + Vector2(7, 4), str(a["name"]), HORIZONTAL_ALIGNMENT_LEFT, 120, 11, rc)

func _draw_world_events(area: Rect2) -> void:
	var font := ThemeDB.fallback_font
	var events: Dictionary = client.mirror.flags.get("world_events", {})
	for eid in events:
		var ev: Dictionary = events[eid]
		var pos: Vector3 = ev.get("pos", Vector3.ZERO)
		var pt := to_screen(Vector2(pos.x, pos.z))
		if not area.grow(20).has_point(pt): continue
		var raid := str(ev.get("type", "")) == "night_raid"
		var col := Color("#FF5050") if raid else Color("#FFE066")
		map_area.draw_circle(pt, 11.0, Color(col, 0.28))
		map_area.draw_colored_polygon(PackedVector2Array([pt + Vector2(0, -9), pt + Vector2(3, -3), pt + Vector2(9, 0), pt + Vector2(3, 3), pt + Vector2(0, 9), pt + Vector2(-3, 3), pt + Vector2(-9, 0), pt + Vector2(-3, -3)]), col)
		var label := Localization.tr_key("event." + str(ev.get("type", "")))
		map_area.draw_string(font, pt + Vector2(12, 5), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, col)

func _draw_resources(area: Rect2) -> void:
	for nid in client.mirror.nodes:
		var node: Dictionary = client.mirror.nodes[nid]
		if not bool(node.get("alive", true)): continue
		var kind := str(node.get("type", ""))
		var is_plant := "patch" in kind or "bush" in kind or "plant" in kind or "tree" in kind
		var is_ore := "vein" in kind or "boulder" in kind or "crystal" in kind
		var pos: Vector3 = node.get("pos", Vector3.ZERO)
		var point := to_screen(Vector2(pos.x, pos.z))
		if not area.has_point(point): continue
		var marker_color := Color("#75D69A") if is_plant else (Color("#D9A6FF") if is_ore else Color("#E9D8A6"))
		map_area.draw_circle(point, clampf(4.0 * zoom, 2.0, 7.0), marker_color)

func _draw_pins(area: Rect2) -> void:
	var font := ThemeDB.fallback_font
	var pp := Vector2(_player_pos.x, _player_pos.z)
	for p in MapMemory.pins(_mem_key):
		var pt := to_screen(p)
		var edge := pt
		var inside := area.grow(-14).has_point(pt)
		if not inside:
			# off-screen pin: clamp to the border so it still points the way
			edge = Vector2(clampf(pt.x, 14.0, map_area.size.x - 14.0), clampf(pt.y, 14.0, map_area.size.y - 14.0))
		_draw_pin_icon(edge, inside)
		var dist := pp.distance_to(p)
		map_area.draw_string(font, edge + Vector2(10, 4), _dist_text(dist), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#FFB4B4"))

func _draw_pin_icon(pt: Vector2, full: bool) -> void:
	var col := Color("#FF5C5C")
	map_area.draw_colored_polygon(PackedVector2Array([pt, pt + Vector2(-6, -16), pt + Vector2(6, -16)]), col)
	map_area.draw_circle(pt + Vector2(0, -19), 7.0 if full else 5.0, col)
	map_area.draw_circle(pt + Vector2(0, -19), 2.5, Color.WHITE)

func _draw_selected() -> void:
	if _selected.is_empty(): return
	var pt := to_screen(_selected["pos"])
	map_area.draw_arc(pt, 15.0, 0.0, TAU, 28, Color("#FFFFFF"), 2.5, true)

func _draw_player_marker() -> void:
	var pt := to_screen(Vector2(_player_pos.x, _player_pos.z))
	var yaw := 0.0
	if client != null: yaw = float(client.mirror.players.get(client.player_id, {}).get("yaw", 0.0))
	var f := Vector2(-sin(yaw), -cos(yaw))
	var rgt := Vector2(-f.y, f.x)
	map_area.draw_colored_polygon(PackedVector2Array([pt + f * 13.0, pt - f * 8.0 + rgt * 8.0, pt - f * 3.0, pt - f * 8.0 - rgt * 8.0]), Color("#55C8FF"))
	map_area.draw_polyline(PackedVector2Array([pt + f * 13.0, pt - f * 8.0 + rgt * 8.0, pt - f * 3.0, pt - f * 8.0 - rgt * 8.0, pt + f * 13.0]), Color.WHITE, 2.0, true)
	map_area.draw_string(ThemeDB.fallback_font, Vector2(14, 28), "N ↑", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)

func _draw_scale_bar() -> void:
	# a round-number distance that is 60-140 px wide
	var metres := 1.0
	var candidates := [10.0, 20.0, 50.0, 100.0, 200.0, 500.0, 1000.0, 2000.0, 5000.0, 10000.0, 20000.0, 50000.0]
	for c in candidates:
		metres = c
		if c * _scale() >= 60.0: break
	var w := metres * _scale()
	var y := map_area.size.y - 14.0 - (60.0 if info_panel != null and info_panel.visible else 0.0)
	var x := 16.0
	map_area.draw_line(Vector2(x, y), Vector2(x + w, y), Color.WHITE, 3.0)
	map_area.draw_string(ThemeDB.fallback_font, Vector2(x, y - 6.0), _dist_text(metres), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)

static func _dist_text(m: float) -> String:
	return "%d m" % int(m) if m < 1000.0 else "%.1f km" % (m / 1000.0)

# ---------------------------------------------------------------- input

func _on_map_input(event: InputEvent) -> void:
	if event is InputEventMouse and (event as InputEventMouse).device == InputEvent.DEVICE_ID_EMULATION:
		return                                          # synthesised from a touch we already handle
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed: _set_zoom(zoom * 1.25, mb.position)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed: _set_zoom(zoom / 1.25, mb.position)
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed: _pointer_down(-1, mb.position)
			else: _pointer_up(-1, mb.position)
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _pointers.has(-1): _pointer_move(-1, mm.position)
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed: _pointer_down(st.index, st.position)
		else: _pointer_up(st.index, st.position)
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		_pointer_move(sd.index, sd.position)

func _pointer_down(id: int, pos: Vector2) -> void:
	_pointers[id] = pos
	if _pointers.size() == 1:
		_press_start = pos
		_press_time = 0.0
		_press_moved = 0.0
		_press_active = true
		_long_fired = false
	else:
		_press_active = false
		_pinch_last = _pinch_distance()

func _pointer_move(id: int, pos: Vector2) -> void:
	if not _pointers.has(id): return
	var prev: Vector2 = _pointers[id]
	_pointers[id] = pos
	if _pointers.size() >= 2:
		var d := _pinch_distance()
		if _pinch_last > 8.0 and d > 8.0:
			_set_zoom(zoom * d / _pinch_last, _pinch_mid())
		_pinch_last = d
		return
	_press_moved = maxf(_press_moved, pos.distance_to(_press_start))
	if _press_moved >= TAP_SLOP_PX:
		view_center -= (pos - prev) / _scale()
		_tile_dirty = false                  # re-render happens when the view leaves the tile
		map_area.queue_redraw()

func _pointer_up(id: int, pos: Vector2) -> void:
	var was_single := _pointers.size() == 1
	_pointers.erase(id)
	if was_single and _press_active:
		if not _long_fired and _press_moved < TAP_SLOP_PX and _press_time < LONG_PRESS_S:
			_on_tap(pos)
	if _pointers.size() < 2: _pinch_last = 0.0
	if _pointers.is_empty(): _press_active = false

func _pinch_distance() -> float:
	var pts: Array = _pointers.values()
	return (pts[0] as Vector2).distance_to(pts[1]) if pts.size() >= 2 else 0.0

func _pinch_mid() -> Vector2:
	var pts: Array = _pointers.values()
	return ((pts[0] as Vector2) + (pts[1] as Vector2)) * 0.5

# ---------------------------------------------------------------- selection / pins / travel

## Marker under a screen point: portals, pins, landmarks (in that priority). Empty dictionary if none.
func hit_test(screen: Vector2) -> Dictionary:
	var best: Dictionary = {}
	var best_d := 26.0
	for f in discovered_portals():
		var d := to_screen(f["pos"]).distance_to(screen)
		if d < best_d:
			best_d = d
			best = {"kind": "portal", "pos": f["pos"], "id": f["id"], "label": Localization.tr_key("worldmap.portal")}
	for site in portal_sites():
		var d1 := to_screen(site).distance_to(screen)
		if d1 < best_d:
			best_d = d1
			best = {"kind": "beacon_unknown", "pos": site, "id": "", "label": Localization.tr_key("worldmap.portal_unk")}
	for l in WorldDef.shared().landmarks():
		if str(l["kind"]) == "beacon" or not bool(filters.get("landmarks", true)): continue
		var wp := Vector2(float(l["pos"][0]), float(l["pos"][1]))
		var d2 := to_screen(wp).distance_to(screen)
		if d2 < best_d:
			best_d = d2
			best = {"kind": "landmark", "pos": wp, "id": str(l["id"]), "label": landmark_label(l)}
	for f in discovered_portals():
		var d4 := to_screen(f["pos"]).distance_to(screen)
		if d4 < 26.0 and d4 <= best_d + 0.01:
			best_d = d4
			best = {"kind": "portal", "pos": f["pos"], "id": f["id"], "label": Localization.tr_key("worldmap.portal")}
	for p in MapMemory.pins(_mem_key):
		var d3 := (to_screen(p) + Vector2(0, -12)).distance_to(screen)
		if d3 < best_d and bool(filters.get("pins", true)):
			best_d = d3
			best = {"kind": "pin", "pos": p, "id": "", "label": Localization.tr_key("worldmap.pin")}
	return best

func _on_tap(pos: Vector2) -> void:
	_select(hit_test(pos))

func _on_long_press(pos: Vector2) -> void:
	var hit := hit_test(pos)
	if str(hit.get("kind", "")) == "pin":
		MapMemory.remove_pin_near(_mem_key, hit["pos"], 1.0)
		MapMemory.flush()
		_select({})
	else:
		var wp := to_world(pos)
		if MapMemory.add_pin(_mem_key, wp):
			MapMemory.flush()
			_select({"kind": "pin", "pos": wp, "id": "", "label": Localization.tr_key("worldmap.pin")})
	map_area.queue_redraw()

func _select(sel: Dictionary) -> void:
	_selected = sel
	info_panel.visible = not sel.is_empty()
	if sel.is_empty():
		map_area.queue_redraw()
		return
	var pp := Vector2(_player_pos.x, _player_pos.z)
	var text := "%s  ·  %s" % [str(sel["label"]), _dist_text(pp.distance_to(sel["pos"]))]
	var is_portal := str(sel["kind"]) == "portal"
	if is_portal: text += "  ·  " + Localization.tr_key("worldmap.cost") % travel_cost(pp.distance_to(sel["pos"]))
	info_label.text = text
	info_travel.visible = is_portal
	var is_pin := str(sel["kind"]) == "pin"
	info_pin.text = Localization.tr_key("worldmap.unpin") if is_pin else Localization.tr_key("worldmap.pin")
	map_area.queue_redraw()

func travel_cost(dist: float) -> int:
	var cfg: Dictionary = Game.data.get_def("progression", "beacons") if Game.data != null else {}
	return int(cfg.get("base_cost", 2)) + mini(int(dist / 50.0) * int(cfg.get("cost_per_50m", 1)), int(cfg.get("max_distance_cost", 60)))

func _toggle_pin_selected() -> void:
	if _selected.is_empty(): return
	if str(_selected["kind"]) == "pin":
		MapMemory.remove_pin_near(_mem_key, _selected["pos"], 1.0)
		MapMemory.flush()
		_select({})
	else:
		if MapMemory.add_pin(_mem_key, _selected["pos"]):
			MapMemory.flush()
			_selected["kind"] = "pin"
			_select(_selected)

func _travel_selected() -> void:
	if client == null or str(_selected.get("kind", "")) != "portal": return
	client.send_command({"type": Ids.CMD_BEACON_TRAVEL, "structure_id": str(_selected["id"])})
	queue_free()

func _exit_tree() -> void:
	if _tile_task != -1: WorkerThreadPool.wait_for_task_completion(_tile_task)
	_tile_task = -1
	if _tile != null and _tile.image != null:
		_cache_job = _tile
		_cache_seed = _world_seed
	MapMemory.flush()
	if client != null and client.event_received.is_connected(_on_event):
		client.event_received.disconnect(_on_event)

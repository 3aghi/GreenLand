# STATUS: DONE
# Full-screen exploration map with live resource markers, player position, zoom and pan.
class_name WorldMapUI
extends Control

class MapCanvas extends Control:
	var map_owner: WorldMapUI
	func _draw() -> void:
		if map_owner != null: map_owner._draw_map()
	func _gui_input(event: InputEvent) -> void:
		if map_owner != null: map_owner._on_map_input(event)

var client: GameClient
var map_area: Control
var legend_box: VBoxContainer
var coord_label: Label
var filters := {"resources": true, "plants": true, "ore": true, "landmarks": true}
var zoom := 1.0
var pan := Vector2.ZERO
var dragging := false
var drag_start := Vector2.ZERO
var pan_start := Vector2.ZERO
var _player_pos := Vector3.ZERO
var _world_seed := 1

const MAP_BG := Color("#173D48")
const MIN_ZOOM := 0.0010          # whole canonical world (~130 km) fits the screen
const MAX_ZOOM := 3.5
const OVERVIEW_ZOOM := 0.12       # below this the map switches to island/region overview mode
const BIOME_COLORS := {
	"meadow": Color("#91A96B"), "pine_forest": Color("#426F48"), "rocky_hills": Color("#8A8C7E"),
	"frost_highlands": Color("#D5E2E4"), "ember_isle": Color("#B5603A"), "shore": Color("#D9C58D"),
	"plains": Color("#91A96B"), "forest": Color("#426F48"),
	"rainforest": Color("#285B46"), "mountain": Color("#77796D"),
	"desert": Color("#C5A66C"), "snow": Color("#D5E2E4"),
	"swamp": Color("#536B55"), "beach": Color("#D9C58D")
}

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color("#101B20")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var outer := VBoxContainer.new()
	outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	outer.add_theme_constant_override("separation", 8)
	outer.add_theme_constant_override("margin_left", 14)
	outer.add_theme_constant_override("margin_right", 14)
	outer.add_theme_constant_override("margin_top", 10)
	outer.add_theme_constant_override("margin_bottom", 10)
	add_child(outer)
	var header := HBoxContainer.new()
	outer.add_child(header)
	var title := Label.new()
	title.text = "WORLD MAP  /  نقشه جهان"
	title.add_theme_font_size_override("font_size", 22)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	coord_label = Label.new()
	header.add_child(coord_label)
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(body)
	map_area = MapCanvas.new()
	map_area.map_owner = self
	map_area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_area.clip_contents = true
	body.add_child(map_area)
	var side := PanelContainer.new()
	side.custom_minimum_size = Vector2(185, 0)
	body.add_child(side)
	var side_col := VBoxContainer.new()
	side.add_child(side_col)
	var legend_title := Label.new()
	legend_title.text = "Legend / راهنما"
	legend_title.add_theme_font_size_override("font_size", 18)
	side_col.add_child(legend_title)
	_add_filter(side_col, "resources", "منابع طبیعی")
	_add_filter(side_col, "plants", "گیاهان و غذا")
	_add_filter(side_col, "ore", "سنگ معدن")
	_add_filter(side_col, "landmarks", "مکان‌های مهم")
	var hint := Label.new()
	hint.text = "Drag: حرکت نقشه\nWheel: بزرگ‌نمایی\nنقطه آبی: شما"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	side_col.add_child(hint)
	var footer := HBoxContainer.new()
	outer.add_child(footer)
	var center := Button.new()
	center.text = "مرکز روی بازیکن"
	center.pressed.connect(_center_player)
	footer.add_child(center)
	var world_btn := Button.new()
	world_btn.text = "کل جهان"
	world_btn.pressed.connect(func(): _set_zoom(0.0024))
	footer.add_child(world_btn)
	var island_btn := Button.new()
	island_btn.text = "جزیره"
	island_btn.pressed.connect(func(): _set_zoom(0.012))
	footer.add_child(island_btn)
	var local_btn := Button.new()
	local_btn.text = "محلی"
	local_btn.pressed.connect(func(): _set_zoom(1.0))
	footer.add_child(local_btn)
	var zoom_in := Button.new()
	zoom_in.text = "+"
	zoom_in.pressed.connect(func(): _set_zoom(zoom * 1.6))
	footer.add_child(zoom_in)
	var zoom_out := Button.new()
	zoom_out.text = "−"
	zoom_out.pressed.connect(func(): _set_zoom(zoom / 1.6))
	footer.add_child(zoom_out)
	var close := Button.new()
	close.text = "بستن"
	close.pressed.connect(queue_free)
	footer.add_child(close)
	_refresh_state()

func _add_filter(parent: VBoxContainer, key: String, caption: String) -> void:
	var cb := CheckBox.new()
	cb.text = caption
	cb.button_pressed = true
	cb.toggled.connect(func(value: bool):
		filters[key] = value
		if map_area != null: map_area.queue_redraw()
	)
	parent.add_child(cb)

func bind(p_client: GameClient) -> void:
	client = p_client
	if not client.event_received.is_connected(_on_event):
		client.event_received.connect(_on_event)
	_refresh_state()

func _refresh_state() -> void:
	if client == null: return
	_world_seed = client.mirror.world_seed
	var p: Dictionary = client.mirror.players.get(client.player_id, {})
	_player_pos = p.get("pos", Vector3.ZERO)
	if coord_label != null:
		coord_label.text = "X %.0f   Z %.0f" % [_player_pos.x, _player_pos.z]
	if map_area != null: map_area.queue_redraw()

func _set_zoom(value: float) -> void:
	zoom = clampf(value, MIN_ZOOM, MAX_ZOOM)
	if map_area != null: map_area.queue_redraw()

func _center_player() -> void:
	pan = Vector2.ZERO
	_refresh_state()

func _on_event(ev: Dictionary) -> void:
	if str(ev.get("type", "")) in [Ids.EVT_DISCOVERED, Ids.EVT_NODE_DEPLETED, Ids.EVT_NODE_RESPAWNED, Ids.EVT_PLAYER_MOVED]:
		_refresh_state()

func _map_center() -> Vector2:
	return map_area.size * 0.5 + pan

func _world_to_map(pos: Vector3) -> Vector2:
	var scale := 2.0 * zoom
	return _map_center() + Vector2(pos.x - _player_pos.x, pos.z - _player_pos.z) * scale

func _draw_map() -> void:
	if client == null: return
	var rect := map_area.get_rect()
	map_area.draw_rect(Rect2(Vector2.ZERO, map_area.size), MAP_BG)
	var px_per_m := 2.0 * zoom
	var cell := maxf(34.0 * zoom, 8.0)      # coarse cells when zoomed far out keep sampling cheap
	var center := _map_center()
	var start_x := int(floor((-center.x) / cell)) - 1
	var end_x := int(ceil((map_area.size.x - center.x) / cell)) + 1
	var start_y := int(floor((-center.y) / cell)) - 1
	var end_y := int(ceil((map_area.size.y - center.y) / cell)) + 1
	for gx in range(start_x, end_x):
		for gy in range(start_y, end_y):
			var wx := _player_pos.x + (float(gx) + 0.5) * cell / px_per_m
			var wz := _player_pos.z + (float(gy) + 0.5) * cell / px_per_m
			var sample := Vector2(wx, wz)
			var color := MAP_BG
			if not TerrainSampler.is_water(_world_seed, wx, wz):
				var biome := str(TerrainSampler.biome_at(_world_seed, wx, wz)).to_lower()
				color = BIOME_COLORS.get(biome, Color("#66865B"))
			var r := Rect2(center + Vector2(gx, gy) * cell, Vector2(cell + 1, cell + 1))
			if Rect2(Vector2.ZERO, map_area.size).intersects(r):
				map_area.draw_rect(r, color)
	_draw_world_labels()
	if zoom < OVERVIEW_ZOOM:
		_draw_player_marker()
		return
	# Natural resource nodes from the authoritative world snapshot.
	for nid in client.mirror.nodes:
		var node: Dictionary = client.mirror.nodes[nid]
		if not bool(node.get("alive", true)): continue
		var kind := str(node.get("type", ""))
		var group := "plants" if ("patch" in kind or "bush" in kind or "plant" in kind or "tree" in kind) else ("ore" if ("vein" in kind or "boulder" in kind or "crystal" in kind) else "resources")
		if not bool(filters.get(group, true)): continue
		var pos: Vector3 = node.get("pos", Vector3.ZERO)
		var point := _world_to_map(pos)
		if not Rect2(Vector2.ZERO, map_area.size).has_point(point): continue
		var marker_color := Color("#75D69A") if group == "plants" else (Color("#D9A6FF") if group == "ore" else Color("#E9D8A6"))
		map_area.draw_circle(point, 5.0 * zoom, marker_color)
		map_area.draw_arc(point, 6.5 * zoom, 0, TAU, 16, Color("#18252B"), 1.5)
	_draw_player_marker()

func _draw_world_labels() -> void:
	var def := WorldDef.shared()
	var font := ThemeDB.fallback_font
	var area := Rect2(Vector2.ZERO, map_area.size)
	for isl in def.islands():
		var pt := _world_to_map(Vector3(float(isl["center"][0]), 0.0, float(isl["center"][1])))
		if zoom < 0.05:
			var big := bool(isl.get("primary", false))
			if area.has_point(pt): map_area.draw_string(font, pt - Vector2(40, 0), str(isl["display_name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 20 if big else 13, Color.WHITE)
	if zoom >= 0.004:
		for r in def.regions():
			var pr := _world_to_map(Vector3(float(r["center"][0]), 0.0, float(r["center"][1])))
			if area.has_point(pr) and zoom < 0.3: map_area.draw_string(font, pr - Vector2(36, 0), str(r["theme"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.75))
	if bool(filters.get("landmarks", true)) and zoom >= 0.006:
		for l in def.landmarks():
			var pl := _world_to_map(Vector3(float(l["pos"][0]), 0.0, float(l["pos"][1])))
			if not area.has_point(pl): continue
			var kind := str(l["kind"])
			var col := Color("#FFD166") if kind in ["settlement", "beacon"] else (Color("#EF476F") if kind in ["dungeon", "boss_arena"] else Color("#9AD1D4"))
			map_area.draw_rect(Rect2(pl - Vector2(4, 4), Vector2(8, 8)), col)
			map_area.draw_rect(Rect2(pl - Vector2(5, 5), Vector2(10, 10)), Color("#18252B"), false, 1.5)

func _draw_player_marker() -> void:
	# Player marker and facing direction.
	var player_point := _map_center()
	map_area.draw_circle(player_point, 8.0, Color("#55C8FF"))
	map_area.draw_arc(player_point, 11.0, 0, TAU, 24, Color.WHITE, 2.0)
	map_area.draw_line(player_point, player_point + Vector2(0, -18), Color.WHITE, 2.0)
	# Compass.
	map_area.draw_string(ThemeDB.fallback_font, Vector2(18, 28), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)

func _on_map_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed: _set_zoom(zoom * 1.25)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed: _set_zoom(zoom / 1.25)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			dragging = event.pressed
			drag_start = event.position
			pan_start = pan
		if map_area != null: map_area.queue_redraw()
	elif event is InputEventMouseMotion and dragging:
		pan = pan_start + event.position - drag_start
		map_area.queue_redraw()
	elif event is InputEventScreenTouch:
		dragging = event.pressed
		drag_start = event.position
		pan_start = pan
	elif event is InputEventScreenDrag and dragging:
		pan = pan_start + event.position - drag_start
		map_area.queue_redraw()

func _exit_tree() -> void:
	if client != null and client.event_received.is_connected(_on_event):
		client.event_received.disconnect(_on_event)

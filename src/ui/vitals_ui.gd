# STATUS: DONE
# PHASE: 6
# DEPENDS: net/game_client.gd, ui/ui_icons.gd
# SPEC: Top-right cluster: device FPS (always) + network ping (only when online) and three ring gauges (health, hunger, thirst)
#   with low-value warning colours.
class_name VitalsUI
extends Control

const GAUGE_R := 28.0
const KEYS := ["hp", "food", "water", "stamina"]
const ICONS := ["heart", "drumstick", "drop", "wing"]
const COLORS := [Color(1.0, 0.32, 0.36), Color(1.0, 0.74, 0.28), Color(0.35, 0.78, 1.0), Color(0.45, 1.0, 0.55)]

var client: GameClient
var values := [100.0, 100.0, 100.0, 100.0]
var max_hp := 100.0
var ping_ms := -1.0
var fps := 0
var online := false          # true only over a real network connection (offline play has no ping)
var _timer := 0.0
var _warned_water := false
var _warned_food := false
var canteen := -1            # waterskin charges (-1 = no skin carried / unknown)
var canteen_cap := 0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func bind(p_client: GameClient) -> void:
	client = p_client
	refresh()

func _process(delta: float) -> void:
	_timer += delta
	if _timer >= 0.2:
		_timer = 0.0
		refresh()

func refresh() -> void:
	fps = int(Engine.get_frames_per_second())
	if client == null: return
	var player: Dictionary = client.mirror.players.get(client.player_id, {})
	if player.is_empty(): return
	for i in KEYS.size():
		values[i] = float(player.get(KEYS[i], 100.0))
	max_hp = maxf(1.0, float(player.get("max_hp", 100.0)))
	canteen = int(player.get("canteen", -1))
	canteen_cap = int(player.get("canteen_cap", 0))
	_low_warnings()
	ping_ms = client.net_stats.ping_ms
	online = not (client.transport is LoopbackTransport)
	queue_redraw()

# One-shot toast when thirst/hunger gets low; re-arms once the value recovers.
func _low_warnings() -> void:
	var water: float = values[2]
	var food: float = values[1]
	if water < 25.0 and not _warned_water:
		_warned_water = true
		EventBus.toast_requested.emit("ui.low_water", [])
	elif water > 45.0: _warned_water = false
	if food < 20.0 and not _warned_food:
		_warned_food = true
		EventBus.toast_requested.emit("ui.low_food", [])
	elif food > 40.0: _warned_food = false

func _draw() -> void:
	var font := get_theme_default_font()
	var w := size.x
	var y := 40.0
	var xs := [w - 228.0, w - 168.0, w - 108.0, w - 48.0]
	# FPS of the player's device (always) and, only when connected over a real network, the ping.
	var px := w - 228.0 - GAUGE_R - 36.0
	var fcol := Color(0.45, 1.0, 0.5) if fps >= 50 else (Color(1.0, 0.85, 0.3) if fps >= 30 else Color(1.0, 0.35, 0.3))
	var ftxt := "%d FPS" % fps
	draw_string_outline(font, Vector2(px - 26.0, y + 8.0), ftxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 4, Color(0, 0, 0, 0.9))
	draw_string(font, Vector2(px - 26.0, y + 8.0), ftxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, fcol)
	if online:
		var py := y + 22.0
		var pcol := Color(0.45, 1.0, 0.5) if ping_ms >= 0.0 and ping_ms < 120.0 else (Color(1.0, 0.85, 0.3) if ping_ms >= 0.0 and ping_ms < 220.0 else Color(1.0, 0.35, 0.3))
		for i in 3:
			draw_arc(Vector2(px - 14.0, py + 10.0), 5.0 + float(i) * 4.0, -PI * 0.8, -PI * 0.2, 10, pcol, 2.0, true)
		draw_circle(Vector2(px - 14.0, py + 10.0), 1.8, pcol)
		var txt := ("%dms" % int(ping_ms)) if ping_ms >= 0.0 else "--"
		draw_string_outline(font, Vector2(px - 2.0, py + 14.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color(0, 0, 0, 0.9))
		draw_string(font, Vector2(px - 2.0, py + 14.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, pcol)
	for i in KEYS.size():
		var c := Vector2(xs[i], y)
		var v := clampf(values[i] / (max_hp if i == 0 else 100.0), 0.0, 1.0)
		var col: Color = COLORS[i]
		if v < 0.2: col = Color(1.0, 0.25, 0.2)
		draw_circle(c, GAUGE_R, Color(0.05, 0.07, 0.09, 0.72))
		draw_arc(c, GAUGE_R - 2.0, 0.0, TAU, 32, Color(1, 1, 1, 0.14), 4.0, true)
		draw_arc(c, GAUGE_R - 2.0, -PI * 0.5, -PI * 0.5 + TAU * v, 32, col, 4.5, true)
		UiIcons.draw(self, ICONS[i], c, GAUGE_R * 0.5, col.lightened(0.1))
		if i == 2 and canteen >= 0 and (canteen_cap > 0 or canteen > 0):
			var ctxt := ("%d/%d" % [canteen, canteen_cap]) if canteen_cap > 0 else str(canteen)
			var cpos := Vector2(c.x - 14.0, c.y + GAUGE_R + 14.0)
			draw_string_outline(font, cpos, ctxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color(0, 0, 0, 0.9))
			draw_string(font, cpos, ctxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.6, 0.85, 1.0) if canteen > 0 else Color(1.0, 0.5, 0.4))

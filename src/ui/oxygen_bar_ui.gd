# STATUS: DONE
# PHASE: 6
# DEPENDS: net/game_client.gd, sim/modules/dive_system.gd
# SPEC: Breath bar under the top-right vitals while the local player is diving (same slot as the mount stamina bar: nobody rides and dives
#   at once). Shown while submerged or still refilling; blue -> orange -> red, pulsing "Drowning!" at 0. `read(player)` is pure.
class_name OxygenBarUI
extends Control

const BAR_W := 150.0
const BAR_H := 12.0

var client: GameClient
var shown := false
var frac := 1.0
var submerged := false
var _clock := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false

func bind(p_client: GameClient) -> void:
	client = p_client

static func read(player: Dictionary) -> Dictionary:
	var diving := bool(player.get("diving", false))
	var f := clampf(float(player.get("oxygen", DiveSystem.OXY_MAX)) / DiveSystem.OXY_MAX, 0.0, 1.0)
	var sub := diving and (player.get("pos", Vector3.ZERO) as Vector3).y < DiveSystem.SUBMERGE_Y
	return {"shown": diving and (sub or f < 1.0), "frac": f, "submerged": sub, "drowning": diving and f <= 0.0}

func _process(delta: float) -> void:
	_clock += delta
	if client == null: return
	var st := read(client.mirror.players.get(client.player_id, {}))
	visible = bool(st["shown"])
	shown = bool(st["shown"])
	frac = float(st["frac"])
	submerged = bool(st["submerged"])
	if shown: queue_redraw()

func bar_color() -> Color:
	if frac <= 0.0: return Color(1.0, 0.25, 0.2)
	if frac < 0.3: return Color(1.0, 0.62, 0.2)
	return Color(0.45, 0.8, 1.0)

func _draw() -> void:
	if not shown: return
	var x := size.x - BAR_W - 14.0
	var y := 84.0
	var font := get_theme_default_font()
	draw_rect(Rect2(x - 2, y - 2, BAR_W + 4, BAR_H + 4), Color(0.05, 0.07, 0.09, 0.75))
	draw_rect(Rect2(x, y, BAR_W * frac, BAR_H), bar_color())
	UiIcons.draw(self, "drop", Vector2(x - 14.0, y + BAR_H * 0.5), 8.0, bar_color())
	var low := frac < 0.3 and submerged
	if low:
		var a := 0.65 + 0.35 * sin(_clock * 8.0)
		var txt := Localization.tr_key("ui.drowning" if frac <= 0.0 else "ui.oxygen")
		draw_string_outline(font, Vector2(x, y + BAR_H + 15.0), txt, HORIZONTAL_ALIGNMENT_LEFT, BAR_W, 13, 4, Color(0, 0, 0, 0.9))
		draw_string(font, Vector2(x, y + BAR_H + 15.0), txt, HORIZONTAL_ALIGNMENT_LEFT, BAR_W, 13, Color(1.0, 0.45, 0.35, a))

# STATUS: DONE
# PHASE: 6
# DEPENDS: net/game_client.gd, sim/mount_stamina.gd
# SPEC: Thin stamina bar under the top-right vitals while the local player rides: fills with the mount's stamina (host-authoritative,
#   player.mount_stamina), turns orange when low and shows a pulsing "tired" label when the mount is exhausted (walk only).
#   Hidden when not mounted. `read(player)` is pure so it can be tested.
class_name MountStaminaUI
extends Control

const BAR_W := 150.0
const BAR_H := 12.0

var client: GameClient
var shown := false
var frac := 1.0
var exhausted := false
var _clock := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false

func bind(p_client: GameClient) -> void:
	client = p_client

## {shown, frac 0..1, exhausted} for a player dictionary.
static func read(player: Dictionary) -> Dictionary:
	var riding := not str(player.get("mount_id", "")).is_empty()
	var f := clampf(float(player.get("mount_stamina", MountStamina.MAX)) / MountStamina.MAX, 0.0, 1.0)
	return {"shown": riding, "frac": f, "exhausted": riding and bool(player.get("mount_exhausted", false))}

func _process(delta: float) -> void:
	_clock += delta
	if client == null: return
	var st := read(client.mirror.players.get(client.player_id, {}))
	if bool(st["shown"]) != shown: visible = bool(st["shown"])
	shown = bool(st["shown"])
	frac = float(st["frac"])
	exhausted = bool(st["exhausted"])
	if shown: queue_redraw()

func bar_color() -> Color:
	if exhausted: return Color(1.0, 0.3, 0.2)
	if frac < 0.3: return Color(1.0, 0.62, 0.2)
	return Color(0.45, 0.95, 0.55)

func _draw() -> void:
	if not shown: return
	var x := size.x - BAR_W - 14.0
	var y := 84.0
	var font := get_theme_default_font()
	draw_rect(Rect2(x - 2, y - 2, BAR_W + 4, BAR_H + 4), Color(0.05, 0.07, 0.09, 0.75))
	draw_rect(Rect2(x, y, BAR_W * frac, BAR_H), bar_color())
	UiIcons.draw(self, "horseshoe", Vector2(x - 14.0, y + BAR_H * 0.5), 8.0, bar_color())
	if exhausted:
		var a := 0.65 + 0.35 * sin(_clock * 7.0)
		var txt := Localization.tr_key("ui.mount_tired")
		draw_string_outline(font, Vector2(x, y + BAR_H + 15.0), txt, HORIZONTAL_ALIGNMENT_LEFT, BAR_W, 13, 4, Color(0, 0, 0, 0.9))
		draw_string(font, Vector2(x, y + BAR_H + 15.0), txt, HORIZONTAL_ALIGNMENT_LEFT, BAR_W, 13, Color(1.0, 0.45, 0.35, a))

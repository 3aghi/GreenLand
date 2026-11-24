# STATUS: DONE
# PHASE: 6
# DEPENDS: ui/round_button.gd, net/game_client.gd, sim/systems/vessel_system.gd
# SPEC: Hull bar at the top centre while the local player is aboard a vessel, plus a hammer button (shown once the hull is
#   damaged) that sends CMD_VESSEL_REPAIR. Green -> orange -> red; the bar flashes when the hull was hit in the last few seconds.
#   `read(structure, def)` is pure.
class_name HullUI
extends Control

const BAR_W := 190.0
const BAR_H := 12.0

var client: GameClient
var repair_button: RoundButton
var shown := false
var frac := 1.0
var hp := 0
var max_hp := 0
var _flash := 0.0
var _last_hp := -1
var _timer := 0.0

## {shown, frac, hp, max_hp, damaged} for the vessel the player is aboard.
static func read(player: Dictionary, structures: Dictionary, data: GameData) -> Dictionary:
	var sid := str(player.get("vessel_id", player.get("on_vessel", "")))
	var st: Dictionary = structures.get(sid, {})
	if sid.is_empty() or st.is_empty(): return {"shown": false, "frac": 1.0, "hp": 0, "max_hp": 0, "damaged": false}
	var mx := int(VesselDeck.def_of(data, st).get("hp", 200))
	var h := clampi(int(st.get("hp", mx)), 0, mx)
	return {"shown": true, "frac": float(h) / float(maxi(1, mx)), "hp": h, "max_hp": mx, "damaged": h < mx}

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	repair_button = RoundButton.new()
	repair_button.kind = "hammer"
	repair_button.radius = 22.0
	repair_button.fill = Color(0.3, 0.2, 0.08, 0.75)
	repair_button.ring = Color(1.0, 0.8, 0.4, 0.95)
	UiKit.place(repair_button, Vector2(0.5, 0.0), Vector2(BAR_W * 0.5 + 34.0, 30.0), Vector2.ONE * 44.0)
	repair_button.pressed.connect(_on_repair)
	add_child(repair_button)
	repair_button.visible = false
	visible = false

func bind(p_client: GameClient) -> void:
	client = p_client
	if not client.rejected.is_connected(_on_rejected): client.rejected.connect(_on_rejected)

func _on_repair() -> void:
	if client != null and client.connected: client.send_command({"type": Ids.CMD_VESSEL_REPAIR})

func _on_rejected(_seq: int, error: String) -> void:
	if error == "missing_item" and visible:
		var cost := VesselSystem.repair_cost(max_hp)
		EventBus.toast_requested.emit("ui.hull_repair_needs", [int(cost["plank"]), int(cost["rope"])])

func _process(delta: float) -> void:
	_flash = maxf(0.0, _flash - delta)
	_timer += delta
	if client == null or _timer < 0.1: return
	_timer = 0.0
	var st := read(client.mirror.players.get(client.player_id, {}), client.mirror.structures, Game.data)
	shown = bool(st["shown"])
	visible = shown
	if not shown:
		_last_hp = -1
		return
	frac = float(st["frac"]); hp = int(st["hp"]); max_hp = int(st["max_hp"])
	if _last_hp >= 0 and hp < _last_hp: _flash = 0.8
	_last_hp = hp
	repair_button.visible = bool(st["damaged"])
	queue_redraw()

func bar_color() -> Color:
	if frac < 0.25: return Color(1.0, 0.3, 0.25)
	if frac < 0.55: return Color(1.0, 0.65, 0.2)
	return Color(0.5, 0.85, 0.45)

func _draw() -> void:
	if not shown: return
	var x := size.x * 0.5 - BAR_W * 0.5
	var y := 38.0
	var font := get_theme_default_font()
	draw_rect(Rect2(x - 2, y - 2, BAR_W + 4, BAR_H + 4), Color(0.05, 0.07, 0.09, 0.78))
	draw_rect(Rect2(x, y, BAR_W * frac, BAR_H), bar_color().lightened(0.5 * _flash))
	if _flash > 0.0: draw_rect(Rect2(x - 2, y - 2, BAR_W + 4, BAR_H + 4), Color(1, 0.3, 0.2, _flash), false, 2.0)
	UiIcons.draw(self, "shield", Vector2(x - 14.0, y + BAR_H * 0.5), 8.0, bar_color())
	var txt := "%d / %d" % [hp, max_hp]
	draw_string_outline(font, Vector2(x, y + BAR_H + 14.0), txt, HORIZONTAL_ALIGNMENT_CENTER, BAR_W, 12, 4, Color(0, 0, 0, 0.9))
	draw_string(font, Vector2(x, y + BAR_H + 14.0), txt, HORIZONTAL_ALIGNMENT_CENTER, BAR_W, 12, Color(1, 1, 1, 0.92))

# STATUS: DONE
# PHASE: 6
# DEPENDS: ui/round_button.gd, net/game_client.gd, sim/modules/dive_system.gd
# SPEC: Right-edge dive buttons: a dive / leave-water toggle (visible near water or while diving) and, while diving, "swim up" and
#   "dive down" (hud_action dive_up / dive_down, handled by PlayerController). Host refusals become toasts.
class_name DiveControlsUI
extends Control

const REFUSALS := {"no_water": "ui.dive_no_water", "in_water": "ui.dive_swim_to_shore"}

var client: GameClient
var dive_button: RoundButton
var up_button: RoundButton
var down_button: RoundButton
var _timer := 0.0
var _air := false   # flying an airship: the vertical buttons change altitude instead of dive depth

## Which buttons to show for a player: {dive, vertical, diving}.
static func layout_state(player: Dictionary, water_near: bool) -> Dictionary:
	var diving := bool(player.get("diving", false))
	var busy := not str(player.get("mount_id", "")).is_empty() or not str(player.get("vehicle", "")).is_empty()
	return {"dive": diving or (water_near and not busy), "vertical": diving, "diving": diving}

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dive_button = _make("drop", 30.0, Vector2(-46.0, 196.0))
	dive_button.pressed.connect(_on_dive)
	up_button = _make("swim_up", 24.0, Vector2(-46.0, 260.0))
	up_button.pressed.connect(func(): EventBus.hud_action.emit("air_up" if _air else "dive_up"))
	down_button = _make("swim_down", 24.0, Vector2(-46.0, 316.0))
	down_button.pressed.connect(func(): EventBus.hud_action.emit("air_down" if _air else "dive_down"))
	dive_button.visible = false
	up_button.visible = false
	down_button.visible = false

func _make(kind: String, radius: float, offset: Vector2) -> RoundButton:
	var b := RoundButton.new()
	b.kind = kind
	b.radius = radius
	b.fill = Color(0.05, 0.25, 0.4, 0.7)
	b.ring = Color(0.6, 0.9, 1.0, 0.9)
	UiKit.place(b, Vector2(1.0, 0.0), offset, Vector2.ONE * radius * 2.0)
	add_child(b)
	return b

func bind(p_client: GameClient) -> void:
	client = p_client
	if not client.rejected.is_connected(_on_rejected): client.rejected.connect(_on_rejected)

func _on_dive() -> void:
	if client == null or not client.connected: return
	var me: Dictionary = client.mirror.players.get(client.player_id, {})
	client.send_command({"type": Ids.CMD_DIVE, "on": not bool(me.get("diving", false))})

func _on_rejected(_seq: int, error: String) -> void:
	if REFUSALS.has(error): EventBus.toast_requested.emit(str(REFUSALS[error]), [])

func _process(delta: float) -> void:
	_timer += delta
	if client == null or _timer < 0.2: return
	_timer = 0.0
	var me: Dictionary = client.mirror.players.get(client.player_id, {})
	if me.is_empty(): return
	var pos: Vector3 = me.get("pos", Vector3.ZERO)
	var near := DiveSystem.water_nearby(client.mirror.world_seed, pos.x, pos.z)
	var st := layout_state(me, near)
	var vessel: Dictionary = client.mirror.structures.get(str(me.get("vessel_id", "")), {})
	_air = not vessel.is_empty() and str(VesselDeck.def_of(Game.data, vessel).get("medium", "sea")) == "air"
	if _air: st["vertical"] = true
	dive_button.visible = bool(st["dive"])
	up_button.visible = bool(st["vertical"])
	down_button.visible = bool(st["vertical"])
	dive_button.ring = Color(1.0, 0.8, 0.4, 0.95) if bool(st["diving"]) else Color(0.6, 0.9, 1.0, 0.9)
	dive_button.queue_redraw()

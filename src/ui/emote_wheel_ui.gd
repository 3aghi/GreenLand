# STATUS: DONE
# PHASE: 9
# DEPENDS: client/humanoid_moves.gd, client/owner_heroes.gd, ui/ui_kit.gd
# SPEC: Radial emote wheel opened by the balloon button. Items: wave, cheer, dance, the hero's own emote (flex / curtsy),
#   sit down (stays until you move), stand up and photo mode. Choosing emits EventBus.hud_action("emote:<name>") (the
#   PlayerController plays it) or "photo" (HudUI opens PhotoModeUI). Tapping outside the wheel closes it.
class_name EmoteWheelUI
extends Control

signal chosen(id: String)

const RADIUS := 128.0

const LABELS := {
	"wave": "سلام", "cheer": "تشویق", "dance": "رقص", "flex": "عضله", "curtsy": "تعظیم",
	"sit": "نشستن", "sleep": "خواب", "eat": "غذا", "handshake": "دست دادن", "stand": "ایستادن", "photo": "عکس",
}

## Items in wheel order for the given hero id ("" = custom character).
static func items_for(hero_id: String) -> Array:
	var out: Array = HumanoidMoves.EMOTES.duplicate()
	var own := str(OwnerHeroes.get_def(hero_id).get("emote", ""))
	if own != "": out.append(own)
	out.append_array(["handshake", "eat", "sit", "sleep", "stand", "photo"])
	return out

## Centre offsets of `n` entries spread on a circle starting at the top, clockwise.
static func slot_offsets(n: int, radius: float) -> Array:
	var out := []
	for i in n:
		var a := -PI * 0.5 + TAU * float(i) / float(maxi(n, 1))
		out.append(Vector2(cos(a), sin(a)) * radius)
	return out

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false

func open(hero_id: String) -> void:
	for c in get_children(): c.queue_free()
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.35)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var items := items_for(hero_id)
	var offs := slot_offsets(items.size(), RADIUS)
	for i in items.size():
		var id := str(items[i])
		var b := Button.new()
		b.text = str(LABELS.get(id, id))
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 17)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.10, 0.36, 0.44, 0.92) if id != "photo" else Color(0.45, 0.30, 0.10, 0.92)
		sb.set_corner_radius_all(40)
		sb.border_color = Color(0.8, 0.95, 1.0, 0.8)
		sb.set_border_width_all(2)
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("hover", sb)
		b.add_theme_stylebox_override("pressed", sb)
		UiKit.place(b, Vector2(0.5, 0.5), Vector2(offs[i]), Vector2(84.0, 84.0))
		b.pressed.connect(_pick.bind(id))
		add_child(b)
	visible = true

func _pick(id: String) -> void:
	visible = false
	chosen.emit(id)

func _gui_input(event: InputEvent) -> void:
	var tap := event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed
	var click := event is InputEventMouseButton and (event as InputEventMouseButton).pressed
	if visible and (tap or click): visible = false

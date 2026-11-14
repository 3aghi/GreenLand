# STATUS: DONE
# PHASE: 6
# DEPENDS:
# SPEC: Shared HUD helpers: palette, anchor-safe placement, global "HUD blocked by a panel" flag and
#   multi-touch finger ownership. Everything in the HUD is positioned with UiKit.place() because
#   Control.position is NOT relative to the anchor (the old code put controls off-screen).
# API:
#   static func place(c: Control, anchor: Vector2, offset: Vector2, size: Vector2) -> void
#       anchor in 0..1 of the parent rect; offset = distance of the control CENTRE from that anchor point (px).
#   static var blocked: bool        # true while a modal panel is open; HUD buttons and the joystick ignore touches
#   static func claim(index: int, owner: Object) -> bool / release(index) / owner_of(index)
class_name UiKit
extends RefCounted

const TEAL := Color(0.10, 0.42, 0.42, 0.78)
const TEAL_DARK := Color(0.06, 0.26, 0.28, 0.80)
const TEAL_RING := Color(0.55, 0.92, 0.86, 0.95)
const GREEN_ACTION := Color(0.10, 0.30, 0.16, 0.80)
const GREEN_RING := Color(0.62, 0.95, 0.55, 0.90)
const GREY_GLASS := Color(0.12, 0.14, 0.17, 0.45)
const WHITE_SOFT := Color(0.96, 0.98, 1.0, 0.95)
const GOLD := Color(1.0, 0.82, 0.30, 1.0)

static var blocked := false
static var _claims: Dictionary = {}

static func place(c: Control, anchor: Vector2, offset: Vector2, size: Vector2) -> void:
	c.anchor_left = anchor.x
	c.anchor_right = anchor.x
	c.anchor_top = anchor.y
	c.anchor_bottom = anchor.y
	c.offset_left = offset.x - size.x * 0.5
	c.offset_right = offset.x + size.x * 0.5
	c.offset_top = offset.y - size.y * 0.5
	c.offset_bottom = offset.y + size.y * 0.5

static func claim(index: int, owner: Object) -> bool:
	if _claims.has(index) and is_instance_valid(_claims[index]):
		return false
	_claims[index] = owner
	return true

static func release(index: int, owner: Object) -> void:
	if _claims.get(index) == owner:
		_claims.erase(index)

static func owner_of(index: int) -> Object:
	var o: Object = _claims.get(index)
	return o if is_instance_valid(o) else null

static func reset() -> void:
	_claims.clear()
	blocked = false

static func make_label(text: String, font_size: int = 16, color: Color = Color.WHITE, outline: int = 4) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", outline)
	return l

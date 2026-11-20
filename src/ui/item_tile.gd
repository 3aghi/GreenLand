# STATUS: DONE
# PHASE: 6
# DEPENDS: ui/ui_icons.gd, ui/rarity_style.gd, client/placeholder_factory.gd
# SPEC: Reusable touch tile: rounded coloured square with a vector icon, optional count badge and the
#   NAME written under the icon. Used by every panel so items/options are always icon + name.
# API: ItemTile.make(kind, name, tint, border) ; ItemTile.for_item(data, item_id, count) ; signal pressed
class_name ItemTile
extends Control

signal pressed
const TAP_SLOP := 14.0

var kind := ""
var caption := ""
var badge := ""
var tint := Color(0.9, 0.9, 0.9)
var border := Color(0.6, 0.6, 0.7)
var fill := Color(0.08, 0.1, 0.14, 0.92)
var selected := false
var dimmed := false
var glyph := ""   # optional text glyph used instead of a vector icon

static func make(p_kind: String, p_name: String, p_tint: Color = Color(0.9, 0.9, 0.9), p_border: Color = Color(0.6, 0.6, 0.7), p_badge: String = "") -> ItemTile:
	var t := ItemTile.new()
	t.kind = p_kind
	t.caption = p_name
	t.tint = p_tint
	t.border = p_border
	t.badge = p_badge
	return t

static func for_item(data: GameData, item_id: String, count: int = 0) -> ItemTile:
	var def := data.get_def("items", item_id) if data != null else {}
	var t := ItemTile.new()
	t.kind = ItemIcons.kind_for(item_id, str(def.get("category", "material")))
	t.caption = Localization.tr_key(str(def.get("name_key", item_id)))
	t.tint = PlaceholderFactory.color_for(item_id, 0.35, 1.0).lightened(0.25)
	t.border = RarityStyle.color_of(data, str(def.get("rarity", "common")))
	t.fill = t.border.darkened(0.75)
	t.fill.a = 0.92
	t.badge = str(count) if count > 1 else ""
	return t

func _init() -> void:
	custom_minimum_size = Vector2(92, 98)
	mouse_filter = Control.MOUSE_FILTER_STOP
	size_flags_horizontal = Control.SIZE_EXPAND_FILL

var _press_pos := Vector2.ZERO
var _press_open := false
var _last_emit_ms := -1000

func _gui_input(event: InputEvent) -> void:
	# Tap = press and release close together. The press is NOT consumed, so a drag bubbles up to the
	# parent ScrollContainer and scrolls the list (touch drag scrolling).
	var is_press := false
	var is_release := false
	var pos := Vector2.ZERO
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		is_press = event.pressed
		is_release = not event.pressed
		pos = event.position
	elif event is InputEventScreenTouch:
		is_press = event.pressed
		is_release = not event.pressed
		pos = event.position
	if is_press:
		_press_pos = pos
		_press_open = true
	elif is_release and _press_open:
		_press_open = false
		if pos.distance_to(_press_pos) <= TAP_SLOP and Time.get_ticks_msec() - _last_emit_ms > 120:
			_last_emit_ms = Time.get_ticks_msec()
			pressed.emit()
			accept_event()

func _draw() -> void:
	var r := Rect2(Vector2(2, 2), size - Vector2(4, 4))
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = border.lightened(0.3) if selected else border
	sb.set_border_width_all(4 if selected else 2)
	sb.set_corner_radius_all(14)
	draw_style_box(sb, r)
	var a := 0.4 if dimmed else 1.0
	var icon_centre := Vector2(size.x * 0.5, size.y * 0.40)
	var half := minf(size.x, size.y) * 0.24
	if not glyph.is_empty():
		var f := ThemeDB.fallback_font
		draw_string(f, Vector2(0, icon_centre.y + half * 0.5), glyph, HORIZONTAL_ALIGNMENT_CENTER, size.x, int(half * 1.9), Color(tint, a))
	elif not kind.is_empty():
		UiIcons.draw(self, kind, icon_centre, half, Color(tint, a))
	if not caption.is_empty():
		var font := ThemeDB.fallback_font
		draw_string(font, Vector2(4, size.y - 9), caption, HORIZONTAL_ALIGNMENT_CENTER, size.x - 8, 12, Color(1, 1, 1, a))
	if not badge.is_empty():
		var bf := ThemeDB.fallback_font
		var w := maxf(22.0, 9.0 * badge.length() + 8.0)
		var br := Rect2(size.x - w - 4, 4, w, 20)
		var bs := StyleBoxFlat.new()
		bs.bg_color = Color(0, 0, 0, 0.75)
		bs.set_corner_radius_all(10)
		draw_style_box(bs, br)
		draw_string(bf, Vector2(br.position.x, br.position.y + 15), badge, HORIZONTAL_ALIGNMENT_CENTER, w, 13, Color(1, 0.95, 0.6))

func set_selected(v: bool) -> void:
	selected = v
	queue_redraw()

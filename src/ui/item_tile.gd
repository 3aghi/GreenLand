# STATUS: DONE
# PHASE: 6
# DEPENDS: ui/ui_icons.gd, ui/rarity_style.gd, client/placeholder_factory.gd
# SPEC: Reusable touch tile: rounded coloured square with a vector icon, optional count badge and the
#   NAME written under the icon. Used by every panel so items/options are always icon + name.
# API: ItemTile.make(kind, name, tint, border) ; ItemTile.for_item(data, item_id, count) ; signal pressed
class_name ItemTile
extends Control

signal pressed

var kind := ""
var caption := ""
var badge := ""
var tint := Color(0.9, 0.9, 0.9)
var border := Color(0.6, 0.6, 0.7)
var fill := Color(0.08, 0.1, 0.14, 0.92)
var selected := false
var dimmed := false
var glyph := ""   # optional text glyph used instead of a vector icon
var equipped := false
var locked := false
var cooldown := 0.0
var cooldown_max := 1.0
var durability := -1.0
var _hovered := false
var _pulse_clock := 0.0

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
	t.kind = UiIcons.item_icon(item_id, str(def.get("category", "material")))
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
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)

func set_equipped(value: bool) -> void:
	equipped = value
	queue_redraw()

func set_locked(value: bool) -> void:
	locked = value
	queue_redraw()

## Remaining cooldown in seconds. A radial sweep is drawn over the icon while active.
func set_cooldown(remaining: float, total: float = 1.0) -> void:
	cooldown_max = maxf(total, 0.01)
	cooldown = clampf(remaining, 0.0, cooldown_max)
	queue_redraw()

## Normalised durability (0..1); negative hides the durability strip.
func set_durability(value: float) -> void:
	durability = clampf(value, -1.0, 1.0)
	queue_redraw()

func _on_mouse_entered() -> void:
	_hovered = true
	queue_redraw()

func _on_mouse_exited() -> void:
	_hovered = false
	queue_redraw()

func _process(delta: float) -> void:
	if cooldown > 0.0:
		cooldown = maxf(0.0, cooldown - delta)
		queue_redraw()
	if _hovered:
		_pulse_clock += delta
		queue_redraw()

func _gui_input(event: InputEvent) -> void:
	var tap := false
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT: tap = true
	elif event is InputEventScreenTouch and event.pressed: tap = true
	if tap:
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
	var a := 0.4 if dimmed or locked else 1.0
	if _hovered:
		var hover_glow := 0.08 + absf(sin(_pulse_clock * 4.0)) * 0.08
		draw_rect(Rect2(Vector2(5, 5), size - Vector2(10, 10)), Color(tint.r, tint.g, tint.b, hover_glow), true)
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
	if durability >= 0.0:
		var bar := Rect2(8, size.y - 5, size.x - 16, 3)
		draw_rect(bar, Color(0.05, 0.06, 0.08, 0.9), true)
		var durability_color := Color("#77D88A") if durability > 0.55 else (Color("#E9C46A") if durability > 0.25 else Color("#E77A70"))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * durability, bar.size.y)), durability_color, true)
	if cooldown > 0.0:
		var progress := clampf(cooldown / cooldown_max, 0.0, 1.0)
		draw_arc(icon_centre, half * 1.22, -PI * 0.5, -PI * 0.5 + TAU * progress, 32, Color(0.06, 0.08, 0.1, 0.85), maxf(2.0, half * 0.13), true)
	if equipped:
		draw_circle(Vector2(size.x - 13, 14), 8, Color("#F4D36D"))
		UiIcons.draw(self, "star", Vector2(size.x - 13, 14), 5, Color("#473716"))
	if locked:
		draw_rect(Rect2(Vector2(3, 3), size - Vector2(6, 6)), Color(0.02, 0.03, 0.05, 0.48), true)
		UiIcons.draw(self, "lock", icon_centre, half * 0.75, Color("#D8E0E8"))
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

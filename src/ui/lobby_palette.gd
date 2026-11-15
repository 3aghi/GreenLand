# STATUS: DONE
# PHASE: 9
# DEPENDS: ui/ui_theme_builder.gd
# SPEC: Colours and Theme for the pre-game lobby and loading screens, matched to the owner's sunrise sky-island artwork
#   (azure sky, warm gold sun, glowing cyan crystals, lilac flowers). Pure data + a Theme factory; no autoloads.
class_name LobbyPalette
extends RefCounted

const DEEP := Color("#0b2547")        # night-blue glass behind text
const SKY := Color("#58a6f0")
const TEAL := Color("#1f8fb0")
const CRYSTAL := Color("#6fe0ff")
const GOLD := Color("#f4c76c")
const GOLD_DEEP := Color("#c9902f")
const CREAM := Color("#fff4d6")
const LILAC := Color("#b48cf0")
const LEAF := Color("#62b857")

static func glass(alpha: float = 0.62, border: Color = GOLD, radius: int = 16) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(DEEP.r, DEEP.g, DEEP.b, alpha)
	s.border_color = Color(border.r, border.g, border.b, 0.85)
	s.set_border_width_all(2)
	s.set_corner_radius_all(radius)
	s.shadow_color = Color(0.02, 0.08, 0.2, 0.45)
	s.shadow_size = 8
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	return s

static func button_box(fill: Color, border: Color, radius: int = 16) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = border
	s.set_border_width_all(2)
	s.set_corner_radius_all(radius)
	s.shadow_color = Color(border.r, border.g, border.b, 0.28)
	s.shadow_size = 7
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s

## Relative luminance contrast ratio between two colours (WCAG formula) - used by the tests to keep text readable.
static func contrast(a: Color, b: Color) -> float:
	var la := _lum(a)
	var lb := _lum(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)

static func _lum(c: Color) -> float:
	var ch := [c.r, c.g, c.b]
	for i in 3:
		var v: float = ch[i]
		ch[i] = v / 12.92 if v <= 0.03928 else pow((v + 0.055) / 1.055, 2.4)
	return 0.2126 * ch[0] + 0.7152 * ch[1] + 0.0722 * ch[2]

static func build_theme() -> Theme:
	var theme := UIThemeBuilder.build()   # keeps the Persian-capable font and sizes
	var fill := Color(0.09, 0.27, 0.5, 0.72)
	for type_name in ["Button", "OptionButton"]:
		theme.set_stylebox("normal", type_name, button_box(fill, Color(CRYSTAL.r, CRYSTAL.g, CRYSTAL.b, 0.85)))
		theme.set_stylebox("hover", type_name, button_box(Color(0.14, 0.4, 0.68, 0.85), GOLD))
		theme.set_stylebox("pressed", type_name, button_box(Color(0.05, 0.17, 0.34, 0.9), GOLD_DEEP))
		theme.set_stylebox("disabled", type_name, button_box(Color(0.1, 0.16, 0.25, 0.5), Color(0.45, 0.55, 0.65, 0.5)))
		theme.set_stylebox("focus", type_name, StyleBoxEmpty.new())
		theme.set_color("font_color", type_name, CREAM)
		theme.set_color("font_hover_color", type_name, Color.WHITE)
		theme.set_color("font_pressed_color", type_name, GOLD)
		theme.set_color("font_disabled_color", type_name, Color(0.62, 0.7, 0.78))
		theme.set_color("font_outline_color", type_name, Color(0.02, 0.08, 0.18, 0.9))
		theme.set_constant("outline_size", type_name, 3)
	# the big call-to-action: warm gold like the sun in the artwork
	theme.set_type_variation("PrimaryButton", "Button")
	theme.set_stylebox("normal", "PrimaryButton", button_box(Color("#e9ae4a"), Color("#fff0b8"), 20))
	theme.set_stylebox("hover", "PrimaryButton", button_box(Color("#f6c765"), Color.WHITE, 20))
	theme.set_stylebox("pressed", "PrimaryButton", button_box(Color("#c98f2e"), Color("#fff0b8"), 20))
	theme.set_color("font_color", "PrimaryButton", Color("#3a2204"))
	theme.set_color("font_hover_color", "PrimaryButton", Color("#2a1802"))
	theme.set_color("font_pressed_color", "PrimaryButton", Color("#fff4d6"))
	theme.set_color("font_outline_color", "PrimaryButton", Color(1, 0.93, 0.7, 0.55))
	theme.set_constant("outline_size", "PrimaryButton", 2)
	# round arrow buttons for the hero carousel
	theme.set_type_variation("OrbButton", "Button")
	theme.set_stylebox("normal", "OrbButton", button_box(Color(0.1, 0.3, 0.55, 0.8), CRYSTAL, 40))
	theme.set_stylebox("hover", "OrbButton", button_box(Color(0.16, 0.45, 0.75, 0.9), GOLD, 40))
	theme.set_stylebox("pressed", "OrbButton", button_box(Color(0.05, 0.18, 0.36, 0.95), GOLD_DEEP, 40))
	for type_name in ["Panel", "PanelContainer"]:
		theme.set_stylebox("panel", type_name, glass())
	theme.set_color("font_color", "Label", CREAM)
	theme.set_color("font_outline_color", "Label", Color(0.02, 0.08, 0.18, 0.85))
	theme.set_constant("outline_size", "Label", 3)
	var edit := button_box(Color(0.03, 0.1, 0.22, 0.75), Color(SKY.r, SKY.g, SKY.b, 0.8), 12)
	theme.set_stylebox("normal", "LineEdit", edit)
	theme.set_stylebox("focus", "LineEdit", button_box(Color(0.04, 0.13, 0.27, 0.85), GOLD, 12))
	theme.set_color("font_color", "LineEdit", Color.WHITE)
	theme.set_color("font_placeholder_color", "LineEdit", Color(0.7, 0.8, 0.9, 0.6))
	theme.set_color("caret_color", "LineEdit", GOLD)
	# progress bar (loading screen)
	var bar_bg := button_box(Color(0.03, 0.1, 0.22, 0.8), Color(CRYSTAL.r, CRYSTAL.g, CRYSTAL.b, 0.7), 14)
	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = GOLD
	bar_fill.set_corner_radius_all(12)
	bar_fill.shadow_color = Color(GOLD.r, GOLD.g, GOLD.b, 0.5)
	bar_fill.shadow_size = 8
	theme.set_stylebox("background", "ProgressBar", bar_bg)
	theme.set_stylebox("fill", "ProgressBar", bar_fill)
	theme.set_color("font_color", "ProgressBar", Color("#3a2204"))
	return theme

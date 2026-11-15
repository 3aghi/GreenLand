# STATUS: QUILL EXPANSION
# SPEC: Compact emote/action wheel backed by the shared vector icon library.
# Actions are presentation-only and routed through the existing HUD action signal.
class_name EmoteWheelUI
extends Control

const ACTIONS := [
	["wave", "Wave"], ["cheer", "Cheer"], ["dance", "Dance"],
	["salute", "Salute"], ["sit", "Sit"], ["sleep", "Sleep"],
	["dodge", "Dodge"], ["block", "Guard"], ["parry", "Parry"],
	["eat", "Eat"], ["drink", "Drink"], ["fish", "Fish"],
	["craft", "Craft"], ["pet", "Pet"], ["interact", "Interact"],
	["clap", "Clap"], ["laugh", "Laugh"], ["pray", "Pray"], ["kneel", "Kneel"],
]

var _closed := false

static func open(parent: Control) -> EmoteWheelUI:
	var wheel := EmoteWheelUI.new()
	parent.add_child(wheel)
	wheel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return wheel

func _ready() -> void:
	name = "EmoteWheel"
	mouse_filter = Control.MOUSE_FILTER_STOP
	UiKit.blocked = true
	_build()

func _build() -> void:
	var shade := ColorRect.new()
	shade.name = "DimBackground"
	shade.color = Color(0.015, 0.025, 0.045, 0.78)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(shade)
	var panel := PanelContainer.new()
	panel.name = "EmotePanel"
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -174
	panel.offset_right = 174
	panel.offset_top = -276
	panel.offset_bottom = 276
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.055, 0.075, 0.095, 0.98)
	style.border_color = UiKit.TEAL_RING
	style.set_border_width_all(2)
	style.set_corner_radius_all(18)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	panel.add_child(column)
	var heading := Label.new()
	heading.text = "EMOTES & ACTIONS"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 18)
	heading.add_theme_color_override("font_color", UiKit.WHITE_SOFT)
	column.add_child(heading)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	column.add_child(grid)
	for entry in ACTIONS:
		var action_id := str(entry[0])
		var caption := str(entry[1])
		var tile := ItemTile.make(UiIcons.action_icon(action_id), caption, Color("#D9E8EF"), UiKit.TEAL_RING)
		tile.custom_minimum_size = Vector2(100, 60)
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.pressed.connect(_select.bind(action_id))
		grid.add_child(tile)
	var close := Button.new()
	close.text = "CLOSE"
	close.custom_minimum_size = Vector2(0, 42)
	close.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	close.pressed.connect(close_wheel)
	column.add_child(close)

func _select(action_id: String) -> void:
	if _closed: return
	EventBus.hud_action.emit(action_id)
	close_wheel()

func close_wheel() -> void:
	if _closed: return
	_closed = true
	queue_free()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		close_wheel()
		get_viewport().set_input_as_handled()

func _exit_tree() -> void:
	UiKit.blocked = false

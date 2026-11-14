# STATUS: DONE
# PHASE: 6
# DEPENDS: ui/item_tile.gd
# SPEC: Small helpers shared by the icon panels: a titled column with scrollable tile grid and a close row.
class_name PanelKit
extends RefCounted

## Builds [column, grid]: title, optional header row slot, scroll+grid. Caller adds footer to column.
static func scaffold(root: Control, title: String, columns: int) -> Array:
	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.add_theme_constant_override("separation", 6)
	root.add_child(column)
	var head := Label.new()
	head.text = title
	head.add_theme_font_size_override("font_size", 22)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(head)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = columns
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	scroll.add_child(grid)
	return [column, grid]

static func close_button(root: Control) -> Button:
	var close := Button.new()
	close.text = Localization.tr_key("ui.close")
	close.custom_minimum_size = Vector2(0, 44)
	close.pressed.connect(root.queue_free)
	return close

static func clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()

static func action_button(text: String, cb: Callable, enabled: bool = true) -> Button:
	var b := Button.new()
	b.text = text
	b.disabled = not enabled
	b.custom_minimum_size = Vector2(0, 44)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(cb)
	return b

static func item_name(data: GameData, item_id: String) -> String:
	return Localization.tr_key(str(data.get_def("items", item_id).get("name_key", item_id)))

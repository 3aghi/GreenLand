extends Control
## Contact sheet of every item icon. xvfb-run -a godot --path . res://tools/shot/icon_sheet.tscn -- out.png [page 0..N]
const COLS := 16
const CELL := 72
var _ids: Array = []
var _items: Dictionary = {}
var _out := "user://icons.png"
var _page := 0
var _frames := 0
const PER_PAGE := 16 * 8

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: _out = a[0]
	if a.size() > 1: _page = int(a[1])
	var data := GameData.new()
	data.load_all()
	_items = (data.tables["items"] as Dictionary)
	_ids = _items.keys()
	_ids.sort()
	_ids = _ids.slice(_page * PER_PAGE, (_page + 1) * PER_PAGE)
	get_window().size = Vector2i(COLS * CELL, 8 * (CELL + 14))

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.16, 0.17, 0.2))
	var f := ThemeDB.fallback_font
	for i in _ids.size():
		var id := str(_ids[i])
		var p := Vector2((i % COLS) * CELL, (i / COLS) * (CELL + 14))
		draw_rect(Rect2(p + Vector2(3, 3), Vector2(CELL - 6, CELL - 6)), Color(0.08, 0.09, 0.11), true)
		UiIcons.draw(self, ItemIcons.kind_for(id, str((_items[id] as Dictionary).get("category", "material"))), p + Vector2(CELL, CELL) * 0.5, CELL * 0.3, Color.WHITE)
		draw_string(f, p + Vector2(2, CELL + 8), id.substr(0, 12), HORIZONTAL_ALIGNMENT_LEFT, CELL - 2, 9, Color(1, 1, 1, 0.85))

func _process(_d: float) -> void:
	queue_redraw()
	_frames += 1
	if _frames == 4:
		get_viewport().get_texture().get_image().save_png(_out)
		get_tree().quit()

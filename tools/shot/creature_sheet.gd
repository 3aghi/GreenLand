# STATUS: DONE
# PHASE: 9
# DEPENDS: ui/creature_icons.gd
# SPEC: Contact sheet of every creature icon. xvfb-run -a godot --path . res://tools/shot/creature_sheet.tscn -- out.png
extends Control

var ids: Array = []

func _ready() -> void:
	var data := GameData.new(); data.load_all()
	ids = data.table("creatures").keys()
	get_window().size = Vector2i(1200, 700)
	await get_tree().create_timer(0.5).timeout
	var out := "/tmp/creature_sheet.png"
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: out = args[0]
	get_viewport().get_texture().get_image().save_png(out)
	get_tree().quit()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, Vector2(1200, 700)), Color(0.12, 0.16, 0.2))
	var f := ThemeDB.fallback_font
	for i in ids.size():
		var c := Vector2(70 + (i % 12) * 98, 60 + (i / 12) * 120)
		draw_rect(Rect2(c - Vector2(44, 44), Vector2(88, 88)), Color(0.25, 0.32, 0.38))
		CreatureIcons.draw(self, str(ids[i]), c, 36.0)
		draw_string(f, c + Vector2(-44, 58), str(ids[i]).left(13), HORIZONTAL_ALIGNMENT_LEFT, 90, 11)

extends Control
## Debug render of the emote wheel. xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1280x720 res://tools/shot/wheel_shot.tscn -- out.png [hero]
var _f := 0
var _out := "user://wheel.png"
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: _out = a[0]
	var bg := ColorRect.new(); bg.color = Color(0.35, 0.5, 0.35); bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(bg)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var w := EmoteWheelUI.new(); add_child(w)
	w.open(a[1] if a.size() > 1 else "kuro")
func _process(_d: float) -> void:
	_f += 1
	if _f == 5:
		get_viewport().get_texture().get_image().save_png(_out); get_tree().quit()

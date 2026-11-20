# STATUS: DONE
# PHASE: 6
# DEPENDS: ui/item_tile.gd, ui/build_menu_ui.gd
# SPEC: A tap emits pressed; a drag (moved beyond the slop) does not, and the press is not consumed.
extends RefCounted

func run(t: TestCtx) -> void:
	var tile := ItemTile.make("hammer", "x", Color.WHITE, Color.WHITE)
	var hits := [0]
	tile.pressed.connect(func(): hits[0] += 1)
	var press := InputEventScreenTouch.new(); press.pressed = true; press.position = Vector2(10, 10)
	var rel := InputEventScreenTouch.new(); rel.pressed = false; rel.position = Vector2(12, 11)
	tile._gui_input(press); tile._gui_input(rel)
	t.eq(hits[0], 1, "tap emits pressed")
	var press2 := InputEventScreenTouch.new(); press2.pressed = true; press2.position = Vector2(10, 10)
	var rel2 := InputEventScreenTouch.new(); rel2.pressed = false; rel2.position = Vector2(10, 90)
	OS.delay_msec(130)
	tile._gui_input(press2); tile._gui_input(rel2)
	t.eq(hits[0], 1, "drag does not emit")
	var cats: Array = BuildMenuUI.CATEGORIES
	for c in ["house", "farm", "special", "decoration", "vessel"]:
		t.check(cats.has(c), "build menu has category " + c)
	tile.free()

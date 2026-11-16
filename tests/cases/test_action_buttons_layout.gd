extends RefCounted
## Mobile HUD (owner P0-B): the right-hand action cluster must not overlap itself, must stay on screen and keep a
## comfortable gap so thumbs hit the intended button (virtual canvas is 1280x720, expand aspect).

func _centres(ui: Control, size: Vector2) -> Array:
	var out := []
	for c in ui.get_children():
		if c is RoundButton:
			var b := c as RoundButton
			var centre := Vector2(size.x * b.anchor_left + (b.offset_left + b.offset_right) * 0.5, size.y * b.anchor_top + (b.offset_top + b.offset_bottom) * 0.5)
			out.append({"name": str(b.kind), "c": centre, "r": b.radius})
	return out

func run(t) -> void:
	var ui := ActionButtonsUI.new()
	for size in [Vector2(1280, 720), Vector2(1600, 720), Vector2(1280, 960)]:
		var items := _centres(ui if ui.get_child_count() > 0 else _built(ui), size)
		t.check(items.size() >= 8, "action cluster has its buttons (%d)" % items.size())
		var bad := []
		var off := []
		var tight := []
		for i in items.size():
			var a: Dictionary = items[i]
			if a["c"].x - a["r"] < 0 or a["c"].y - a["r"] < 0 or a["c"].x + a["r"] > size.x or a["c"].y + a["r"] > size.y: off.append(a["name"])
			for j in range(i + 1, items.size()):
				var b: Dictionary = items[j]
				var d: float = (a["c"] - b["c"]).length()
				if d < a["r"] + b["r"]: bad.append("%s/%s" % [a["name"], b["name"]])
				elif d < a["r"] + b["r"] + 8.0: tight.append("%s/%s" % [a["name"], b["name"]])
		t.check(bad.is_empty(), "%s: no overlapping action buttons %s" % [size, bad])
		t.check(off.is_empty(), "%s: all action buttons on screen %s" % [size, off])
		t.check(tight.is_empty(), "%s: at least 8px between buttons %s" % [size, tight])
	ui.free()

func _built(ui: Control) -> Control:
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui._build()
	return ui

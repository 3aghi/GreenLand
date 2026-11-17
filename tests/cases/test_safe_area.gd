extends RefCounted
## HUD safe-area margins (notch / rounded corners / gesture bar) converted to canvas units.

func run(t) -> void:
	var canvas := Vector2(1280, 720)
	var m := PlatformUtils.safe_margins(Vector2i(2400, 1080), Rect2i(Vector2i(100, 0), Vector2i(2200, 1040)), canvas)
	t.check(absf(m.x - 100.0 * 1280.0 / 2400.0) < 0.01, "left notch inset scales to canvas units (%s)" % m.x)
	t.check(absf(m.z - 100.0 * 1280.0 / 2400.0) < 0.01, "right inset (%s)" % m.z)
	t.check(m.y == 0.0 and absf(m.w - 40.0 * 720.0 / 1080.0) < 0.01, "bottom gesture bar inset (%s)" % m.w)
	t.eq(PlatformUtils.safe_margins(Vector2i(2400, 1080), Rect2i(Vector2i.ZERO, Vector2i.ZERO), canvas), Vector4.ZERO, "empty safe rect = no insets")
	var huge := PlatformUtils.safe_margins(Vector2i(1000, 500), Rect2i(Vector2i(900, 400), Vector2i(50, 50)), canvas)
	t.check(huge.x <= canvas.x * 0.2 + 0.01 and huge.y <= canvas.y * 0.2 + 0.01, "a broken report cannot squash the HUD")
	t.eq(PlatformUtils.safe_margins(Vector2i(1280, 720), Rect2i(Vector2i.ZERO, Vector2i(1280, 720)), canvas), Vector4.ZERO, "full screen = no insets")
	t.eq(RoundButton.hit_radius(15.0), RoundButton.MIN_HIT, "tiny buttons get the minimum touch target")
	t.eq(RoundButton.hit_radius(40.0), 46.0, "big buttons keep radius + 6")

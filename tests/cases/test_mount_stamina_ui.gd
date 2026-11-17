# STATUS: DONE
extends RefCounted
## HUD stamina bar for the ridden mount: hidden on foot, fills from the host value, warns when tired.

func run(t: TestCtx) -> void:
	t.check(not bool(MountStaminaUI.read({"mount_id": ""})["shown"]), "hidden when not riding")
	var full := MountStaminaUI.read({"mount_id": "m1", "mount_stamina": 100.0})
	t.check(bool(full["shown"]) and is_equal_approx(float(full["frac"]), 1.0) and not bool(full["exhausted"]), "full bar while riding")
	var half := MountStaminaUI.read({"mount_id": "m1", "mount_stamina": 50.0})
	t.check(is_equal_approx(float(half["frac"]), 0.5), "bar follows mount_stamina")
	t.check(bool(MountStaminaUI.read({"mount_id": "m1", "mount_stamina": 0.0, "mount_exhausted": true})["exhausted"]), "exhausted flag is passed on")
	t.check(not bool(MountStaminaUI.read({"mount_id": "", "mount_exhausted": true})["exhausted"]), "no tired warning on foot")
	t.check(MountStaminaUI.read({"mount_id": "m", "mount_stamina": 400.0})["frac"] == 1.0, "values are clamped")
	var ui := MountStaminaUI.new()
	ui.exhausted = true
	var c_tired := ui.bar_color()
	ui.exhausted = false
	ui.frac = 0.2
	var c_low := ui.bar_color()
	ui.frac = 0.9
	t.check(c_tired != c_low and c_low != ui.bar_color(), "three distinct colours: ok / low / tired")
	ui.free()
	t.check(Localization.tr_key("ui.mount_tired") != "ui.mount_tired", "the tired label is translated")

extends RefCounted
## Mobile controls must stop producing gameplay input whenever a HUD panel owns focus.

func run(t: TestCtx) -> void:
	UiKit.reset()
	var joystick := TouchJoystick.new()
	joystick.value = Vector2(0.8, -0.2)
	joystick.sprint_latched = true
	var controller := PlayerController.new()
	controller.joystick = joystick

	UiKit.blocked = true
	var blocked_input := controller._movement_input()
	t.check(blocked_input.is_zero_approx(), "modal panels suppress joystick and keyboard movement")
	t.check(joystick.value.is_zero_approx(), "opening a panel clears the held joystick vector")
	t.check(not joystick.sprint_latched, "opening a panel clears joystick rim sprint latch")

	UiKit.blocked = false
	joystick.value = Vector2(0.6, -0.2)
	var active_input := controller._movement_input()
	t.check(active_input.is_equal_approx(Vector2(0.6, -0.2)), "joystick movement resumes after panel closes with fresh input")

	var action_button := RoundButton.new()
	action_button.hold_interval = 0.1
	action_button._finger = 7
	action_button._down = true
	UiKit.claim(7, action_button)
	UiKit.blocked = true
	action_button._process(0.2)
	t.check(not action_button.is_down(), "opening a panel cancels a held action button")
	t.check(UiKit.owner_of(7) == null, "cancelled action button releases its touch ownership")
	UiKit.blocked = false

	# OS focus loss must release a joystick finger even when no touch-up arrives.
	var focus_joystick := TouchJoystick.new()
	focus_joystick._finger = 11
	focus_joystick.value = Vector2(0.9, 0.0)
	focus_joystick.sprint_latched = true
	UiKit.claim(11, focus_joystick)
	focus_joystick._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	t.check(focus_joystick.value.is_zero_approx(), "application focus loss resets joystick movement")
	t.check(not focus_joystick.sprint_latched, "application focus loss clears joystick sprint latch")
	t.check(UiKit.owner_of(11) == null, "application focus loss releases joystick touch claim")

	# A held repeat action must end without firing a final click after focus loss.
	var focus_button := RoundButton.new()
	focus_button._finger = 12
	focus_button._down = true
	UiKit.claim(12, focus_button)
	var focus_button_clicked := [false]
	focus_button.pressed.connect(func(): focus_button_clicked[0] = true)
	focus_button._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	t.check(not focus_button.is_down(), "application focus loss cancels held action button")
	t.check(UiKit.owner_of(12) == null, "application focus loss releases action touch claim")
	t.check(not focus_button_clicked[0], "focus-loss cancellation does not emit a click")

	controller.free()
	joystick.free()
	action_button.free()
	UiKit.reset()

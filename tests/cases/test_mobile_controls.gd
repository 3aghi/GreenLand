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

	controller.free()
	joystick.free()
	action_button.free()
	UiKit.reset()

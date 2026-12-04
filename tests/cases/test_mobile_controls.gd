extends RefCounted
## Mobile controls must stop producing gameplay input whenever a HUD panel owns focus.

func run(t: TestCtx) -> void:
	# The virtual stick already applies a deadzone and outputs a 0..1 analog vector.
	# Preserve that full range instead of imposing a sudden 45% minimum walking speed.
	t.check(is_equal_approx(PlayerController.speed_for_input(5.0, 0.0), 0.0), "neutral stick produces no movement speed")
	t.check(is_equal_approx(PlayerController.speed_for_input(5.0, 0.05), 0.25), "small stick deflection preserves fine movement precision")
	t.check(is_equal_approx(PlayerController.speed_for_input(5.0, 0.5), 2.5), "half stick deflection produces half the selected movement speed")
	t.check(is_equal_approx(PlayerController.speed_for_input(5.0, 1.0), 5.0), "full stick deflection reaches the selected movement speed cap")
	t.check(is_equal_approx(PlayerController.speed_for_input(5.0, 1.5), 5.0), "movement input cannot exceed the selected speed cap")
	t.check(not PlayerController.has_movement_input(Vector2.ZERO), "neutral stick is not treated as movement")
	t.check(not PlayerController.has_movement_input(Vector2(0.0005, 0.0)), "numerical input noise is ignored")
	t.check(PlayerController.has_movement_input(Vector2(0.002, 0.0)), "very small valid analog input is not discarded by a second deadzone")
	t.check(PlayerController.has_movement_input(Vector2(0.05, 0.0)), "fine walking input reaches the movement loop")
	t.check(TouchJoystick.analog_value_for_offset(Vector2.ZERO, 70.0).is_zero_approx(), "joystick center produces neutral input")
	t.check(TouchJoystick.analog_value_for_offset(Vector2(0.0, -70.0 * 0.10), 70.0).is_zero_approx(), "joystick travel inside radial deadzone is ignored")
	t.check(TouchJoystick.analog_value_for_offset(Vector2(0.0, -70.0 * TouchJoystick.MOVE_DEADZONE), 70.0).is_zero_approx(), "exact deadzone boundary remains neutral")
	var fine_offset := TouchJoystick.MOVE_DEADZONE + (1.0 - TouchJoystick.MOVE_DEADZONE) * 0.05
	var fine_joystick_value := TouchJoystick.analog_value_for_offset(Vector2(0.0, -70.0 * fine_offset), 70.0)
	t.check(is_equal_approx(fine_joystick_value.length(), 0.05), "joystick radial curve preserves five-percent post-deadzone input")
	t.check(PlayerController.has_movement_input(fine_joystick_value), "smallest tested valid joystick response reaches movement loop")
	t.check(is_equal_approx(TouchJoystick.analog_value_for_offset(Vector2(35.0, 0.0), 70.0).length(), (0.5 - TouchJoystick.MOVE_DEADZONE) / (1.0 - TouchJoystick.MOVE_DEADZONE)), "joystick response remaps half travel smoothly")
	t.check(is_equal_approx(TouchJoystick.analog_value_for_offset(Vector2(140.0, 0.0), 70.0).length(), 1.0), "joystick response clamps beyond the physical rim")
	t.check(TouchJoystick.analog_value_for_offset(Vector2.RIGHT, 0.0).is_zero_approx(), "invalid joystick radius cannot produce NaN input")
	var invalid_radius_stick := TouchJoystick.new()
	invalid_radius_stick.radius = 0.0
	invalid_radius_stick.sprint_latched = true
	invalid_radius_stick._update(Vector2(100.0, 0.0))
	t.check(invalid_radius_stick.value.is_zero_approx(), "invalid joystick radius fails closed to neutral input")
	t.check(not invalid_radius_stick.sprint_latched, "invalid joystick radius cannot latch sprint")

	UiKit.reset()
	var joystick := TouchJoystick.new()
	joystick.value = Vector2(0.8, -0.2)
	joystick.sprint_latched = true
	var controller := PlayerController.new()
	controller.joystick = joystick

	# Multi-touch ownership: one finger belongs to exactly one HUD control, while
	# a second finger can operate a different control at the same time.
	var ownership_button := RoundButton.new()
	t.check(UiKit.claim(31, joystick), "joystick can claim its movement finger")
	t.check(not UiKit.claim(31, ownership_button), "one finger cannot activate joystick and action button together")
	t.check(UiKit.claim(32, ownership_button), "a second finger can independently activate an action button")
	t.check(UiKit.owner_of(31) == joystick and UiKit.owner_of(32) == ownership_button,
		"multi-touch ownership keeps each finger assigned to its own control")
	UiKit.release(31, joystick)
	UiKit.release(32, ownership_button)
	ownership_button.free()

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

	# Rim hysteresis prevents sprint toggling when a thumb trembles around the outer threshold.
	var rim_joystick := TouchJoystick.new()
	rim_joystick._origin = Vector2.ZERO
	rim_joystick._update(Vector2(TouchJoystick.SPRINT_ENTER_MAG * rim_joystick.radius + 0.5, 0.0))
	t.check(rim_joystick.sprint_latched, "pushing to the rim latches sprint")
	rim_joystick._update(Vector2(TouchJoystick.SPRINT_EXIT_MAG * rim_joystick.radius + 1.0, 0.0))
	t.check(rim_joystick.sprint_latched, "sprint remains latched inside the hysteresis band")
	rim_joystick._update(Vector2(TouchJoystick.SPRINT_EXIT_MAG * rim_joystick.radius - 1.0, 0.0))
	t.check(not rim_joystick.sprint_latched, "sprint releases below the lower hysteresis threshold")

	# A joystick cancels itself on modal focus even if the controller is not polling it.
	var modal_joystick := TouchJoystick.new()
	modal_joystick._finger = 21
	modal_joystick.value = Vector2(0.8, 0.2)
	UiKit.claim(21, modal_joystick)
	UiKit.blocked = true
	modal_joystick._process(0.016)
	t.check(modal_joystick.value.is_zero_approx(), "joystick modal guard clears movement without controller polling")
	t.check(UiKit.owner_of(21) == null, "joystick modal guard releases its touch claim")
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

	invalid_radius_stick.free()
	controller.free()
	joystick.free()
	rim_joystick.free()
	modal_joystick.free()
	action_button.free()
	UiKit.reset()

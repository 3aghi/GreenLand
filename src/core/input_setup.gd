# STATUS: DONE
# PHASE: 1
# DEPENDS:
# SPEC: Registers desktop keyboard defaults for gameplay actions; touch controls reuse these action names.
# API: static func register_actions() -> void
class_name InputSetup
extends RefCounted

static func register_actions() -> void:
	_add_key("move_forward", KEY_W)
	_add_key("move_back", KEY_S)
	_add_key("move_left", KEY_A)
	_add_key("move_right", KEY_D)
	_add_key("jump", KEY_SPACE)
	_add_key("action", KEY_E)
	_add_key("attack", KEY_F)
	_add_key("build", KEY_B)
	_add_key("inventory", KEY_I)
	_add_key("map", KEY_M)
	_add_key("run", KEY_SHIFT)
	_add_key("interact", KEY_E)

static func _add_key(action_name: String, keycode: Key) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	var event := InputEventKey.new()
	event.physical_keycode = keycode
	for existing in InputMap.action_get_events(action_name):
		if existing is InputEventKey and (existing as InputEventKey).physical_keycode == keycode:
			return
	InputMap.action_add_event(action_name, event)

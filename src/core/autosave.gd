# STATUS: DONE
# PHASE: 1
# DEPENDS: core/save_system.gd, core/game.gd
# SPEC: Calls Game.save_current() every 60 s and on NOTIFICATION_APPLICATION_PAUSED / WM_GO_BACK /
#   close request (Android can kill the app at any time). Shows a small saved toast through
#   EventBus.
# API:
#   var enabled: bool          # AppFlow sets this true while a single-player game is running
#   func save_now(show_toast: bool = true) -> bool
# NOTES: Add one Autosave node to the game scene. It only saves while Game.host exists (single player
#   or LAN host); clients of someone else's world never write a world save.
class_name Autosave
extends Node

const INTERVAL := 60.0

var enabled: bool = true
var _timer: float = 0.0

func _process(delta: float) -> void:
	if not enabled:
		return
	_timer += delta
	if _timer >= INTERVAL:
		_timer = 0.0
		save_now(true)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_GO_BACK_REQUEST or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if enabled:
			save_now(false)

func save_now(show_toast: bool = true) -> bool:
	if Game.host == null:
		return false
	var ok := Game.save_current()
	if ok and show_toast:
		EventBus.toast_requested.emit("toast.saved", [])
	return ok

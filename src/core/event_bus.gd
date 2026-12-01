# STATUS: DONE
# PHASE: 0
# DEPENDS:
# SPEC: Autoload 'EventBus'. Client-side signal hub that decouples UI and views from each other.
#   It is NOT a replacement for simulation events and must never carry authoritative game state.
extends Node

signal language_changed()
signal toast_requested(text_key: String, args: Array)
signal item_gained(item_id: String, count: int)
signal target_changed(target: Dictionary)
signal ui_panel_requested(panel_id: String)
signal sfx_requested(sfx_id: String)   # UI-level sound cue (SfxDirector plays it)
signal ui_panel_closed(panel_id: String)
## HUD -> gameplay client actions that are not simulation commands: "jump", "sprint_toggle", "camera_cycle".
signal hud_action(action_id: String)
signal beacon_menu_requested(beacons: Array, from_id: String)
signal storage_menu_requested(structure_id: String)
signal structure_menu_requested(structure_id: String)

# GreenLand 022 — survival depth

This update extends the core survival loop rather than adding another disconnected menu system.

- Player body temperature is stored as `body_temp` (0–100, comfortable around 50).
- Exposure is affected by night and weather. Rain/storm increases `wetness`; dry weather or proximity to a campfire/bonfire reduces it.
- Campfires/bonfires warm players within 8 world units.
- Sustained body temperature below 12 or above 92 causes gradual health loss.
- `EVT_VITALS` includes `body_temp`, `wetness`, and `near_fire` for a future HUD meter.
- Old saves need no migration: missing values default to safe temperature and dry state.

Performance: the check runs inside the existing fixed-tick survival system and creates no scene nodes, meshes, textures, or shaders.

Validation: `python tools/lint_gd.py` and `python tools/validate_data.py` pass. Godot runtime testing remains outstanding because the engine binary is unavailable in this environment.

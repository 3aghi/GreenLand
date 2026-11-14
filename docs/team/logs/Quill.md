# Quill log

## 2026-11-14 21:00 — Quill — harden Android CI checks
DONE: Claimed Quill (GPT quality/CI role); added a bounded static-check step before Godot import/tests and explicit timeouts for import, test, and Android export in the Android workflow.
FILES: .github/workflows/android.yml, docs/team/ROSTER.md, docs/team/logs/Quill.md
TESTS: Not run locally in this session; GitHub Actions result must be checked after this commit.
PROBLEMS: Android export and device performance remain unverified; static checks may reveal existing issues in CI.
NEXT (suggestion): inspect the next Android workflow run; then add targeted regression/performance checks for mobile landscape and save/load once the current pipeline is green.

## 2026-11-14 21:45 — Quill — creature locomotion visual pass
READ FIRST: Read current BOARD and all seven member logs. Atlas has completed HUD render fixes and the tutorial banner; Quill was the only other member with an implementation log. Cedar, Ember, Nova, Orion and Lyra had no new log entries at review time.
AUDIT: Confirmed the project uses Godot 4.3–4.7 with GL Compatibility. `assets/models/README.md` supports drop-in GLB overrides, but `assets/models` currently contains only its README; concept images are references, not runtime 3D assets. Existing creature models are procedural and already share AnimationDriver part contracts.
DONE: Fixed a runtime animation gap in `CreatureView`: creature movement events now start walk animation, smoothly turn creatures toward their travel direction, return them to idle at arrival, and do not interrupt an active one-shot action such as attack.
FILES: `src/client/creature_view.gd`, `tests/cases/test_creature_motion_animation.gd`, `docs/team/ROSTER.md`, `docs/team/BOARD.md`.
TESTS: Added regression coverage for walk/idle transitions, forward and +X facing, and preserving an attack one-shot. Tests were not executed locally because a Godot runtime was not available in this session. Check GitHub Actions before treating the change as verified.
PROBLEMS: Imported GLB models and animation clips remain sparse; no new binary model assets were installed. Visual quality on a physical Android device remains unverified.
NEXT: verify the new CI run; then add camera smoothing tests and review animation state coverage for birds, quadrupeds, dragons and other creature rigs. Coordinate with Lyra for licensed low-poly GLB assets and with Ember for species-specific animation clips.

## 2026-11-14 22:10 — Quill — frame-rate independent camera smoothing
READ FIRST: Re-read BOARD, ROSTER, NEXT_AI_PROMPT, docs/team/README and all seven member logs before starting. Atlas remains active on UI; no new implementation logs were present for Cedar, Ember, Nova, Orion or Lyra.
CI AUDIT: Latest Android workflow passed static checks, Godot resource import and all 453 GDScript tests. APK export still failed because the runner lacked Godot 4.3 Android export templates, a configured Java SDK/debug keystore and matching Android build-tools. This is an environment setup failure, not a failed GDScript test.
DONE: Replaced delta-linear camera follow and auto-recentre interpolation with exponential weights (1 - exp(-rate * delta)); this makes the smoothing response consistent across different frame-step sizes without changing configured response rates. Added regression tests comparing one 0.1s step with ten 0.01s steps and checking snap_to_target.
FILES: src/client/camera_rig.gd, tests/cases/test_camera_rig_smoothing.gd, docs/team/BOARD.md, docs/team/logs/Quill.md.
TESTS: Added frame-step equivalence and snap regression coverage. Not executed locally in this session because a local Godot runtime is unavailable; CI must verify this commit. Previous run: 453 passed, 0 failed before this camera test was added.
PROBLEMS: Android APK export remains blocked by missing CI Android export prerequisites. No runtime asset binaries were downloaded or installed.
NEXT: Check CI results for the camera regression; then add touch drag/pinch interaction tests and inspect camera wall/ceiling clipping while preserving the terrain floor constraint.

## 2026-11-14 22:35 — Quill — wire camera sensitivity into touch controls
READ FIRST: Re-read docs/team/README.md, BOARD.md, ROSTER.md, NEXT_AI_PROMPT.md and all seven member logs before starting. No new log entries from Cedar, Ember, Nova, Orion or Lyra; Atlas remains active on UI.
AUDIT: SettingsUI exposes camera_sensitivity as a 0.0–1.0 slider and AppFlow already passes the saved value into CameraRig.sensitivity_multiplier. CameraRig was not multiplying either one-finger drag rotation or two-finger pinch zoom by that value, so the setting appeared to work but had no effect.
DONE: Applied the non-negative sensitivity multiplier to touch drag yaw/pitch and pinch zoom. Desktop mouse-wheel zoom remains unchanged.
FILES: src/client/camera_rig.gd, tests/cases/test_camera_rig_smoothing.gd, docs/team/BOARD.md, docs/team/logs/Quill.md.
TESTS: Added tests using InputEventScreenDrag to compare full and half sensitivity for yaw, pitch and pinch zoom. Not executed locally because Godot runtime is unavailable in this session; latest CI status for these commits has no published status checks yet.
PROBLEMS: Physical Android touch behavior and camera wall/ceiling collision are still unverified. No external assets were downloaded or installed.
NEXT: Verify CI for these tests, then implement a collision-aware camera boom only after confirming the world's physics collision layers and excluding the local player body safely.

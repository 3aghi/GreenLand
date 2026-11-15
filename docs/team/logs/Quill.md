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


## 2026-11-14 — Quill — repair camera/creature CI regression gate
READ FIRST: Re-read current BOARD, ROSTER, NEXT_AI_PROMPT, team README, Quill brief, all seven logs and recent main commits. Atlas remains the only other member with implementation logs; Cedar, Ember, Nova, Orion and Lyra logs remain empty.
CI AUDIT: Run 43625592210 exposed a flawed pinch test fixture (the first finger still held the prior drag position) and a compile-time `Game` autoload reference in CreatureView under the standalone SceneTree test runner. After those fixes, run 43626423756 passed static checks and resource import, with 464 tests passed / 1 failed: creature yaw stopped at -0.2847 because the headless fixture's Node3D global transform was not in a fully initialized scene tree.
DONE: Reset both pinch touch positions to a known 100 px separation and assert the exact 2:1 zoom delta for full vs half sensitivity. CreatureView now resolves the Game autoload through SceneTree root lookup (no compile-time singleton dependency). Because WorldView's Creatures root is identity-transformed and receives world coordinates as local positions, CreatureView movement now consistently uses local `position` rather than `global_position`; the regression test uses the same local transform path.
FILES: `tests/cases/test_camera_rig_smoothing.gd`, `src/client/creature_view.gd`, `tests/cases/test_creature_motion_animation.gd`.
COMMITS: `f24d3ec941314ac0da6d989ac970220f9f1033f0` (pinch fixture), `a5d0501046399880bde84406557099161c6d7cdb` (autoload resolution), `e9877962e1b92675b6e8f773b34e5101c285a2bb` (intermediate scene-tree fixture), `6ff66e7273287f6b4267e9c582ccd3b3b818dbe7` (local transform fix).
TESTS: No local Godot runtime in this GPT session. Run 43626423756: static checks passed, resource import passed, 464 passed / 1 failed before the final local-transform correction. Run 43627096339 is still in progress at report time; no green result is claimed.
PROBLEMS: Android APK export remains unconfigured: run 43622741453 had 456 tests pass but export failed for missing export templates, debug keystore, and Java SDK path. Android SDK/build-tools also need explicit setup. No APK artifact exists yet.
NEXT: Verify run 43627096339 and record its actual test count; then prioritize a reproducible Android export setup and downloadable APK artifact. Camera wall/ceiling collision remains after checking physics collision layers and player exclusion.


## 2026-11-14 — Quill — provision Android export in CI
READ FIRST: Re-read current BOARD, ROSTER, NEXT_AI_PROMPT, team README, Quill brief, all seven member logs and latest main commits. Atlas remains active on UI/docs; Cedar, Ember, Nova, Orion and Lyra still have no implementation log entries.
CI AUDIT: Run 43627096339 completed with static checks passed, resource import passed, and 465 GDScript tests passed / 0 failed. APK export failed only because Godot 4.3 Android templates, Java SDK path, Android SDK packages and debug keystore were missing.
DONE: Updated .github/workflows/android.yml to install OpenJDK 17, Android command-line tools, platform-tools, Android 33 and build-tools 33.0.2; configure Godot editor SDK paths; create an ephemeral CI-only debug keystore; install matching official Godot 4.3 export templates; verify the APK exists before artifact upload.
FILES: .github/workflows/android.yml, docs/team/BOARD.md, docs/team/logs/Quill.md.
COMMITS: 349ba8a6432255d2989366e742c18780c47ddb2f (Android CI provisioning).
TESTS: No local Godot runtime in this GPT session. The new workflow run 43627334864 is queued; APK export and artifact are NOT yet verified.
LIMITATIONS: This is a debug signing key generated inside the CI runner and must not be used as a release/store signing identity. No production signing credentials are added to the repository.
NEXT: Inspect run 43627334864 step-by-step. Fix any actual setup/export failure; only mark APK CI DONE after the artifact is visible. Then proceed to camera wall/ceiling collision after checking player/world collision layers.


## 2026-11-14 — Quill — terrain-aware third-person camera boom
READ FIRST: Re-read current BOARD, ROSTER, NEXT_AI_PROMPT, team README, Quill brief, all seven member logs and latest commits. Atlas has explicitly delegated Android APK CI repair to Cedar; Quill will not edit .github/workflows/android.yml while Cedar owns it.
AUDIT: Checked AppFlow camera setup, PlayerController/PlayerView, WorldView, project scenes and repository searches for StaticBody3D, CollisionShape3D, PhysicsRayQueryParameters3D and collision_layer. No runtime physics collision geometry/layers are currently present for terrain or structures, so a wall/ceiling raycast cannot be honestly implemented against the current world.
DONE: Added bounded terrain-height sampling along the camera boom (max 32 samples at <=0.75-unit spacing), a clearance margin and asymmetric smoothing (fast retract, slower extend). Camera now shortens its boom before intersecting a terrain ridge instead of relying only on a vertical floor clamp at the final camera point.
TESTS ADDED: Flat-terrain case preserves requested distance; ridge case retracts boom while respecting a 1-unit safety minimum. These tests are committed but not executed in this GPT session; CI must verify them.
FILES: src/client/camera_rig.gd, tests/cases/test_camera_rig_smoothing.gd.
COMMITS: 9823431777e4850f415095e59d93e2d22a77c64e (camera implementation); 4429418b5f72511654c1f30bcf4801aa3c9e350d (terrain regression tests).
LIMITATION: This does not solve wall/ceiling obstruction. That requires real colliders on streamed terrain/buildings and a collision mask/exclusion contract; no such collision system was found in the current runtime. No model files were changed because Lyra owns imported model assets and is assigned the CC0 runtime asset task.
NEXT: Read the latest CI run for commit 4429418b5f72511654c1f30bcf4801aa3c9e350d; then audit procedural model mesh/material reuse for mobile cost, staying outside Lyra's model ownership.

## 2026-11-14 — Quill — reuse item preview primitive meshes
READ FIRST: Re-read the latest BOARD, ROSTER, NEXT_AI_PROMPT, team README, Quill brief and all seven member logs. Cedar had claimed the second Claude slot and completed the Android export fix; Atlas/Cedar's latest board and log changes were preserved.
AUDIT: `ModelPreview.show_item()` calls `ItemModelFactory.make()` when the selected item changes. The factory already reused materials, but allocated fresh `BoxMesh`, `SphereMesh` and `CylinderMesh` resources for repeated preview geometry.
DONE: Added static mesh caches keyed by exact geometry dimensions for the three primitive types. Identical item-preview geometry now reuses the same immutable mesh resource; each `MeshInstance3D` still owns its transform and material override, so item colors remain independent. No imported model, creature, plant or weapon asset files were changed.
FILES: `src/client/item_model_factory.gd`, `tests/cases/test_item_model_mesh_cache.gd`.
COMMITS: `eb74f55b4ef6449c773c8fe4e7107a353c33327d` (mesh reuse); `1b516f0d78dbdf7ff443be8ceb1a3a2b8921de89` (regression tests).
TESTS: GitHub Actions run `43629060396` completed successfully on commit `1b516f0d78dbdf7ff443be8ceb1a3a2b8921de89`: static checks passed, resource import passed, `477 passed / 0 failed`; Android debug export, APK verification and artifact upload also passed. Artifact `GreenLand-Android-debug` is 55,461,405 bytes.
LIMITATIONS: No local Godot runtime or physical Android device was available in this GPT session, so no local run or FPS benchmark is claimed. This cache reduces duplicate geometry allocations in item previews; it is not a measured frame-rate improvement. Camera wall/ceiling obstruction remains unimplemented because the current world/structure runtime has no physics colliders. The APK is a CI debug build, not a release-signed package.
NEXT: Owner can download the latest debug artifact from Actions run `43629060396`. After installing on Android, capture a landscape performance baseline; revisit wall/ceiling camera collision only after world/structure colliders and their collision-mask contract exist.

## 2026-11-15 — Quill — guard the expanded GLB runtime library

READ FIRST: Re-read team README, ROSTER, BOARD, NEXT_AI_PROMPT, Quill brief and all seven member logs. Latest main commits were Atlas's two model batches (`f59bc57`, `57aeacb`); latest corresponding Android Actions run `43638733779` succeeded. No new implementation logs from Ember, Nova, Orion or Lyra. Kept all model/asset files untouched because Lyra owns them.

AUDIT: The runtime path is `PlaceholderFactory.make()` → `ModelOverride.wrap()`. The current model library contains GLB overrides under creatures/plants/structures. Existing clip-name tests cover aliases, but there was no end-to-end gate proving every installed GLB resolves, instantiates, contains renderable geometry and preserves the `body/parts` contract consumed by animation integration.

DONE: Added `tests/cases/test_model_override_assets.gd`. It discovers GLB/GLTF files recursively in all three runtime model folders and validates each one through the actual `PlaceholderFactory.make()` path, one instance at a time to avoid retaining the entire library in memory. It checks resolver identity, runtime instantiation, MeshInstance3D presence, animation parts metadata, body pivot and fitted non-zero scale. No Lyra-owned asset or runtime source was modified.

FILES: `tests/cases/test_model_override_assets.gd`, `docs/team/BOARD.md`, this log.

COMMITS: `5e9ed85` (claim task in BOARD), `3a0a015` (model integration test).

TESTS: Not run locally; this GPT session has no Godot runtime. GitHub Actions run `43644826581` for test commit `3a0a015` was queued then in progress when this log was written; no test count or APK success is claimed. Previous run `43638733779` for the asset batch was green, but it predates this new test.

LIMITATIONS: This is an automated import/runtime-construction gate, not a visual review. Facing direction, scale against the player, foot contact, clip playback and Android GPU performance still require a Godot render/device check by a Claude with Godot and the owner.

NEXT: A Claude should inspect the new test's CI result, render at least a cow/horse and one plant/structure, verify `.rot` orientation and animation clips, then report actual test count and APK artifact. If any model fails, coordinate with Lyra before changing its asset.

## 2026-11-15 — Quill — distance-driven creature gait

READ FIRST: Re-read team README, ROSTER, BOARD, NEXT_AI_PROMPT, Quill brief and all seven member logs; reviewed recent main commits and Actions. Previous GLB integration test commit `3a0a015` passed CI run `43644826581`. Latest asset imports are 54+ GLB/GLTF overrides across creatures/plants/structures; no asset files changed in this pass.

OWNER DIRECTION: Continue toward Utopia: Origin-level survival/build gameplay depth, but with original GreenLand code, art and content. Quill scope remains runtime animation/camera/performance; feature gaps remain tracked in `docs/UTOPIA_GAP_LIST.md` and `docs/UTOPIA_FEATURE_ROADMAP.md`.

AUDIT: `PlayerView` already feeds actual displacement to `AnimationDriver.set_travel()`. `CreatureView` only selected `walk` based on target presence and never reported measured travel, so creature gait advanced from elapsed time. The existing `AnimationDriver` API already supports distance-driven phase and imported `run`/`Gallop` clips; no need to modify Ember-owned `animation_driver.gd`.

DONE: `CreatureView` now measures horizontal displacement per frame, derives metres/second, selects walk or run at the existing player locomotion threshold, and feeds actual travel into the driver. No movement means no locomotion phase advance. Existing one-shot action remains authoritative and locomotion resumes after it completes. Updated `test_creature_motion_animation.gd` to cover run selection, slow walk selection, distance-driven phase, idle freeze and one-shot preservation.

FILES: `src/client/creature_view.gd`, `tests/cases/test_creature_motion_animation.gd`, `docs/team/BOARD.md`, this log.

COMMITS: `35c0103` (runtime integration), `e86401a` (initial regression coverage), `eb30e9b` (constant placement), `253e831` (final test fixture).

REUSE REVIEW: No third-party GitHub code was imported. The project already has a compatible `AnimationDriver` implementation and Godot's native animation runtime; adding an unrelated controller would duplicate systems and increase integration risk. Official Godot AnimationTree docs support state-machine/blend-space workflows if a later rig-specific upgrade is justified.

TESTS: Not run locally; no Godot runtime is available in this GPT session. Actions runs triggered for the runtime/test commits were still initializing when this log was prepared; no green result is claimed. A Claude with Godot must run import + `tests/run_tests.gd` and render horse/wolf models.

NEXT: Ember should review species-specific rig parts, secondary motion and clip quality after Quill's integration; avoid changing the `CreatureView` integration without coordination. Atlas/Cedar should continue their playable survival/build vertical slices from the Utopia gap roadmap. Do not claim phone FPS or visual quality without an Android device render.

## 2026-11-15 — Quill — stop gameplay input behind HUD panels

OWNER REQUEST: Continue the existing GreenLand project (no rewrite/replacement) and make the on-screen mobile controls function as a complete action-RPG HUD. Atlas owns HUD visuals/layout and the main-menu/UI pass; Quill owns touch-control runtime integration.

AUDIT: `AppFlow` creates the joystick and HUD before welcome, then binds `PlayerController` after the local player is ready. `UiKit.blocked` already marks modal/chat focus, but `PlayerController` continued reading joystick and keyboard input while blocked. A held joystick could keep moving the player behind an inventory/chat panel; a held action button could continue repeating its `held` signal.

DONE: Extracted movement sampling into `_movement_input()` and made it return zero while the HUD is blocked. The block also cancels the active joystick touch and clears its sprint latch. `RoundButton` now cancels a held press without emitting a click when a modal opens, releasing the finger claim so it cannot repeat an action behind the panel.

FILES: `src/client/player_controller.gd`, `src/ui/virtual_joystick.gd`, `src/ui/round_button.gd`, `tests/cases/test_mobile_controls.gd`, `docs/team/BOARD.md`.

COMMITS: `6bf374b` (movement input gate), `5a61f3d` (joystick cancellation), `469e65b` (held action cancellation), `b7d9fb9` (regression tests).

TESTS: Added focused regression checks for modal movement suppression, joystick/sprint-latch reset, fresh input after panel close, and action-button touch-claim release. Not run locally because this GPT session has no Godot runtime; CI/Claude must verify. No green result is claimed.

COORDINATION: Atlas owns the next P0 HUD pass: audit all on-screen controls against `docs/UI_REFERENCE.md` at Android landscape sizes, confirm every button remains reachable and wired to an actual gameplay/UI action, and render the gameplay HUD. Owner wording about the HUD while the Android keyboard/chat is open needs one clarification before choosing hide-vs-visible behavior; do not guess.

NEXT: Atlas — full HUD layout/interaction pass. Quill — continue mobile touch lifecycle and runtime quality after Atlas's UI pass, preserving the current HUD/action architecture.


## 2026-11-15 — Quill — complete runtime mobile graphics quality profiles

READ FIRST: Re-read README, ROSTER, BOARD, NEXT_AI_PROMPT, Quill brief and all seven member logs; checked latest main commits and the current Android Actions workflow. Atlas's latest work was the three-land design and the existing board already had a Quill-owned P0 to apply low/medium/high graphics quality across expensive runtime effects. No conflicting Quill implementation was in progress.

AUDIT: The settings panel already persisted `graphics.quality` and `graphics.quality_index`, but AppFlow only translated the quality string into chunk view radius at world startup. SkyView always used 60m sun shadows and fixed fog/stars; WeatherView always emitted 500/800 rain particles; VfxManager always used 16 particles per pooled effect; ChunkStreamer always generated 360 grass tufts and 14 flowers per chunk. A settings change during gameplay did not update the active presentation.

DONE: Added `GraphicsQuality` as the single profile source for low/medium/high. AppFlow now resolves the saved choice (falling back to the device tier when no explicit choice exists), applies it to the runtime systems, and notices changes while the game is running. SkyView scales sun shadows, shadow distance/blur, fog density and stars. WeatherView scales rain/storm particle count. VfxManager scales its existing pooled particle amount without changing the pool or effect lifetime. ChunkStreamer scales view radius and foliage density; each worker job snapshots its quality, and stale in-flight jobs are discarded/requeued after a quality switch so old-density scatter cannot be uploaded into the new profile. High preserves the prior full density and effect settings.

FILES: `src/client/graphics_quality.gd`, `src/client/app_flow.gd`, `src/client/sky_view.gd`, `src/client/weather_view.gd`, `src/client/vfx_manager.gd`, `src/client/chunk_streamer.gd`, `tests/cases/test_graphics_quality_profiles.gd`, `docs/team/BOARD.md`.

COMMITS: `953107a3` (profiles), `d9b276b9` (sky), `448f11b9` (weather), `5ad33346` (pooled VFX), `18725452` (chunk density/worker quality safety), `4c5ba752` (live AppFlow integration), `3dd0228a` (profile tests), plus this verification handoff.

TESTS: Added profile regression coverage for monotonic view radius, shadows, shadow distance, grass, flowers, rain and pooled particles; also checks safe fallback and that high preserves existing density. No local Godot runtime is available in this GPT session. Android Actions run `43695804513` was in progress when this log was updated; no test pass, APK success or FPS improvement is claimed.

LIMITATIONS: This is a presentation-cost control, not a measured FPS claim. No real-device benchmark was available. Chunk quality changes rebuild the visible terrain presentation; validate transition hitching and the resulting foliage density on an Android landscape device.

NEXT: Claude with Godot should inspect run `43695804513` for static checks, resource import, all tests and APK artifact; fix any parser/test issue on top of this code. Then test low↔medium↔high while raining/storming and moving through chunks on Android, and collect a before/after GPU/frame-time profile.
## 2026-11-15 — Quill — mobile distance impostor LOD + locomotion polish

READ FIRST: Re-read current BOARD, team README, Quill/Cedar/Atlas logs, open PRs and latest main. Based on main `0f12553` (Godot 4.7.2); no edits to Cedar's Android workflow or Lyra-owned imported GLB files.

AUDIT: The existing `WorldView` instantiated 3D views for players, creatures, resource nodes, structures and NPCs without a shared distance LOD adapter. Terrain chunks and foliage had quality-scaled density, but entity models had no far 2D representation. Existing `GraphicsQuality` was already the central profile source. `AnimationDriver` already advanced gait from measured travel, but the procedural walk only rotated limbs and lacked explicit foot clearance / body bounce.

DONE (PR #6):
- Added `WorldLod` as a presentation adapter and connected it to the existing `WorldView`, `PlayerView`, `CreatureView`, `ResourceNodeView`, `StructureView`, NPC path and `AppFlow` quality updates. No new simulation authority or duplicate world manager.
- Near distance keeps original 3D children; medium distance uses cached `Sprite3D` billboards; outer distance hides both representations. Low/Medium/High profiles define separate near/far/cull thresholds with hysteresis. Local player is forced to remain 3D.
- Added eight lightweight vector impostors: broadleaf tree, pine, rock, crystal, bush, humanoid, creature and building. Existing 3D assets remain intact and are re-used when close.
- Rebased resource/structure view roots around their world position so distance checks are correct; kept light offsets local and routed dynamic labels/visuals into the near-only container.
- Extended the existing `AnimationDriver` with distance-phased foot lift, small torso/hip bounce and position cross-fade on state changes. Existing rotation gait, action one-shots and public API remain.
- Added `test_world_lod.gd` and extended `test_locomotion_distance_driven.gd` for 2D/3D switching, culling, resource depletion/respawn and foot clearance blending.

FILES: `src/client/world_lod.gd`, `src/client/world_view.gd`, `src/client/app_flow.gd`, `src/client/player_view.gd`, `src/client/creature_view.gd`, `src/client/resource_node_view.gd`, `src/client/structure_view.gd`, `src/client/graphics_quality.gd`, `src/client/animation_driver.gd`, `assets/impostors/*.svg`, `tests/cases/test_world_lod.gd`, `tests/cases/test_locomotion_distance_driven.gd`.

COMMITS: `39adb8f` (initial LOD), `edbbd07` (near-container rebind), `00a5ff9` (idempotent child routing), `98563d2` (gait foot lift), `d9dd66f` (blend foot offsets), `9d0e1ea` (transition regression).

LIMITATIONS: The current far sprites are clean generic silhouettes, not eight-direction, model-baked images from each installed GLB. This is a first performance layer; Claude must render and validate the appearance, then bake model-specific multi-angle impostors from the actual assets. No Godot runtime or Android device is available in this GPT session, so this PR is not runtime/device verified and no FPS gain is claimed.

NEXT: Claude with Godot 4.7.2 must run import, all tests, `check_all`, render the listed near/mid/far examples, and benchmark the installed Android APK in landscape. Pay special attention to sprite pivot/height, model visibility transitions, resource depletion, structure lights, female imported rig, male procedural rig, and the foot-lift transition. Keep PR #6 draft until this passes.

## 2026-11-15 — Quill — follow-up: model atlas contract, HUD glyphs and test-loader fix

FOLLOW-UP TO PR #6:
- Added five vector glyphs to the existing `UiIcons` renderer: portal, quest, compass, campfire and mountain. Updated item/category mapping and changed the HUD quest/activity shortcut to the dedicated quest glyph and map shortcut to the map glyph. Added `test_ui_icon_coverage.gd`.
- Added the model-specific 8-direction atlas convention to `WorldLod`: `assets/impostors/models/creatures/<id>.png`, `plants/<id>.png`, `structures/<id>.png`. An 8-frame horizontal atlas is selected automatically when present; camera-relative direction chooses the frame. Generic SVG silhouettes remain the fallback until baked model atlases exist.
- Counted active ModelOverride assets from the repository tree: 46 `.glb` files in `assets/models` (not the broader `source_assets` library). The existing ModelOverride contract remains unchanged.
- Fixed the test-loader issue noted by Atlas: `PlayerController` no longer has a compile-time `EventBus` autoload reference; it resolves `/root/EventBus` dynamically for connect/emit/disconnect. Verify `test_mobile_controls.gd` actually loads in the next CI run.
- CI run on head `40cf694`: lint 198 files / 0 errors / 1 warning; data validation 0 errors; 956 passed / 0 failed; Android debug APK exported and uploaded (78,182,524 bytes). Head `4b77c76` passed static/import/GDScript tests and was still exporting Android when this note was written. Head `0e591fd` includes the dynamic EventBus fix; final CI pending.
- No model-baked atlas PNGs or device FPS measurements have been produced yet. Claude must render/bake the 46 active GLBs, verify the 8-frame orientation convention, run current-head CI and benchmark Android landscape. Keep PR #6 draft and do not merge without owner approval.

## 2026-11-15 — Quill — model atlas baker and final CI handoff

DONE:
- Added `tools/bake_impostors.gd` and `tools/bake_impostors.tscn`. It loads existing GLB overrides through `PlaceholderFactory.make` / `ModelOverride`, freezes the idle animation pose, renders eight yaw views into a transparent horizontal atlas, crops transparent margins without distorting aspect ratio, and writes `assets/impostors/models/{creatures,plants,structures}/<id>.png`.
- Atlas frames are 192×256 (1536×256 per model); frame 0 faces -Z and order matches `WorldLod.direction_frame`. Existing atlas files are skipped unless `--force` is passed. Usage/prerequisites are documented in `assets/impostors/README.md`.
- Runtime remains unchanged by the baker tool: `WorldLod` automatically selects an 8-frame model atlas if present, otherwise uses the generic SVG fallback. No model PNGs have been generated in this session.

VERIFIED: CI run `43727925871` on head `0e591fda` — Godot 4.7.2, lint 198 files / 0 errors / 1 warning, data validation 0 errors, `963 passed / 0 failed`; `test_mobile_controls.gd` now loads without the earlier EventBus compile error; Android debug APK artifact `GreenLand-Android-debug` uploaded (78,185,223 bytes). Artifact SHA256: `600c689c36dd325e3d50ead48285348cdb282bbc09b526b8e1688c4fa77ac0cd`.
- Head `4b77c76c` also passed CI and Android APK export. Head `3160a9e` includes the initial baker and aspect-fit helper; head `283b74b` freezes the idle animation pose and documents the import prerequisite. These latest tool-only changes are still awaiting their own CI run.

LIMITATIONS: No actual GLB atlas PNGs have been baked or visually reviewed; no physical Android FPS test was run by Quill. Do not describe the generic fallback as model-derived. PR #6 stays draft/open; do not merge without owner approval.

NEXT: Claude should run the baker with Godot 4.7.2 under Xvfb after importing GLBs; inspect each generated PNG for correct front direction, alpha, pivot and crop; compare the 46 models against their near 3D views; fix any outliers; run full tests/check_all and Android export; then measure FPS/frame-time on the owner's phone in landscape. Preserve existing GLBs and all gameplay systems.

## 2026-11-15 — Quill — final atlas framing correction

- Replaced model yaw rotation during baking with camera orbit around the fixed model bounds. This exactly matches the runtime `direction_frame` mapping: frame 0 front (-Z), frame 1 front-left, frame 4 rear, frame 7 front-right.
- Model-specific impostor sprite center now uses the imported model's AABB center; pixel size uses `WorldLod.model_atlas_span`, the same helper as the baker. Added a per-model AABB cache so thousands of repeated instances do not recalculate mesh bounds.
- Baker SubViewport now owns an isolated `World3D`, uses orthographic KEEP_HEIGHT and the same camera span helper; it freezes idle animation pose before capturing frames. Added parser coverage for the baker and direction-frame regression checks.
- Code head `dfcc359` includes these corrections. CI run `43728971013` is still in progress at the time of this note; do not call the latest head verified until it finishes.

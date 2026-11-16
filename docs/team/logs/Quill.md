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

## 2026-11-16 — Owner heroes: high-detail rebuild + per-hero locomotion

- Read team README, ROSTER, BOARD, all teammate logs and the active `docs/team/prompts/GPT_BIG_BATCH.md` protocol. The older `NEXT_AI_PROMPT.md` path is absent; the active team prompt is under `docs/team/prompts/`.
- Confirmed all four original FBX sources are still in `source_assets/model_library/owner_characters/` (each ~26–29 MB); only temporary `/tmp` intermediates were lost. `.fbm` source folders are not present. Existing owner GLBs are ~1.3–1.9 MB and the previous builder defaulted to 36K triangles.
- Added a reproducible pipeline: export every triangle surface with node transforms; extract any embedded FBX Video images; build a 2K region-aware albedo atlas and ORM atlas; write aligned high/low T-pose bake meshes; bake a tangent-space 2K normal map in Blender/Cycles; rebuild final GLBs at 100K triangles. Golden Lady's cloth-only metallic channel is authored in ORM, leaving skin/hair/boots non-metallic.
- Added per-hero gait profiles: Boy2 gets longer stride, restrained pelvis/torso movement and stronger run arms/lean; Girl2, Golden Lady and White Bride use shorter smoother steps and individual motion settings. RigSync now spring-damps each skirt panel and hair independently; long-gown leg weights are reduced around the cloth clearance zone. Female hip pivots are slightly narrowed. Boy2/Girl2 defaults and hero IDs are unchanged.
- Added regression assertions for profile differences and the 80K–120K triangle target. Added a dedicated Actions workflow to rebuild the binary assets, import them in Godot 4.7.2, run the full suite and `tools/check_all.py`, then push generated assets back to this branch.
- Files changed: `src/client/owner_heroes.gd`, `src/client/animation_driver.gd`, `src/client/rig_sync.gd`, `tests/cases/test_owner_heroes.gd`, `tools/owner_chars/{export_mesh.gd,build_character.py,paint.py,rig.py,landmarks.py,bake_normals.py,rebuild_all.sh,README.md}`, `.github/workflows/owner-hero-build.yml`, `docs/team/BOARD.md`.
- Verification status at log time: GitHub Actions rebuild runs `43841619004`, `43841787658`, `43841830114` were in progress; no completed Godot import/test result yet. No local Godot/Blender execution, render inspection, Android emulator, physical-device FPS, or phone visual test was performed by Quill.
- Source-art limitation: if the FBX contains no embedded basecolor and the missing `.fbm` folders are unavailable, the 2K albedo is generated from the current region palette; it is not a reconstruction of unavailable hand-painted texture details. The high-poly geometry normal bake remains a separate real transfer. Lyra review requested for appearance/atlas; Ember review requested for AnimationDriver/RigSync. This branch overlaps open PR #4 and #6 in animation/rig files and must be reconciled before merge.

- CI iteration (2026-11-16): first three rebuild runs failed before mesh extraction with `No loader found for resource: res://source_assets/model_library/owner_characters/Boy2.fbx` (Godot's optional FBX2glTF loader is unavailable in the runner). Added `convert_fbx_to_glb.py` to import the FBX with Blender and emit a temporary GLB, then use `export_mesh.gd` for the existing canonical mesh-bin format. Found `tools/.gdignore`, so temporary GLBs now live under `assets/characters/owner/source_import` during import and are removed by the rebuild script's exit trap. Corrected the pipeline accordingly. Latest run `43842391544` (head `b751d398`) was in progress at this update; no successful asset rebuild is claimed.

- Follow-up refinement: Boy2's chest-share is reduced to 0.18 and arm-opening scale to 0.55; female profiles retain softer chest motion and a more relaxed arm opening. Girl2/Golden/White also use slightly narrower female hip pivots. Regression assertions cover the profile contrast.
- Workflow hardening: generated assets are copied aside, the latest remote branch is fetched/reset after the bake, and only generated GLBs/atlas PNGs are staged. This prevents a long bake from trying to push onto a branch that received newer commits during the run. Optional atlas sidecar PNGs are allowed when the FBX already supplies embedded textures.
- Latest owner rebuild run `43842876840` (head `aa91aef6`) and Android PR run `43842887035` were in progress at this log update. Earlier direct-FBX attempts failed as recorded above. No successful test or APK artifact is claimed until the actual run finishes.

## CI result — owner hero rebuild (2026-11-16)

- Run `43842876840` completed successfully through asset build, commit, Godot import, tests and repository checks. Blender imported all four FBX files as one mesh each: Boy2 974,808 source tris; Girl2 942,120; GoldenDressGirl 968,466; WhiteWeddingDressGirl 972,598.
- Final triangle counts: Boy2 99,993; Girl2 99,996; GoldenDressGirl 99,996; WhiteWeddingDressGirl 99,998. All four 2K normal bakes completed; GLBs were 7.5–7.7 MB. The albedo/ORM sidecar atlases were committed with the GLBs.
- Godot runner reported 1,732 passed / 0 failed, and `tools/check_all.py` reported `lint_gd: 206 files, 0 errors, 4 warnings`, `validate_data: 0 errors`, `check_all: OK`. However the Godot log also contained a compile error in `test_mobile_controls` because `PlayerController` references missing `EventBus`; that case did not load and is not counted among the 1,732. PR #6 contains the related removal of the compile-time dependency; this branch does not duplicate that overlapping change.
- The same run emitted repeated `!is_inside_tree()` warnings from `OwnerHeroes.build()` reading `skel.global_transform` before the character enters the SceneTree. Fixed afterward in commit `670189016986c72b881e649300e4fdfe42bc515b` by composing local transforms to the rig. Latest Android run `43843914291` is checking that fix and the generated assets; no Android APK/device verification is available yet.
- An earlier Android run `43843655676` failed because it checked out the branch before the generated 100K assets had been committed (it saw the previous ~36K GLBs); it is superseded by the run against commit `6701890`.

- Compatibility refinement: `RigSync` now uses spring-damped skirt/hair motion only when an owner-hero profile is explicitly supplied. Other rigs retain their legacy secondary motion, avoiding an unintended global animation change.

- Follow-up CI run `43843645258` also completed successfully after rebuilding the four assets and re-running Godot import/tests/checks. Its mesh-export phase still logged `!is_inside_tree()` because `export_mesh.gd` executed in `_init()` before the SceneTree was initialized (separate from the `OwnerHeroes.build()` warning fixed in `6701890`). Changed the exporter entry point to `_initialize()` in commit `06a126a9308943f1d8429596b32bdeb06c4a479a`; a fresh asset rebuild is required to verify transform warnings are gone.

- Android export result: run `43843914291` passed static checks, resource import and GDScript test step, installed Godot 4.7.2 Android templates and reached 98% APK export. Signing failed with `java.io.IOException: No space left on device` from `apksigner`; no APK artifact was uploaded. This is a runner storage exhaustion, not a source compile failure. Later Android runs `43844594730` and `43844625538` are queued/in progress; inspect before claiming an APK.

- The `_initialize()` exporter run `43844586730` remained in the monolithic rebuild step for >10 minutes without reaching commit/tests. To make execution timing explicit, `export_mesh.gd` now defers its worker from `_init()` and awaits one `process_frame` before touching Node3D global transforms (commit `ed679fef097e55d75b77e5549a25b58bbbccc156`). Fresh rebuild `43845149369` is queued; verify it exits cleanly and emits no `!is_inside_tree()` warnings before considering this exporter fix complete.

- Android artifact success: run `43844440960` completed all workflow steps, including Godot 4.7.2 import, GDScript tests, Android export, APK verification and artifact upload. Artifact `GreenLand-Android-debug`, ID `14214313001`, size `143,328,395` bytes; run head `57107d571ba51bee6b673c93fa90de5b52d53a8e`. This APK includes the generated 100K owner heroes and runtime gait/rig changes. It is a debug build and has not been installed or FPS-tested on a physical phone. Test log still records the missing `EventBus` compile error in `test_mobile_controls`; the reported 1,732/0 excludes that unloaded case.

- Exporter correction: the deferred SceneTree approach also did not complete promptly. Replaced it with a safer local-hierarchy transform composition in `export_mesh.gd`: the exporter no longer adds the imported model to the SceneTree or calls `global_transform`; it multiplies each mesh's local transforms up to the packed-scene root. This preserves nested transforms while avoiding SceneTree timing entirely. Fresh rebuild `43845558993` (head `200059b4`) is queued; prior deferred run `43845149369` is superseded.

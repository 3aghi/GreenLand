# OWNER DIRECTIVE — PLAYABLE GAME DELIVERY (2026-11-16)

**Priority: P0 / release-blocking. This directive overrides feature expansion and optional polish until a genuinely playable Android build is delivered.**

## Owner's real-device feedback

The owner installed and played the current Android build. It launches and is substantially improved, but the owner explicitly says it is **not yet a properly playable game**. Treat these as confirmed user-observed defects, not hypothetical polish requests:

1. Player characters still look low quality; faces/heads and overall proportions/appearance are poor.
2. Walking animation looks wrong and sometimes behaves inconsistently.
3. Player walking speed is too fast; make normal walking noticeably slower, natural, and controllable. Do not just slow the animation while leaving movement velocity unchanged.
4. In-game mobile buttons/HUD are not the controls/layout/feel expected. Rework the touch interface so controls are clear, correctly sized/spaced, reachable in landscape, and actually invoke the intended gameplay actions.
5. World objects/geometry visibly pass through or intersect other objects in the map. Audit collision, placement, terrain alignment, clipping, z-fighting, and object-grounding. Fix the actual causes rather than hiding symptoms.

The owner says the current game runs and the systems/assets/code are already in the repository. The immediate goal is now to turn that existing work and available art library into a coherent, polished, playable Android game.

## Mandatory project-wide direction for every AI agent

- STOP adding broad new features, speculative systems, bulk assets, or large code-volume targets unless strictly required to fix or complete the playable experience.
- STOP treating successful static checks, headless tests, imports, or APK export as proof that the game is playable.
- Reuse and integrate the existing code, scenes, models, textures, animations, sounds, and licensed asset libraries already in the repository. Do not duplicate assets or replace working systems without evidence.
- Work from the actual current main and current team protocol. Read docs/team/README.md, docs/team/ROSTER.md, docs/team/BOARD.md, relevant design docs, and other agents' logs before editing. Respect ownership boundaries; coordinate shared files and log every change.
- Keep the game offline-first and Android-focused. Preserve existing offline/LAN functionality and save compatibility.
- No agent may claim a real-device fix, FPS result, visual pass, or "playable" status without the specified evidence. If an agent cannot run Godot or a device test, implement carefully, add automated tests where possible, and mark the task WAITING FOR DEVICE VERIFY.
- Avoid regressions. Do not remove existing gameplay features just to make a demo easier.

## Required work, in priority order

### P0-A — Player locomotion and animation
- Measure and tune actual player movement speeds. Establish separate, intentional walk / sprint / crouch (if supported) speeds; make default walking slower and natural.
- Ensure movement velocity, animation travel distance, stride frequency, blend transitions, acceleration/deceleration, stopping, turning, slopes, and direction changes agree.
- Fix intermittent foot sliding, skating, snapping, floating, leg crossing, wrong facing, animation state mismatch, and remote-player locomotion if applicable.
- Inspect the actual player model, skeleton, retargeting, skin weights, materials, face/head proportions, and available higher-quality character assets. Improve the visible character substantially using existing suitable assets; do not accept placeholder-looking faces as final.
- Add tests for speed/state transitions and animation driver behavior.

### P0-B — Mobile HUD and touch controls
- Redesign the in-game HUD for phone landscape, not just the lobby. Make movement joystick, camera look, attack, interact, jump, sprint, mount, skills, and hotbar readable and usable.
- Check safe areas, aspect ratios, different screen sizes, thumb reach, button hitboxes, spacing, overlap, opacity, and keyboard/chat behavior.
- Every visible control must call a real action and provide clear pressed/disabled/cooldown feedback. Remove dead, duplicate, misleading, or decorative controls.
- Verify camera look does not conflict with joystick/buttons; prevent UI touches from also moving/attacking the world.
- Capture screenshots at representative mobile resolutions and add UI/input tests where feasible.

### P0-C — World geometry, collisions, and visual integrity
- Reproduce and inspect objects visibly passing through the map or one another.
- Audit collision layers/masks, physics bodies, shape sizes/origins, transforms, scale, terrain height, chunk seams, spawn placement, navigation, and procedural placement.
- Fix ground penetration, floating objects, intersecting props/buildings, clipping through walls, z-fighting, and objects appearing inside terrain.
- Ensure collision matches visible geometry well enough for the player and creatures; test walking around, jumping, interacting, and entering structures.
- Do not globally disable collisions or simply hide intersecting meshes.

### P0-D — Playable end-to-end vertical slice
Deliver one coherent offline gameplay loop, not disconnected feature demos:
- launch → lobby → select hero → enter world → move/look/interact → gather resources → craft/equip → fight a basic enemy → take damage/heal → save → exit → relaunch → load saved progress.
- Include usable onboarding and clear feedback. Make sure the selected lobby hero is the actual in-world player.
- Ensure camera, collision, HUD, inventory, interaction prompts, and save/load all work together.

### P0-E — Android performance, stability, and release verification
- Profile real bottlenecks; do not guess or optimize unrelated systems. Keep the renderer/mobile settings appropriate for target Android devices.
- Test a representative mid-range phone as well as available emulator/headless checks. The owner has specifically tested on a Galaxy M32-class device previously; use that class as a useful baseline, not as a substitute for actual current-device evidence.
- Check frame pacing, stutters, memory growth, overheating over a sustained session, loading times, touch latency, crashes, and save integrity.
- Export a fresh installable Android APK only after changes are integrated. Run the full test suite and report exact results, but clearly separate CI/headless results from on-device results.

## Definition of DONE — all required

A build is **PLAYABLE / OWNER-READY** only when all of these are true:

1. It launches, reaches gameplay, and can be played for at least 30 minutes without a crash, soft-lock, or game-breaking freeze.
2. Default walking is visibly slower and natural; locomotion and animations remain synchronized.
3. The player character has an acceptable, coherent appearance (especially face/head/body proportions) and no obvious broken rig/skin/animation.
4. Mobile HUD controls are legible, reachable, non-overlapping, responsive, and every visible gameplay button works.
5. No frequent/obvious terrain penetration, floating, object-through-object clipping, or broken collision remains in the tested areas.
6. The vertical slice listed above works end-to-end, including save/reload persistence.
7. Existing core features have no major regressions; CI and automated tests pass.
8. A fresh APK is attached to a successful GitHub Actions run, with device model, Android version, test duration, observed FPS/frame pacing, and known issues documented.
9. The final report distinguishes **CI VERIFIED**, **AUTOMATED TEST VERIFIED**, and **REAL DEVICE VERIFIED**. Never label an untested item verified.

## Team execution / reporting

- Each owner (Cedar, Ember, Atlas, Lyra, Nova, Orion, and any future AI agent) must take only work matching its domain, add concrete tasks to docs/team/BOARD.md, and record files changed, tests run, outcomes, and remaining risks in its own docs/team/logs/<Agent>.md.
- Coordinate dependencies: Atlas owns HUD/layout integration; Quill/controls owner owns input plumbing; Cedar owns world/terrain/dungeon collision and performance; Ember owns player/creature locomotion and animation; Lyra owns character/model/material/animation assets; Nova owns progression/inventory/crafting balance; Orion owns LAN/network/save authority where relevant. Adjust only through the team protocol.
- Prioritize fixing the owner's five reported issues before optional content work. Then integrate the vertical slice and verify the complete Android build.
- Do not promise an ETA as fact. Report measured progress and blockers.

**Owner's final instruction:** The repository already contains substantial code, systems, tests, and graphical resources. The task is not to keep uploading assets or writing code in isolation. The task is to integrate, polish, test, and deliver an actual Android game that the owner can comfortably play.
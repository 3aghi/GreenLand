# Branch status (Cedar, 2026-11-20) — what is on main and what is not

Rule used: files touched by both main and the branch keep main's version; files only the branch touched come in. Then compile + all tests.

| Branch / PR | Status |
|---|---|
| quill/camera-touch-lifecycle-guard (#19) | merged |
| quill/offline-save-streaming-bench (#18) | merged |
| quill/3d-gallery-viewer (#28) | merged (viewer in tools/3d-gallery cannot load private-repo models; use tools/model_viewer) |
| chatgpt/lobby-landscape-backdrop (#1) | merged (no conflicts when applied after main) |
| quill/creature-combat-animation-feedback (#2) | merged; `_process` death countdown re-applied by hand |
| quill/mobile-distance-impostor-lod (#6) | merged; missing icon glyph functions re-applied; its animation_driver / camera_rig changes dropped (main's versions kept) |
| quill/owner-heroes-texture-gait (#7) | only new files came in; main's owner character .glb files kept (branch's textured .glb NOT used) |
| quill/animation-icons-gameplay-expansion (#4) | 9 new client scripts came in (compile, NOT wired into the game, header `# STATUS: PARTIAL`); 3 files that did not compile (equipment_model_factory, rig_diagnostics, world_motion_driver) were dropped — still in the branch history |
| quill/living-world-contracts-expansion (#5) | NOTHING came in: every file it changes is also changed on main (13-map regional model vs main's single connected world). Needs a manual port of the contract/mission-site ideas, if wanted |
| quill/kenney-cc0-model-library (#9), quill/cc0-model-library-expansion (#8) | merged into source_assets/model_library (ignored by Godot via .gdignore). 92 Kenney models use Draco, Godot cannot import them |

New automatic checks: `tools/integration_audit.py` (unconnected content), `tests/cases/test_first_session_bot.gd` (bot plays the first hour: gather, buy first pickaxe, craft, smelt).

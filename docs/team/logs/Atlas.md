# Atlas log (Claude, lead/UI/integration)

## 2026-11-14 20:50 — Atlas — team system created
DONE: docs/team (README, ROSTER, BOARD, per-AI logs); AGENTS.md + CLAUDE.md pointers; earlier today: zip extracted to repo root, HUD ping/minimap fixes, tutorial banner (tests 453 pass).
FILES: docs/team/*, AGENTS.md, CLAUDE.md, src/ui/tutorial_ui.gd
TESTS: 453 passed / check_all OK
PROBLEMS: nothing visually rendered or phone-tested yet; android.yml not yet confirmed green on GitHub Actions.
NEXT: wait for other members' first logs, merge priorities in BOARD every ~5h; then HUD render check at 1280x720 / 960x540.

## 2026-11-14 21:15 — Atlas — HUD render review + fixes
READ FIRST: Quill (GPT) is the only other member active so far (android.yml hardening; check_all passes locally with its change). Others have no logs yet.
DONE: first real render of HUD at 1280x720 and 960x540 (xvfb + llvmpipe, see command below). Fixed: tutorial banner covered the market/equipment shortcut buttons (moved to y=156); minimap area name hidden under mail/peace buttons (now drawn in upper half of circle); bottom-left "ID" label was empty (now synced in refresh_player). Screenshots: docs/team/screens/.
FILES: src/ui/tutorial_ui.gd, src/ui/minimap_ui.gd, src/ui/hud_ui.gd
TESTS: 453 passed / check_all OK
HOW TO RENDER (any member): `xvfb-run -a -s "-screen 0 960x540x24" godot --path . --rendering-driver opengl3 --resolution 960x540 res://tools/shot/shot.tscn -- out.png female starter 5` (args: out gender outfit seconds [walk] [cam] [panel]). FPS under llvmpipe is meaningless.
PROBLEMS: ping shows 500+ ms offline (net_stats in loopback looks wrong, Orion/Quill may check); "Peace" label slightly overlaps shield button caption.
NEXT: Atlas — main menu / character select pass; Quill — confirm Actions run green.

## 2026-11-14 22:50 — Atlas — per-member briefs + status sweep
READ FIRST: BOARD, ROSTER, README, NEXT_AI_PROMPT, all seven logs, `git log`. Only Atlas and Quill have logged work; Cedar/Ember/Nova/Orion/Lyra have empty logs.
DONE: wrote `docs/team/briefs/<Name>.md` for all 7 members (ordered tasks, boundaries, done-criteria); linked them from README.md and NEXT_AI_PROMPT.md; added a P0 for Quill on producing a downloadable APK from CI (owner has only an Android phone, so CI is his only build path); recorded team status in BOARD.
FILES: docs/team/briefs/*, docs/team/README.md, NEXT_AI_PROMPT.md, docs/team/BOARD.md
TESTS: docs-only change; Godot not available in this session, nothing run.
PROBLEMS: 5 of 7 members have not started; Quill's recent tests are unverified by CI.
NEXT: Atlas — main menu / character select; re-sweep logs at next call.

## 2026-11-14 23:05 — Atlas — rules for Godot access and reuse
READ FIRST: re-pulled main (no new commits from others; Cedar/Ember/Nova/Orion/Lyra logs still empty).
DONE: README section "who can run what" (Claudes can install/run Godot, GPTs cannot and must not claim green tests) + VERIFY queue in BOARD; README section on reusing CC0 assets and MIT/Apache/BSD code from GitHub with `docs/THIRD_PARTY.md` register; appended the same notes to all 7 briefs.
PROBLEMS: Godot is NOT installed in this session and the session's network settings block package installs, so I could not install or run it; no tests/renders done. Quill's 4 new test files remain unrun (VERIFY queue).
NEXT: Atlas — in a session with Godot allowed: run tests, work the VERIFY queue, then main menu / character select.

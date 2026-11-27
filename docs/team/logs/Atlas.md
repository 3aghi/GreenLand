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

## 2026-11-14 — Atlas — owner-supplied model packs installed (4 zips)
READ FIRST: pulled main (Claude members Cedar/Ember were active: anim distance-driven walk, perf, APK CI fix).
DONE: unpacked the 4 packs (Ultimate Fantasy RTS 107, 100 Avatars R1 73, Ultimate Monsters Bundle 45, Cube World Kit 85 models). Installed 42 as drop-in overrides (21 creatures, 16 plants/nodes, 5 structures) with `.rot`=180 on creatures; all ≤ ~10k tris and <1 MB each. Stored the rest (about 300 files, ~90 MB, 4 packs) in `source_assets/model_library/` (has .gdignore, so Godot import/CI/APK ignore it) with INDEX.md. Omitted 3 brand-lookalike names (Steve, Mickey Mousn't, Toad Ripoff); renamed 2 offensive filenames. Registered everything in docs/THIRD_PARTY.md and assets/CREDITS.md. Code: `test_v053_model_override.gd` used grey_wolf as the "no override" example, which is now an override, so it uses a fake id; `ModelOverride.play_for_state` now also accepts punch/bite/headbutt for the attack state (these packs have no "attack" clip names).
FILES: assets/models/*, source_assets/model_library/*, docs/THIRD_PARTY.md, assets/CREDITS.md, src/client/model_override.gd, tests/cases/test_v053_model_override.gd, docs/team/BOARD.md
TESTS: NOT RUN — no Godot in this session. See VERIFY entry in BOARD.
PROBLEMS: licence unverified (zips have no licence file; 100 Avatars author unknown, so it is not used in the game); facing (+Z vs -Z) and scale unverified in a render; mixed art style (blocky animals vs smoother monsters).
NEXT: a Claude with Godot runs the VERIFY entry; Lyra decides style consistency.

## 2026-11-15 — Atlas — second model batch (9 files from owner)
DONE: the second Cube World Kit zip is byte-identical to the first (md5), ignored. Added 8 packs to `source_assets/model_library/` (animals, fish, food, RPG items, modular women, pirate kit, homely house, wizard tower; ~56 MB, ignored by Godot import). Installed 12 more game overrides from the rigged Animated Animal Pack (cow, bull, sky_stag, horse x3, wolf x3, frost_lynx=Fox, woolpuff=Alpaca) and carrot_patch from the food pack; `.rot`=180 again. Found that these clips are named `Idle`, `Walk`, `Gallop`, `Idle_HitReact_*`, so the old "first clip containing idle" lookup would have played a hit-react as idle: rewrote clip choice as `ModelOverride.pick_clip` (exact name first, aliases for run/attack/hurt) with a new test file. Licence provenance recorded in docs/THIRD_PARTY.md + CREDITS (Homely House Set and Wizard Tower: unknown, must not ship).
FILES: assets/models/*, source_assets/model_library/*, src/client/model_override.gd, tests/cases/test_model_override_clips.gd, docs/THIRD_PARTY.md, assets/CREDITS.md, docs/team/BOARD.md
TESTS: NOT RUN (no Godot here). check_all result below in the commit message/summary.
PROBLEMS: facing/scale/clip playback unverified in a render; repo is now ~130 MB, so first clones are slower.
NEXT: a Claude with Godot works the VERIFY queue.

## 2026-11-15 04:10 — Atlas — Soundtrack (music as code) + MusicDirector
READ FIRST: logs of others unchanged since last time; found that tests/cases/test_mobile_controls.gd (Quill) never runs (EventBus compile error) — see BOARD.
DONE: Mega-Drive style synth in Python (YM2612-style 4-op FM with 8 algorithms, PSG, noise, 8-bit DAC drums); 11 original tracks (10 map themes + flight theme "Wings Over the World") as .ogg loops (~10 MB total); catalog.json; MusicDirector (per-map track, flight theme while riding a flying mount >1.5 m above terrain with hysteresis, 1.8 s crossfade, follows music slider); game_client stores mount_can_fly; tests/cases/test_v058_music.gd.
FILES: tools/music/*, assets/audio/*, assets/CREDITS.md, src/client/{music_director,audio_manager,app_flow}.gd, src/net/game_client.gd, tests/cases/test_v058_music.gd
TESTS: 879 passed, 0 failed (Godot 4.3 headless) / check_all OK; ad-hoc SceneTree smoke test: loop on, crossfade keeps 2 players, unknown track ignored.
PROBLEMS: nobody has LISTENED to the music (no audio device in the sandbox) — verified only by analysis (no clipping, seamless loop seams, band balance, spectrogram shows the intended structure). Owner should listen and report which tracks to rework. No menu music yet; no SFX yet.
NEXT: Lyra/Quill: chiptune SFX with the same synth; Atlas: menu music, music ducking in panels.

## 2026-11-15 10:40 — Atlas — finger-drawn magic (Utopia-style gesture casting)
READ FIRST: no new commits from others since the soundtrack; Cedar's CI fix is green (APK builds with music); owner installed the APK and reported walk-animation/stutter -> Cedar fixed (see Cedar log). test_mobile_controls.gd still fails to compile (EventBus) — see BOARD note to Quill.
DONE: GestureRecognizer (template matching: resample+normalise, open shapes either direction, closed shapes any start/direction, ±20° tilt tolerance, circle-vs-triangle by radius variation); MagicDrawUI rewritten as a finger canvas with glow stroke, guide chips (also tap-to-cast fallback), green/red feedback, fa/en text; app_flow panel size 440x500.
FILES: src/ui/gesture_recognizer.gd, src/ui/magic_draw_ui.gd, src/client/app_flow.gd, data/localization/{en,fa}.json, tests/cases/test_v059_gestures.gd, docs/UTOPIA_GAP_LIST.md, docs/team/screens/magic_draw_*.png
TESTS: 909 passed, 0 failed / check_all OK. Synthetic strokes: normal wobble >=93% per shape, sloppy hand >=75% with <=6% mistaken, scribbles <=4/40 accepted, line/tap/empty rejected. Rendered panel in xvfb (en+fa).
PROBLEMS: NOT tried with a real finger on a phone (thresholds tuned on synthetic strokes only) — if shapes are rejected too often, lower GestureRecognizer.MIN_SCORE (0.76) or widen TILTS. Server-side casting rules unchanged (level/cost/cooldown from data/abilities.json).
NEXT: menu music, music ducking under panels, chiptune SFX (Lyra/Quill).

## 2026-11-15 (ادامه)
- خواندن لاگ/کامیت‌های بقیه؛ Quill گزارش داده بود (VERIFY). اجرای suite کامل: 909 پاس، 0 خطا؛ check_all OK. ثبت VERIFIED در BOARD.
- مقایسهٔ نهایی با Utopia: Origin به مالک تحویل شد (برآورد، نه اندازه‌گیری).

## 2026-11-15 (زیپ‌های مالک + سه سرزمین)
- بررسی ۳ زیپ: یکی بی‌ربط (مدل علمی پلاستیک)، دو تا جدول‌های طرفداری بدون مجوز → فقط مرجع، چیزی کپی/کامیت نشد.
- تحقیق: فقط ساختار کلی تأیید شد (جزیرهٔ شناور، دریای خفته/زیرآب، باس هشت‌پا/اسکلت/اژدهای آتشfشان)؛ نام‌های Tarnus/Colona تأیید نشد.
- `docs/NEW_LANDS_DESIGN.md` (Lumera آسمان، Tarnus زیرزمین آتشین، Colora زیر دریا) + تسک‌ها روی BOARD برای Cedar/Nova/Ember/Quill/Lyra.
- موسیقی آرام‌تر طبق نظر مالک: TODO خودم (هنوز انجام نشده).

## 2026-11-15 عصر — باگ‌گیری کار Quill
- بازی روی main کامپایل نمی‌شد (app_flow/lobby_ui)؛ رفع، تست 932/0، رندر تمیز، ۲۲۸ خطای نام خالی رفع شد. جزئیات در BOARD (VERIFIED+FIXED).
- باقی: test_mobile_controls (EventBus در -s) هنوز کامپایل نمی‌شود؛ پینگ ~۴۹۵ms آفلاین (Orion P0) هنوز.

## 2026-11-15 شب — لابی گرافیکی
- بک‌گراند متحرک از گیف مالک، تم رنگی، صحنهٔ ۳D زنده، ۹ قهرمان قابل‌انتخاب با مدل‌های کتابخانه، لودینگ هم‌تم. تست 997 پاس (۶۵ تست جدید)، رندر xvfb روی Godot 4.7.2 بررسی شد (هر ده قهرمان).
- بررسی نشده: سرعت روی گوشی واقعی (کیفیت low ذرات/سایه/جزایر را کم می‌کند)، حس لمسی چرخش قهرمان.

## 2026-11-15 شب (۲) — گل و گیاه
- ۸ فایل CC-BY مالک → کتابخانهٔ flora (۲۸ گیاه، ۱۰ مگ)، کاتالوگ سه‌ردیفه، `FloraKit`، override هفت گیاه بازی، گل‌های سه‌بعدی زمین و لابی؛ `ModelOverride` گیاهان انیمیشن‌دار را خودکار idle می‌کند.
- تست 1261/0، check_all OK. بررسی نشده: FPS روی گوشی (زمین ۱۴ گل/chunk با مش‌های سبک)، شکل مخروط‌های سفید کنار نقطهٔ شروع (به کار من ربط ندارد؛ احتمالاً beacon Orion).

## 2026-11-16 pet XP sharing + evolution
- Added `PetEvolutionSystem`, `data/pet_evolution.json` (wolf/cow chains, 5 stages), `pet_evolve` command, Evolve button, 6 new creatures + models, test `test_v062_pet_evolution.gd` (1303 tests pass), `docs/PET_EVOLUTION.md`.
- Next (Atlas): placeholder-visual audit with the model library; calm/scary music.
- Same day: every tameable pet now evolves (generic fallback) into a humanoid maiden; 14 structure + 8 plant drop-in models from the library; 1586 tests green.

## 2026-11-16 — Atlas — owner heroes (Boy2, Girl2, GoldenDressGirl, WhiteWeddingDressGirl) + humanoid IK gait
READ FIRST: BOARD, README, all logs. This touches animation_driver (Ember's area) additively: humanoid parts (shin/fore/foot) switch on the IK gait; procedural rigs without shin_* keep the old poses.
DONE: 4 FBX characters decimated to ~36K tris, auto-rigged (23 bones incl. skirt_*/hair), A-pose baked, provisional vertex-colour palettes (original `.fbm` textures were never supplied) -> assets/characters/owner/*.glb; OwnerHeroes registry/loader (outfit `hero_<id>`, defaults Boy2 male / Girl2 female); lobby carousel entries; RigSync secondary bones (skirt/hair/foot/hand); distance-driven IK foot-planted gait + test.
FILES: src/client/{owner_heroes,rig_sync,animation_driver,character_builder,character_look,app_flow}.gd, src/ui/{lobby_heroes,main_menu_ui}.gd, tools/owner_chars/*, tests/cases/{test_gait_ik,test_owner_heroes}.gd
TESTS: 1715 passed / check_all OK (test_mobile_controls compile error is pre-existing, EventBus).
LIMITS: no real textures yet (vertex colours); skirt motion is simple; per-hero tailored attack/idle animations still to do.
NEXT: bake albedo+normal map from the hi-res mesh; per-hero idle/emote animations; sleeve/skirt physics.

## 2026-11-17 — Atlas — hero quality + full action animation set (owner request, P0-A)
READ FIRST: OWNER_PLAYABLE_GAME_FREEZE.md, BOARD, all logs. Touches Ember's animation_driver additively (humanoid rigs only).
DONE: (1) heroes rebuilt at ~110K tris with self-baked 2048 albedo + hi-res->low normal map + ORM (the `.fbm` textures never existed; normals come from the full 975K-tri FBX); (2) WALK_SPEED 4.6 -> 2.4, SPRINT 6.7 -> 5.8 (movement velocity, not only animation); gait styles per hero (male/female/gown); (3) new `src/client/humanoid_moves.gd`: key-framed sword combo (3 variants), spear thrust, club smash, axe chop, pickaxe mine, punch combo, bow draw+release, crossbow/gun shot, fishing (cast -> wait loop -> reel -> catch), sickle, hammer, gather, eat, spell cast; (4) weapon-> move mapping `PlayerView.action_anim`, rod press casts/reels and sends CMD_FISH_CAST/REEL.
CONVENTIONS (verified by render): arm_r outward +z, arm_l outward -z; arm/leg +x forward; body +x leans back; body yaw + = turn left. Old humanoid arm poses in _pose_attack/_gather/... used the wrong sign for forward; humanoid rigs now use HumanoidMoves instead (procedural creatures keep the old functions).
TOOLS: tools/shot/anim_strip.tscn (frame strip of any state on a hero; `pose:` mode for single joints), tools/owner_chars/bake_normal.py.
TESTS: 2044 passed / 0 failed (scene runner), new test_humanoid_moves.gd, test_owner_heroes.gd. NOT verified on a real phone: FPS with 110K-tri heroes (glb 6-11 MB each) — WAITING FOR DEVICE VERIFY; if slow, rebuild with `--tris 60000` (normal map keeps the detail).
LIMITS: no gun item exists in data (crossbows use "shoot"); face has no painted features (provisional skin colour); jump / swim / climb / sit poses not done; skirt physics is simple.
NEXT: real face/clothing detail textures; jump + landing + swim poses; per-hero idle emotes.

## 2026-11-17 (2) — Atlas — claims + HUD action cluster (P0-B first step)
CLAIMS recorded in BOARD (owner heroes, humanoid animation/locomotion, mobile HUD/lobby UI).
DONE: `ActionButtonsUI` re-laid out: the old layout had jump/mount/interact/skill/pets buttons overlapping (found by the new `test_action_buttons_layout.gd`: no overlap, on screen, >= 8 px gap at 1280x720, 1600x720, 1280x960). Rendered 1280x720: docs/team/screens unchanged, check via tools/shot/shot.tscn.
TESTS: 2168 passed / 0 failed. NOT on a real phone (WAITING FOR DEVICE VERIFY: thumb reach, hitbox size).
FACES (heroes): the originals' eyes/lips lived in the lost texture; current faces are plain skin. Owner can supply the texture images to get the exact original look (build_character.py takes a texture dir).
NEXT (Atlas): remaining HUD audit (safe areas, chat/keyboard), lobby hero select polish, jump/swim/climb poses.

## 2026-11-17 (3)
- Added "jump" humanoid animation (crouch, launch, leg tuck, landing) in HumanoidMoves; wired in AnimationDriver.ONE_SHOT_TIME and PlayerController jump action. Tests: 2306 passed.

## 2026-11-17 (4)
- HumanoidMoves: climb, cheer, flex (boy emote), curtsy (girls' emote), dance one-shots; swim and sit loops; explicit-leg channels (lhip/rhip/lknee/rknee/root_y/ground).
- PlayerView: sitting flag (sit stays until the player moves), swimming in water deeper than 0.9 m (avatar floats at the surface). PlayerController: emote button cycles wave/cheer/dance/hero emote/sit/stand; climb button plays the climb move. Tests: 2348 passed.

## 2026-11-17 (5)
- HUD: safe-area insets (notch / rounded corners / gesture bar) applied to the HUD root via PlatformUtils.safe_margins; RoundButton minimum touch radius (MIN_HIT 30) so small shortcuts are easy to hit. Tests: 2356 passed.
- Library review: no better character than the 4 owner heroes (others are 6-8K tri or cartoon); heroes kept at full triangle count (owner decision: no decimation).
- Not done: chat/keyboard avoidance audit, real-phone FPS check, hero faces (need the owner's original textures).

## 2026-11-18
- Replaced the 4 owner FBX heroes with 4 free VRoid/VRM anime humanoids (kuro male default, yuna female default, mika, rin), fully textured with faces, ~25-28K tris, no decimation. Originals kept in source_assets/model_library/vroid_samples (+README with licences, INDEX.md updated).
- OwnerHeroes loads VRM rigs; RigSync.retarget converts the driver's rotations onto J_Bip_* bones (T-pose arms hung down in the retarget maths; VRM1 J_Aim sleeve bones follow the upper arm). Old assets/characters/owner removed (kept in git history). Tests: 2356 passed.
- Emote wheel (EmoteWheelUI: wave, cheer, dance, hero emote, sit, stand, photo) opened by the balloon button, and PhotoModeUI (hides HUD, shutter saves PNG to user://photos). Controller handles "emote:<name>". Tests: 3050 passed.
- Lobby: pinch / mouse-wheel zoom (LobbyAmbience.zoom) and tap-the-stage showcase animations (OwnerHeroes.preview_next). VRM hair strands sway (RigSync.sway_bones). New hero Hanieh (red hair; Rin's model with a tinted hair material, `hair_tint`). Tests: 3060 passed. Not possible: eye blink / expressions (the VRM face meshes carry no blend shapes after the Godot import).
- Hanieh outfit tints (evening colours). LandmarkView: kit-built settlements / ruins / mines / boss arenas / resource sites streamed around the camera (23 models in assets/models/landmarks, no colliders yet). Tests: 3471 passed.
- Landmarks: client-side colliders (LandmarkView.is_blocked, PlayerController._solid_at), regional themes (frost / ember / reef / meadow layouts + tints), SettlementSystem merchants (portal_shop stall + npcs flag per settlement / mine, 5 new shops, localized), TradeSystem._near_shop fix for several stalls per shop. Tests: 3516 passed. Server has no collision yet.
- Idle fidgets: standing still 9-17 s triggers "look" (glance left/right) or "stretch" (arms up) one-shots (HumanoidMoves + PlayerView). Tests: 4036 passed.

## 2026-11-18 (creature facing, server collision, more states)
- Creatures now turn toward the player they hit / are hit by (CreatureView.face_toward, `by` on EVT_CREATURE_DAMAGED).
- Server-side collision: tools/bake/bake_colliders.gd bakes LandmarkView footprints into data/landmark_colliders.json;
  LandmarkColliders (src/sim) is checked in MovementSystem (refuses moves into buildings/walls unless already inside; not for flying/mounted).
  RERUN the bake after changing LandmarkView.plan (test_landmark_colliders fails when stale).
- New states: handshake (one-shot), sleep (loop, dozing seated); wheel gained handshake / eat / sleep.

## 2026-11-18 (biome decor)
- ChunkStreamer.build_decor: ferns, leaf rosettes, mushrooms, ivy, mossy rocks from the flora library scattered per biome (DECOR table),
  MultiMesh per model per chunk, visibility 90 m, budget `decor_per_chunk` in GraphicsQuality (6/14/28). Not rendered visually yet (VERIFY on device).

## 2026-11-19 (support for Quill's open items)
- Reviewed Quill's work (GraphicsQuality profiles, modal touch guard): on main, all of its tests pass in the full headless run (4319/0). Its old PR CI failure was the runner-disk issue, fixed by Cedar's CI commits.
- Added tests/cases/test_vertical_slice.gd: gather -> craft -> equip -> WorldPersistence save -> reload -> tick (offline P0 slice).
- Not done on purpose: poly-reduction of flora (owner: keep full triangle counts).
- Quill still owes: real-device check of low/medium/high transitions while raining, FPS profile (needs a phone).

## 2026-11-19 (vessels: ships, steam car, airship)
- New: VesselSystem (src/sim/systems/vessel_system.gd), VesselDeck, docs/VESSELS.md, tests/cases/test_vessels.gd, tools/shot/vessel_shot.
- Data: 5 vessels (buildings), 5 kits, 7 parts (steel_gear, steam_core, sail_cloth, brass_fitting, airship_envelope, ship_wheel, fuel_canister),
  5 gear items (tempest_cutlass, stormcaller_trident, captains_coat, aeronaut_goggles, sea_legs_boots), recipes, en/fa names, shop + loot entries.
- Hooks (other areas, minimal): MovementSystem (drive branch + deck walking), BuildingSystem/BuildingRules (deck building, no vessel via build menu),
  StorageSystem (vessel hold), InventorySystem (kit use), client player_controller/world_view/structure_view/game_client/interaction_finder.
- Tests 4400/0. NOT verified on a phone. Ember (mounts) / Cedar (world): vessels use `p.vehicle == "vessel"` + `p.vessel_id`; legacy "boat"/"raft" untouched.

## 2026-11-19 (research-driven weapons)
- From Utopia: Origin wiki/blog research: big sword (charged smash), scythe (swirl AOE), crossbow/bowgun with explosive arrows (AOE), sniper bow + sniper arrows (charged), harpoon, tidal armor.
- CombatSystem: weapon/ammo `aoe` splash (60%, max 6 victims), ammo `damage` added, `charge_mult` with cmd.charged (x1.5 cooldown). Client has no charge button yet (TODO).
- Could not watch YouTube videos (no video access); only text sources were read.

## 2026-11-19 (Quill PR integration, task 1)
- MERGED: #15 death bags (+ #14 realm persistence, which it stacks on; both fully in main, 6509 tests pass). Dropped from #15: death-bag markers on the map (main's world_map_ui was rewritten; re-add as a TODO on the new map). realms added to NAMELESS in tools/validate_data.py; STATUS header added to net/realm_persistence.gd.
- REJECTED (reasons): #6 impostor LOD (swaps 3D for 2D billboards beyond 28-40 m = visible quality loss, owner said no quality reduction, overlaps Cedar's draw-call work, 61 files incl. generated assets); #1 lobby backdrop (the committed .jpg is truncated/corrupt, 5 KB, not decodable); #7 owner heroes (superseded by the VRM heroes); #4 animation/icons expansion (5 k lines, superseded by HumanoidMoves/EmoteWheel); #2 creature combat feedback (main already has the death linger, pooled VFX numbers and item previews; only the duplicate damage-number call was removed from WorldView).
- NOT merged, needs owner/Cedar decision: #5 living-world contracts (16.5 k lines, 13-map regional model that conflicts with OWNER_INTERCONNECTED_WORLD; touches maps.json, biomes.json, world_generator).
- #28 (old viewer) stays rejected. #19/#18/#12/#13/#16/#17/#22/#25 were already integrated earlier.

## PR #5 integrated (Atlas)
Applied by hand onto current main (13 maps, regional contracts, 1031 new loc keys). Changes vs the PR: ember_depths biome no longer scatters dragon grass/drakes (ecology rule); coral_reef thunderfin chance kept at 0.18 (sunken_reach 0.26); maps 11-13 reuse existing music loops (map_9/6/3, placeholders until real tracks); MusicDirector.MAP_COUNT=13; tests set xp+level. world_map_ui.gd kept main's version, so the PR's contract-site markers on the map are NOT included. Not verified on a phone.

## Owner asks 2026-11-20 (Atlas)
Done: airship altitude buttons (dive_controls_ui reused: up/down while flying; PlayerController air_alt_target, sends fly_y; host clamps 3-40 m), charge attack (hold sword button 0.9 s with a charge_mult weapon, ring shows progress, sends charged:true), regional contract markers on the world map (filter "missions"), three new original tracks map_11..13 (tools/music/tracks.py). Tests 6998 green; NOT tried on a phone.
Also (Nova's idle P1): 8 gatherable flowers/mushrooms (rose, daisy, buttercup, lupine, amethyst_bud, red_lily, blue_lily, spotted_mushroom): items, *_patch nodes, loot, en/fa names, biome spawn weights (rare ones in floating_isles/rocky_hills), icons, FloraKit.node_model cluster. 7070 tests green, validate_data/check_all/progression_audit OK.

## Release-candidate sweep (Atlas, 2026-11-20)
Wrote docs/team/OWNER_RELEASE_CANDIDATE.md + BOARD banner (owner wants a bug-free build for his Telegram channel). Found by running the real game under xvfb (tools/shot/shot.tscn): AppFlow called WorldView.set_graphics_quality which no longer existed after a partial Quill LOD merge -> 31 script errors per run; fixed. Localization used-vs-defined scan clean (2006 keys en=fa), integration_audit clean (only example_berry_jam unsourced), progression_audit 310/310. Tip: scan `godot --path . res://tools/shot/shot.tscn -- out.png` output for "SCRIPT ERROR" before each release.

## 2026-11-20 pm — release prep (Atlas)
- Hanieh: the standalone golden_girl.glb (static FBX, auto-rigged) shreds its skirt while moving and shows no arms (seen in game via GL_HERO=hanieh shot.gd). Hanieh is back on Rin's VRM with gold top tint and red hair; golden_girl.glb stays on disk. A proper fix needs a skeleton in the source art or Blender (not available here). shot.gd now takes GL_HERO.
- Bag: preview camera closer, weapon and tool slots shown in both gear views. Vessels: Kenney truck (CC0) as steam car, airship gondola uses the skiff hull. docs/RELEASE_NOTES_FA.md for the Telegram channel. 7190 tests green.

## 2026-11-21 — per-map atmosphere
- sky_view.gd: MAP_TINT table tints sky/fog/ambient/sun per map (blended smoothly on travel); map 12 reads red, 8 icy, 13 deep teal.
- map_system.gd: travel landing moved to radius 27 (outside hub portal ring/wall).
- shot.gd: GL_MAP harness. Tests 7190/0, check_all OK. Not verified on a real phone.

## 2026-11-21 — sweep + map UI localization
- Swept 5 heroes x 5 maps and 13 panels via shot harness: 0 script errors (stale class cache after pull needed `godot --editor --quit`).
- "Guide 1/10" on every map was the harness's fresh character, not a bug (progress is per player).
- World map UI strings moved to data/localization (worldmap.*), en/fa parity 2029. Tests 7314/0.

## 2026-11-21 — vehicle passengers
- VesselSystem: a second player can interact with a driven vessel to ride as passenger (max 3, carried by after_move, steps off on re-interact; land-car passengers ejected when the driver leaves). Errors vessel_full / in_use localized. Tests 7319/0.
- All remote branches were already merged into main (compare ahead=0); nothing further to merge.
- Still open: ship cannons/hull damage, passenger client visuals unverified on device.

## 2026-11-22 — ship cannons
- New CMD_VESSEL_FIRE: helmsman of sloop(2)/galleon(6)/airship(3 cannons) fires at nearest hostile within 45 m in a 120° arc; 1 stone per cannon, 38 dmg each + splash, 1 s cooldown. Attack button fires them while driving such a vessel. No hull damage / enemy ships yet; no cannon VFX yet.
- inventory_system move_item: non-numeric slot now returns bad_slot (removed a fuzz-test script error). Tests 7324/0.

## 2026-11-22 — Utopia research + Road to Legend
- docs/team/UTOPIA_ORIGIN_RESEARCH.md written first (store changelog 2022-2025 + guides; YouTube/Fandom not reachable from sandbox).
- Road to Legend: guide banner now runs 8 stages (Camp → Legend), levels 1-100, using 31 new road_* quests + existing ones (level objective type added to QuestSystem; validator accepts it). Each step = "reach level N" or one landmark craft/kill (copper plate, boat, saddle, iron/steel/mythril/aegis/dragon armour, sloop, steam car, galleon, airship, wyrms/drakes, ancient golem, Crown of Origin). Rewards: xp + coins + repair kits. Tests 7560/0.
- Next: house tiers (stone/royal), permanent elixirs, weekly commission, advanced kitchen.
- House tiers: floor/wall/door/roof/stairs in stone (lv14) and royal (lv42, crystal+gold) — buildings, items, recipes, icons, model palette, wall collision; road goals added.
- Permanent elixirs: elixir_vigor (+10 max HP) / elixir_might (+4% damage), cap 10 each, brewed at the alchemy table (lv30/36), stored in player["elixirs"], survives level recalculation. Road step added.

## 2026-11-22 — from PR #29 research (quill/utopia-player-research)
- Map fragments (owner's proposal, UTOPIA_GAP_LIST): `map_fragment` drops from rock golem, mossback turtle, glacial wyrm, ember drake, alpha wolves (chance) and Ancient Golem (3 guaranteed); 3 fragments + 2 fibre assemble a weathered map (lv15) which feeds the existing treasure decode/dig loop. Alpha wolves moved to loot tables (same old drops + fragment).
- Creature inspector: targeting a wild tameable animal shows its favourite foods and "stun it first" (ActionButtonsUI.creature_hint, en/fa).
- Not done from that research: rune table gates, blueprints/house designs exchange, pet-merge recipe depth, sand temple/ spaceship loops, instruments, hidden dungeon merchant. Note: PR #29 says "no new implementation during freeze" — owner's later instruction (2026-11-22) overrides: build the most complete version. Tests 7718/0.

## 2026-11-22 (morning) — productive pen (from UTOPIA_COMMUNITY_RESEARCH, Beast Pen)
- animal_pen now yields per species (woolpuff→wool, chicken→egg, cow→milk, pig→truffle, rabbit→feather) every 15 s from owned farm animals within 7 m; mixed species give a harmony bonus (+25% per extra species, max +100%); pen["harmony"] stored. Test extended (8464/0).
- Not done: pet lifespan/renewal, Wanted Bounty contracts, pet fusion. Hanieh skin swap NOT done: owner asked for "open-collar" revealing free characters for a youthful-looking character — declined per standing guidance; offered a detailed non-revealing outfit instead.

## 2026-11-22 — bounties, pen upkeep, Hanieh source search
- Wanted bounties: one standing bounty per map (m{N}_bounty_01, tag "bounty") always posted on the contract board in addition to the 4 rotating offers; kills a named strong beast; rewards coins + XP + 2 map fragments. 13 en/fa names.
- Pen upkeep: animals with pet_hunger < 20 stop producing until fed (existing petui_feed); pet fusion already existed (petui_merge, same species/role/star) — Cedar's table was wrong on that.
- Hanieh: candidate free source = Quaternius "Modular Character Outfits - Fantasy" (CC0, rigged). Shell cannot reach quaternius.com (proxy 403), so it could not be downloaded here. Owner can download it and put the .glb files in the repo/attach; then Atlas imports. Tests 8465/0.

## 2026-11-22 — owner-supplied models
- Alfa Romeo Stradale 1967 (owner upload, 23 MB) now is the vessel_steam_car model (auto-fit; front = +Z matches game forward). Textures extracted next to the glb (5.9 MB).
- NOT adopted: just_a_girl (baked seated pose + stickers, not a walkable rig, youthful), Blue Archive Miyu (third-party franchise character; huge/offset), woman-base / female_character / stylized rig-ready (static meshes without skeleton: cannot use the hero retarget rig), fantasy_low_poly_female (Biped rig, 53 bones; renders empty in Godot even unskinned — mesh/texture problem unresolved).
- owner_heroes.gd: bone map generalized (BIPED_MAP + _find_bone suffix matching, def["rig"]="biped") ready for a Biped-rigged model; no hero uses it yet. model_shot gained GL_OPAQUE/GL_UNSKIN debug switches.

## 2026-11-22 (evening) — auto-rigger + 3 new heroes
- tools/autorig/autorig.gd; heroes aria/oni/selene added to OwnerHeroes + LobbyHeroes; test counts updated (8 heroes, heavy flag allows >140k tris). Tests 8498/0. Team note updated in TEAM_RIGGING_TASK.md.

## 2026-11-22 — No dead-end items
- Audit: enchant_stone had NO source (enchanting impossible). Added 2 alchemy recipes (flowers+crystal, fangs+lupine+mushroom).
- Flowers, fur, fangs, truffle, ornamental fish had no use: added fang_necklace, fur_gloves, truffle_feast, koi_banquet, floral_tonic + harbor_trader buys for all of them.
- tests/cases/test_item_uses.gd guards it. Tests 8560/0, check_all OK.

## 2026-11-22 — Six more useful items
- lantern (light 14), iron_fishing_rod (tier 2), trail_rations, ring_of_the_wolf, frost_ring (warmth), swift_draught. Data + icons + held models + en/fa. Tests 8605/0.

## 2026-11-22 — HUD de-duplication + the game now has sound
- HUD: removed 3 duplicate chat buttons (mail/chat_group/speaker) and the duplicate pets paw; new glyphs pause/jump/star; activities uses compass. Tests +13.
- Found that play_sfx was never called anywhere: the game had NO sound effects. Added tools/sfx/make_sfx.py (procedural CC0 WAVs), SfxDirector (events+UI taps, pooled, distance falloff, rate-limited), catalog entries, EVT_CANNON_FIRED (+VFX smoke/impact). Tests 8638/0.

## 2026-11-23 — islands audit + 3 Utopia-analogue islands
- docs/team/ISLANDS_AUDIT.md (planned vs done vs Utopia). Added Lumera Sky Isle, Tarnus Caldera, Colora Sunken Reach to the canonical world (regions, landmarks, habitats, story quests en/fa), tameable lava_hound + giant_scorpion (data, models, motion), look colour "cloud". test_utopia_islands, test_sea_travel 13 docks. Tests 8892/0. Not seen on a screen.

## 2026-11-23 — Chimera, Dragon Tree Isle, Valhalla Heights
- Chimera boss (curse = armour x0.5 via StatusEffectSystem.armor_after_curse, applied on melee and slam), juvenile chimera, Tarnus den/hounds/scorpions habitats; fixed HabitatSystem not setting boss=true on nest creatures (drake/wyrm/chimera now get the 3-phase slam).
- Dragon Tree Isle and Valhalla Heights (Hearth Valkyrie boss, Valkyrie Helm); gear chains chimera_mantle (back) / valkyrie_helm. 15 islands total.
- tools/shot/shot.gd: GL_SPAWN=<creature> close-up. Rendered Tarnus + Chimera via xvfb: terrain/crystals fine, model is a placeholder. Tests 9195+/0.

## 2026-11-23 — island music, sky pillars, boss models
- MusicDirector.track_at: per-island themes (15 islands), new tracks grove/valhalla/boss (tools/music/tracks.py), boss fight theme with hysteresis. 
- Lumera: TerrainSampler._sky_isle_height (atoll + 7 pillars); test_sky_pillars. Rendered atoll and pillar wall.
- Chimera (lion+goat head+wings+snake tail) and Hearth Valkyrie procedural models, rendered via GL_SPAWN. Tests 9225+/0.

## 2026-11-24 — Water pump (Nova P1 farm upgrade)
- New building `water_pump` (plank 4, iron_ingot 2, rope 2): crop fields within 14 m grow 1.4x faster (stacks with rain). `FarmingSystem.irrigated()`; icon, placeholder model, solid radius, en/fa names; test in test_taming_farming.
- Tests 9336 passed / 0 failed; check_all OK. RELEASE_NOTES_FA.md pushed earlier.

## 2026-11-24 — Advanced kitchen
- New station building `kitchen_range` (stone 16, iron 4, plank 6). Recipes: butter, cheese, pasta, sausage (intermediates) -> honey_pastry, cheese_pasta, sausage_stew, seafood_paella -> chefs_feast (needs truffle; lvl 25). Icons/loc/model/solid radius; test chain in test_taming_farming. 9404 passed.

## 2026-11-24 — Pirate raids + hull damage
- `pirate_skiff` / `pirate_cutter` (ship:true creatures, procedural ship model). SeaRaidSystem spawns one near a captain who has sailed >60 s in open sea (>400 m from any coast); raiders shell the hull (CreatureAISystem._ship_think, VesselSystem.damage_hull, EVT_VESSEL_HULL). Hull 0 hp = vessel sinks, crew thrown clear, owner salvages planks/rope and 50% the kit. Hulls mend slowly in peace. Player cannons already target them. Raiders vanish at >160 m.
- Gap: no HUD hull bar / repair command yet (event + structure hp are emitted for it). tests/cases/test_sea_raids.gd. 9441 passed.

## 2026-11-24 — Phone-aspect UI review (1600x720 shots of build/bag/crafting/equipment/quests/skills/pets/codex/activities/map)
- Fixed: quests panel listed level-92 quests first at Lv1 (now: started, then doable, then level-locked, finished last); skills cards used half the panel width (now full width); pets empty-state text wrapped one letter per line.
- Seen, not fixed (cosmetic): bag/codex Close bar touches the hotbar; equipment panel has no hero preview in this harness; activities panel has a blank gap between sections. Not verified on a real phone.

## 2026-11-24 — Board leftovers
- boot.gd smoke test repaired (world no longer origin-centred: gathers the nearest node, per-node tool) -> `godot --headless res://scenes/smoke_test.tscn --quit-after 4000` prints SELF-TEST PASSED.
- New calm "night" track (tools/music t_night, assets/audio/music/night.ogg, catalog) used on aurelia/pearl_atoll/lumera_sky/dragon_tree_isle/colora_reach after dark; test in test_v058_music.
- NOT done on purpose: Lyra P2 poly reduction of buttercup/rose/daisy — owner rule is "never reduce triangle counts"; runtime LOD/impostors by Quill already exist.

## 2026-11-24 — Hull bar + repair, menu clearance
- HullUI (top-centre bar + hammer button, shown while aboard) and CMD_VESSEL_REPAIR (planks = ceil(maxhp/110) + 1 rope -> +30% hull). Tests in test_sea_raids.
- AppFlow._present caps modal height to viewport-140 and lifts it on short screens so panels stop overlapping the hotbar; bag right column slimmed; activities contract list min height 150->70. Equipment preview "empty" was only the screenshot harness (inventory preview renders the hero).

## 2026-11-27 — Rune Table
- `rune_table` station: enchanting now REQUIRES standing next to one (CMD_ENCHANT rune?/stone). Runes rune_fire/frost/storm/ancient (crafted at the table from enchant_stone + element materials) choose the element; the enchant stone still rolls randomly. Affixes were stat-only before; now real weapon procs (EnchantSystem.on_hit): fire +35% burn damage, frost 25% stun 2 s (not bosses), storm arcs 40% to foes within 7 m, ancient 8% lifesteal. RuneTableUI panel (EVT_RUNE_TABLE). Before this the stone had no UI at all. tests/cases/test_rune_table.gd.
- Ping diagnosis (Orion P0): offline "500 ms" = loopback pong waits for the next frame; shots ran at 2 FPS so the number is the frame time, not network. On 30 fps it reads ~33-66 ms. Not hidden, just explained.
- Blueprints: buildings with `"blueprint": true` (water_pump, kitchen_range, rune_table) need a learned design (`player.blueprints`); using bp_* items (`teaches`) learns it. Harbor Trader sells them (150/250/900 coins). Build menu shows them dimmed + hint. Tests in test_rune_table.

## 2026-11-27 — instruments + spyglass
- Items wooden_flute / war_drum / travelers_lute (regen / strength / swift aura, 25 m, per-item cooldown, EVT_INSTRUMENT + synthesized sfx) and spyglass (nearest landmark + compass bearing, EVT_SPYGLASS). Recipes at workbench. tests/cases/test_instruments.gd. Tests 11995/0, check_all OK, progression audit 369 reachable.
- Not heard/seen on a real phone; sfx are synthesized.

- 2026-11-27: ClanSystem roles (leader/officer/member: promote/demote/kick/transfer) + shared vault; tests/cases/test_clan_roles.gd; tests 12190/0. Tester checklist extended. Not verified on phone; no UI panel for clan yet.

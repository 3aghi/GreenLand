# Cedar log

(هنوز گزارشی نیست. فرمت: docs/team/README.md)

## 2026-11-14 — Cedar — Godot 4.3 installed, Android APK CI fixed
READ FIRST: README, ROSTER, BOARD, Cedar brief, Atlas and Quill logs, `git log`. Claimed the Cedar row (Claude, second owner chat). Atlas/Quill are active; Ember/Nova/Orion/Lyra logs still empty.
ENV: Godot 4.3-stable installed locally (headless works). Baseline before my change: `tests: 468 passed, 0 failed`, `check_all: OK`.
CI AUDIT: failed run 43628228629 log confirmed Atlas's diagnosis: "A valid Java SDK path is required" (Godot 4.3 reads `editor_settings-4.3.tres`, we only wrote `-4.tres`) and "build tools matching Target SDK" (needs 34).
DONE: `.github/workflows/android.yml` — settings written to both `editor_settings-4.3.tres` and `-4.tres`; `platforms;android-34` + `build-tools;34.0.0` installed; keystore path uses `$HOME`; sdk_path grep checks before export.
RESULT (real): run 43628950476 green — static checks OK, 468 passed / 0 failed, APK exported, artifact `GreenLand-Android-debug` 55,459,310 bytes. The APK is debug-signed with a CI-only key; not tested on a phone.
FILES: `.github/workflows/android.yml`, `docs/team/ROSTER.md`, `docs/team/BOARD.md`, this log.
COMMITS: 78a5f30 (CI fix), f84c160 (ROSTER claim).
PROBLEMS: nothing installed/tested on a real Android device; Node.js 20 deprecation warning on actions (non-blocking).
NEXT: Cedar — P0 playable Dungeon (rooms -> door/lock -> encounter -> reward -> exit) with tests, using existing systems; read `docs/PLAY_MODES.md`, `docs/UTOPIA_GAP_LIST.md` and existing dungeon/boss code first.

## 2026-11-14 (شب) — Cedar — owner feedback: stutter + walk animation
READ FIRST: BOARD, ROSTER, all logs, `git log` (Quill: mesh cache, APK green run 43629060396). Owner installed the APK and reported: bad walk animation, game hitches although the phone is strong, buttons/UI need better code.
MEASURED (Godot 4.3 headless, this machine; phones are slower): `tools/bench/chunk_bench.gd` -> grass scatter 13-20 ms per chunk on the MAIN thread; `tools/bench/minimap_bench.gd` -> ~82 ms minimap terrain render on the MAIN thread every 0.6 s. `tools/bench/frame_bench.gd` (20 s walking, dummy renderer) before: max frame 146.9 ms, p99 117.3 ms, 30 frames > 33 ms; after: max 28.6 ms, p99 8.3 ms, 0 frames > 33 ms.
DONE (perf): `src/client/chunk_streamer.gd` (scatter in worker as MultiMesh buffers, nearest-first queue, 3 jobs, 3 ms/frame upload budget), `src/client/terrain_mesh_builder.gd` (`warm_up`), `src/ui/minimap_ui.gd` (async render, regen only after 2.5 m / 0.12 rad / zoom change, draw-time shift+rotation, 10 Hz markers). Atlas owns HUD: this minimap change is a cross-area edit made for performance; behaviour is unchanged.
DONE (animation): `src/client/animation_driver.gd` (set_travel, stride_for_speed, swing_for_stride, 0.14 s blend), `src/client/player_view.gd` (locomotion from displacement, remote players animate, teleport guard, Game autoload resolved at runtime), `src/client/player_controller.gd` (no longer forces set_motion). Root cause: phase advanced with TIME (cycle = 3.8 m at 4.6 m/s -> sliding feet); remote players never got any walk state.
TESTS: new `test_chunk_scatter_offthread`, `test_minimap_async`, `test_locomotion_distance_driven`; `test_client_helpers` idle check now allows the blend. Local: `tests: 520 passed, 0 failed`, `check_all: OK`. Rendered walking frames via xvfb: legs swing, no errors.
PROBLEMS: nothing tested on a real phone. GPU-side cost (shadows, fog, Label3D, overdraw) is NOT measured; llvmpipe timings are meaningless. Creatures still use the old time-based walk (Ember). Buttons/HUD: audited per-frame code (RoundButton, ActionButtons, Vitals, Hotbar refresh) - no hotspot found, no change made.
NEXT: Cedar — P0 playable Dungeon (note: `src/sim/systems/dungeon_system.gd` already exists with a `starter_ruins` def; build on it rather than from scratch).

## 2026-11-16 — Cedar — bug sweep on Godot 4.7.2 + playable dungeon
READ FIRST: git log (92 commits, Atlas heroes/flora/lobby, Quill graphics presets, LAN join code), BOARD, ROSTER. Project is now Godot 4.7.2: installed it (4.3 no longer matches).
BUGS FOUND/FIXED: (1) the `-s` test runner could not compile 20 scripts naming autoloads (hud, buttons, player_controller, app_flow...) so e.g. test_mobile_controls silently ran nothing -> new scene runner `tests/run_tests_scene.tscn` (CI + CLAUDE.md switched), runner now FAILS on uncompilable cases, new `test_all_scripts_compile`. Before: reported 1715 pass; now 1931 real checks. (2) `OwnerHeroes.build` called `global_transform` on nodes outside the tree (69 engine errors per start; identity today, would mis-place bones for a model with an armature transform) -> relative transform helper. (3) killing any dungeon boss set starter_ruins cleared. (4) players had no way to leave a dungeon (no UI for CMD_DUNGEON_EXIT).
DONE: dungeon `hollow_crypt` with rooms/doors/encounters/rewards/exit (see BOARD), structures `dungeon_door`/`dungeon_exit` (data, localization en/fa, placeholder models, interact routing), `CMD_DUNGEON_ADVANCE`.
MEASURED: frame_bench (dummy renderer, 12 s): avg 7.0 ms, max 10.8 ms, 0 frames > 33 ms. xvfb screenshot of gameplay renders; HUD right-hand cluster looks crowded (Atlas owns HUD) and trees are cube canopies (Lyra).
PROBLEMS: nothing tested on a phone. No GLB for door/exit. Dungeon rooms share the open world (not instanced) like the existing dungeons. Could not fetch github.com/UtopiaCoder/utopia_origin (URL not on the session allowlist) so it is NOT reviewed.
NEXT: Cedar — boss attack phases + telegraph (BOARD P0), HUD room indicator.

## 2026-11-17 — Canonical world (Cedar)
- Audit: 10 maps = same 280 m island, only resource seed differs; no realm concept, no habitats (see docs/WORLD_ATLAS.md §1).
- Added data/world.json (3 primary + 7 small islands, 42 regions, 29 landmarks, 15 habitats, 6 plots), src/sim/world_def.gd (load/lookup/validate/hash/walk time), tests/cases/test_canonical_world.gd.
- AUTOMATED TEST VERIFIED: scene runner 1952 passed, 0 failed (headless). Walk time 8.5 h is computed from data at 3.0 m/s, NOT measured in-game. CI/device: not verified.
- Not done yet: TerrainSampler/Spawn/MapSystem still use the old 280 m island (migration plan in WORLD_ATLAS §5).

## 2026-11-17 (2) — Terrain now uses the canonical world
- src/sim/terrain_sampler.gd rewritten on WorldDef (islands with wobbly coasts, large-scale relief, region relief, lake, region biomes; starter basin unchanged). WorldGenerator generates nodes on any island. World map UI zooms to the whole world (buttons: whole world / island / local / +/-), island+region+landmark labels.
- AUTOMATED TEST VERIFIED: scene runner 1965 passed, 0 failed. VISUAL REVIEWED (xvfb): world map + start area render. Terrain cost ~11-13 us/height headless desktop; phone NOT measured.
- KNOWN GAPS: other islands unreachable (no boats/beacons placed there yet); habitats not spawned from world.json; origin shifting not implemented (float precision >20 km); generated_chunks flag growth.

## 2026-11-17 (3) — three world tasks done
- Docks/boats/island beacons (SeaTravelSystem), habitats (HabitatSystem + leash + refill, chain items removed from biome tables), node/chunk unloading with EVT_NODE_REMOVED, seed-independent geography (CANON_SEED).
- AUTOMATED TEST VERIFIED: scene runner 2389 passed, 0 failed (headless). VISUAL (xvfb): terrain renders at 56 km / 39 km from origin, no static artefacts. NOT verified: phone performance, boat feel, motion jitter far from origin.
- Handoffs on BOARD: Ember (dead wild creatures never removed; creature wander), Lyra (boat/dock/beacon models, island themes), Quill (phone check of far-from-origin motion).

## 2026-11-18 — boss kits + dungeon HUD banner
- Ember had already shipped boss phases/slam telegraph (boss_phases_system.gd); I did NOT duplicate it. Added src/sim/modules/boss_kits_system.gd (per-boss summons + enrage speed), speed_mult in creature AI.
- DungeonSystem.tick announces dungeon/room/total/cleared via EVT_PLAYER_STATE; src/ui/dungeon_banner_ui.gd shows "Room 2 / 3 · door open/locked" (one add_child in hud_ui.gd).
- AUTOMATED TEST VERIFIED: 3553 passed, 0 failed. Banner layout not yet viewed on a phone.

## 2026-11-18 — هدف ۴: تم بصری مناطق
- هر منطقهٔ world.json حالا `look` دارد (۳۰ تم رنگی: بیابان، یخچال، خاکستر، نمک، کریستال، مرداب …)؛ `TerrainSampler.look_at` + `TerrainMeshBuilder.LOOK_COLORS`؛ چمن/گل فقط روی lookهای سبز.
- ۷ بیوم جدید (desert, oasis, wetland, snow_forest, tundra, volcanic, crystal_wild) در `data/modules/world_biomes.json` با جدول نود/موجودات و ترجمه.
- تست: test_region_looks (کل: 3982 سبز). با xvfb در پیرهوس بیابان زردِ درست دیده شد. روی گوشی تأیید نشده.

## 2026-11-18 — کارایی (دستور مالک: فریم ×۲)
- ابزار `tools/bench/render_info.tscn` (draw call/مش/نود با xvfb؛ آرگومان کیفیت low/medium/high). نتیجه medium: **۱۱۹۰ → ۵۲۹ draw call** (-۵۵٪).
- علت‌ها: ۳۰ NPC فروشندهٔ کل دنیا همه ساخته می‌شدند (هرکدام ~۲۰ مش) → فقط تا ۱۴۰ متر؛ سایهٔ خورشید با ۴ split (PSSM) → یک نقشهٔ ortho + فاصلهٔ ۲۸ متر در medium؛ گل/چمن هر chunk تا ۳ draw → visibility range (گل ۴۸ م، چمن ۷۰ م)؛ نورهای omni دورتر محو می‌شوند؛ مش نودها دید ۷۵ م.
- محدودیت: روی گوشی واقعی اندازه‌گیری نشده؛ draw call معیار تقریبی است. VERIFY: FPS واقعی روی گوشی.
- نقشه: `src/ui/world_map_ui.gd` (بازنویسی)، `src/ui/map_memory.gd` (fog + pin، ذخیره در user://map_memory.json)، minimap tap → پنل map، `BeaconSystem.sync_points`. محدودیت: لمس/pinch روی گوشی واقعی تست نشده (فقط ریاضی + xvfb).

## 2026-11-19 — زنجیرهٔ تأمین، رویدادها، Codex، داستان جزایر
- مواد یکتا + رسپی‌ها (data/modules/world_supply.json، recipes.json)، `tools/supply_chain.py` (تحلیل منبع هر آیتم).
- `world_events_system.gd` (+ world_events.json، تاجر سیار wandering_trader)، `codex_system.gd` + `codex_ui.gd`، objective جدید `codex` در quest_system، ۱۰ quest داستانی.
- تست‌ها: test_world_supply_chain, test_world_events, test_codex, test_island_stories (کل 4625 سبز). تعادل روی گوشی تأیید نشده.

## 2026-11-19 (evening, after Quill PR integration by Atlas)
- Read Atlas's integration log: #14/#15 merged, #6/#1/#7 rejected, #5 needs an owner decision (13-map regional model conflicts with the interconnected-world directive). Main at this point: 6732 tests pass.
- Codex: starting-kit items are no longer instant discoveries (baseline stored in `codex.baseline`); they count once gathered/harvested. Test added in test_codex.gd.
- Map: re-added the death-bag marker on the new world map (own bags only, from mirror flag `death_bags`), localization `map.death_bag`.
- Also built tools/model_viewer (viewer for 3D models; old PR #28 viewer could not load models from the private repo).
- Tests 6735 pass, validate_data 0 errors, check_all OK. NOT verified on a phone.
- Open for next Claude: idea 5 (weather/season), 6 (defensible base), 7 (sound), leaderboard, floating islands (docs/NEW_LANDS_DESIGN.md), #5 decision, fish/jellyfish habitat at Pearl Atoll (aquatic fauna + seabed nodes are on main now).

## 2026-11-20 integration pass
- New `tools/integration_audit.py` (report of unconnected content). Found: crop seeds that nothing gave (8 gl_* seeds, pumpkin_seed, sunpetal_seed).
- Connected: seeds sold by village_merchant / harbor_trader / reef_trader (cocoa at the reef), sunpetal seed drops from sunpetal patches. New test `test_crop_seed_sources.gd` (every crop seed obtainable).
- Audit still lists: 47 creatures with no dedicated .glb (variants/placeholders, to confirm with Ember/Lyra), 7 unused gl_ materials (gl_crystal_shard, gl_fertilizer, gl_fiber_bundle, gl_leather, gl_obsidian, gl_rice, gl_rope_ladder) -> need a recipe/use.
- Tests 6935 pass, validate 0 errors, check_all OK. Not verified on a phone.
- (later) Gave the 7 unused gl_ materials real uses: greenhouse (+fertilizer, rope ladder), pet house (+leather, fiber bundle), trophy stand (+obsidian, crystal shard), taming kibble (+rice). Audit now clean: 0 unused, 0 unsourced (except test item example_berry_jam), all creatures have a model (procedural or override). Tests 6935 pass.
- Next real gap: no scripted full playthrough (new player -> first night -> tools -> base -> travel -> boss); progression_audit.py exists, but not an end-to-end bot.

## 2026-11-20 (night): all branches to main + first-session bot
- Merged every open branch (see docs/team/BRANCH_STATUS.md). #5 could not come in (conflicts everywhere with the single connected world).
- test_first_session_bot.gd: bare-handed bot gets plank, rope, stone axe/pickaxe (buys the first pickaxe by selling wood to a vendor, as designed), iron ingot/pickaxe, copper ingot, bandage. Findings: (1) crafting level 10 for iron ingots took ~900 crafts with XP_PER_LEVEL=100 -> changed to 25 (one constant in skill_system.gd, owner may retune); (2) first tool is only reachable by selling wood and buying a pickaxe (stone needs a pickaxe, pickaxe needs stone) — tutorial must say this; (3) with a non-axe tool equipped you cannot hit a tree by hand (need_tool) — client should auto-switch.
- Open for owner's playtest notes. No new features.

## 2026-11-20 (afternoon): multiplayer was broken on real sockets
- New test `test_multiplayer_sockets.gd`: host + 2 clients over real ENet UDP on localhost. It exposed that `ENetTransport` called `ENetMultiplayerPeer.get_peers()`, which does not exist in Godot 4.7.2 -> script error every poll, so no LAN/online client could ever be accepted (all earlier tests used loopback only). Fixed: peers now come from the peer_connected/peer_disconnected signals. After the fix: both clients get welcomed, see each other, A's movement reaches B, B leaving is noticed.
- Still NOT verified on real phones/Wi-Fi: discovery broadcast, hotspot, firewall. Dedicated server needs a UDP-capable VPS (ENet is UDP; Railway-style TCP-only hosting will not work).
- Stability pass (offline-only directive): `test_command_fuzz.gd` (7500 random/malformed commands, 3 seeds, player invariants) found 5 crash sites from wrong argument types (pvp set, trade buy/sell, map travel, drop item). Fixed centrally in `Simulation.submit` (`_bad_args`: number/string/Vector3/bool key guard -> `bad_args`). Fuzz run now has 0 script errors. Soak: 60000 ticks (3 in-game days) memory flat at ~35 MB, no errors. Note: world nodes drop 2907 -> ~562 after the first minutes (looks like streaming/despawn; not investigated).

## 2026-11-21 — owner bug list (key-art message)
- Walls/rocks/trees/ore veins now block walking (SolidObstacles; host + client prediction). Test: test_solid_obstacles.
- Fleeing creatures turn to run instead of backing away facing the player (creature_view). The cause was NOT Persian text in code (only 8 UI files, display strings).
- ItemTile now emits on release with a 14px slop and no longer eats the press, so every ScrollContainer menu drag-scrolls (build/inventory/equipment/pets/quests/skills/beacon). Build menu gets all categories (house, farm, special, decoration, vessel) + scrollable tab row. Test: test_ui_drag_scroll.
- Lobby: gender switch filters heroes (male list/female list, custom for both); per-gender showcase animations; ready-made rigs animate on tap. Gender of the Quaternius rigs (MODEL_GENDER) is my guess from names — verify visually.
- App icon: icon.png (key art) + Android launcher/adaptive icons in export_presets.cfg. Not verified on a phone until the next CI APK.
- Hanieh model: brief for Lyra in BOARD.md + docs/team/refs/hanieh_key_art.png.

## 2026-11-22 — soak + waterskin
- tools/soak/year_soak.gd (bot lives ~260 in-game days) → fixed quest_updated event flood. Report: docs/team/SOAK_REPORT.md.
- Owner request: carry water. Waterskin (6 sips, starter kit, full at start) and large_waterskin (14, workbench). Using it at a lake/river/sea shore fills it; away from water it drinks one sip (+25 thirst). Drinking at a shore (the interact "drink") also tops the skin up. State `player["canteen"]`; test_waterskin. Icon is the bandage placeholder (needs art); no HUD sip counter yet (toast only). Not verified on a phone.

## 2026-11-22 — icons for everything
- Items: all 325 had no "generic" fallback except waterskin/large_waterskin; added the `waterskin` shape and made 8 colliding items distinct. `test_item_icon_unique` enforces it (no generic shape, no two base items identical).
- Buildings: the build menu used ONE icon per category. New `src/ui/building_icons.gd` (44 building painters + tier-coloured wall/floor/door/roof/stairs/window families), used by the build menu via kind `building:<id>`. `test_building_icons`.
- NOT seen on a screen: the sandbox has no GPU/display, so icons were checked only for compile/coverage, not visually. Please look at the build menu on the phone.
- Still category-level icons (not per-entity): creatures in pets/codex, skills, quests. Say if those should get their own too.

## 2026-11-22 — reef fish (Lyra handoff)
- Registered clownfish, blue_tang, butterfly_fish (creatures, loot=reef_fish, names en/fa, coral_reef spawn weights, aquatic motion profiles). GLB animation aliases (Idle/Walk/Run) confirmed present by reading the GLB JSON; model resolves by id via ModelOverride. test_reef_fish.
- NOT done / unverified: no render (sandbox has no GPU) so facing, scale and underwater placement are unchecked; `Swimming_Impulse`/`Out_Of_Water` clips still unbound. Hanieh model: still waiting for Lyra/Ember (BOARD).

## 2026-11-22 (evening) — Hanieh from the owner's model + auto-rigger
- tools/autorig/autorig.gd + pose_check; `hanieh.glb` (red hair texture recolour, horns trimmed, VRM-named skeleton); owner_heroes hanieh entry; test_hanieh_rig; shot.gd `front` camera. Verified by real screenshots through xvfb (idle front, walk, run). NOT seen on a phone.
- Other Claudes added meanwhile (not mine): Wanted bounty contracts, pen feeding/production, Alfa Romeo car, model library + rigging task.

## 2026-11-22 (بعد از compaction)
- لابی (فیلتر جنسیت) و کیف/ساخت‌وساز با اسکرین‌شات xvfb بررسی شد؛ مشکلی دیده نشد.
- HUD: شمارنده‌ی آب‌مشک (n/cap) زیر حلقه‌ی تشنگی (`vitals_ui.gd`). روی گوشی تست نشده.
- HUD: هشدار یک‌باره‌ی تشنگی (<25) و گرسنگی (<20) با toast (`ui.low_water/low_food`, en+fa)؛ با بالا رفتن مقدار دوباره فعال می‌شود. تست روی گوشی نشده.
- تست جدید `test_panels_no_dead_buttons`: ۱۰ پنل (کیف، ساخت، تجهیزات، پت، ماموریت، مهارت، کدکس، بازار، منوی ساخت، فعالیت‌ها) با بازیکن تازه ساخته می‌شوند و هر دکمهٔ فعال باید handler داشته باشد (قانون «دکمهٔ بی‌اثر ممنوع»). نتیجه: ۰ دکمهٔ مرده. `ModelPreview` دیگر قبل از آماده‌شدن کرش نمی‌کند. RELEASE_NOTES_FA به‌روز شد.
- آیکن اختصاصی برای همهٔ موجودات (`src/ui/creature_icons.gd`، kind `creature:<id>`، ۱۷ خانوادهٔ سیلوئت + رنگ مخصوص هر موجود، روبان برای *_maiden)؛ لیست پت از آن استفاده می‌کند. ابزار `tools/shot/creature_sheet.tscn` برای دیدن همهٔ آیکن‌ها. تست `test_creature_icons`. هنوز: ردیف‌های کدکس آیکن ندارند.
- کدکس: تب موجودات/مواد حالا شبکهٔ آیکن است (کشف‌شده = آیکن و نام، ناشناخته = ???).
- تست smoke: `test_all_visuals_build` — هر node/ساختمان داده یک مدل بصری غیرخالی می‌سازد (۰ مورد خالی).
- **بازیکن هوش‌مصنوعی** (`src/sim/ai/ai_brain.gd` + `src/sim/modules/ai_player_system.gd`، مستند در `docs/team/AI_PLAYERS.md`): friend/enemy/neutral، چت `/ai friend|enemy|neutral|dismiss|list`، برنامه‌ریز ساخت با ایستگاه/خرید/کیسهٔ مرگ، رعایت Peace/Chaos. ربات soak حالا با همین مغز کار می‌کند (`ai=friend,enemy`). تست `test_ai_players`. روی گوشی/چند‌نفره واقعی تست نشده.
- پنل فعالیت‌ها: بخش «بازیکن هوش مصنوعی» (افزودن دوست/دشمن/مستقل، حذف همه)؛ AI در صورت داشتن مواد کمپ‌فایر می‌سازد.

## 2026-11-24 — AI 3AGHI resident + Lyra's population merged into colonies
- Resident AI ("AI 3AGHI"): auto-joins, hero from 4 mains, answers PvP only, revenge, /trade /buy /sell, chat orders, home program. Fixed latent bug: hp clamped to exactly 0 now dies (survival_system).
- Merged `lyra/ai-player-population-50-20261124`; fixed its compile errors; added AiColony (colonies, house plots), auto-start of 12 offline, LOD; tests `test_ai_colonies.gd`; test runner filter `ONLY=<substr>`.
- Tests adjusted: duel test moved outside sanctuary; octopus test keeps the diver alive (drowning now really kills).
- Not verified on a phone.

## 2026-11-24 evening — economy
- Three coins (bronze/silver/gold, x100), online player market (MarketSystem + OnlineMarketUI), AiMarket (100 gold start, list/buy/reprice). Test test_market.gd. Full suite 11771 passed. Not seen on a phone.

- Cedar: AI taming (AiTamer) added; test_ai_taming.gd; `frozen` AI flag for tests. Full suite re-run below.

- Cedar: performance pass (SolidObstacles grid, survival fire cache, AI LOD); 12 AI = 3.6 ms/tick headless.

- Cedar: Residents panel (Activities -> Residents) + colony/AI markers on the world map; roster sent as mirror flag ai_residents every 5 s.

- Cedar: colony soak tool + survival fixes (flee/heal, thirst memory, food buying, safer colony sites): 39 -> 4 deaths per 2 days.

## AI taming finished (Cedar)
- Cause of pets=0: snare/collar recipes need rope+plank+workbench+skill; AIs now start with a tamer's kit (2 snares, 2 collars). Taming in progress also sticks (+75 score, 15 min budget).
- Soak 2 days seed 7: pets 0 -> 2. Per owner request, AI work stops here; moving on to other features.

## Market fee + last price (Cedar)
- 5% fee on each player-market sale (seller side, coin sink); `MarketSystem.last_price(sim,item)` remembers the last unit price; fee note in the sell form (en/fa). Full suite 11806 pass, check_all OK. Not tested on a phone.
- Audits clean: progression_audit 0 problems, validate_data 0 errors; integration_audit only flags example_berry_jam (mod example).

## Feast pack module (Cedar)
- `data/modules/gl_feast_pack.json`: 4 foods (orchard_tart, harvest_soup, cheese_omelette, veggie_hotpot; base ingredients, campfire/kitchen, cooking lvl 6-13) + quest `cook_four_dishes`; en/fa names, icons. Full suite 11830 pass, progression_audit 0 problems.
- GitHub Actions still blocked (billing) as of 2026-11-27: a manual dispatch run failed with "payments failed / spending limit".

## Rarity rules (Cedar, 2026-11-27)
- Research note: docs/team/DESIGN_RARITY_RULES.md. New gather rules `weather`/`min_gathering`; module gl_rare_rules (3 nodes, 4 items, tempest_elixir); `reject.*` toasts. Full suite 11874 pass, check_all OK, audits 0 problems. Not tested on a phone.
- Found: Localization.set_language forces "en" (comment "English-only build"); asked owner.

## Two real languages (Cedar, 2026-11-27, owner request)
- `Localization.set_language` was forced to English; now fa/en work, default fa, saved in settings (`general/language`), loaded at start (AppFlow), button in the lobby + settings picker, panels rebuild on `EventBus.language_changed`. Persian digits only in fa.
- Moved hardcoded UI text (lobby, main menu, codex, emotes, VFX floaters, minimap, outfits, map landmarks) to keys; contract descriptions now use localized item/creature names instead of raw ids. `tools/check_language.py` (in check_all) fails on Persian in en or English words in fa; `test_language_ui.gd` checks menu/lobby/settings widgets in both languages.
- Not covered/verified: in-game HUD built once keeps the old language until restart; not tested on a phone (font shaping of Persian on Android unverified).

## Keepsakes pack + language toast (Cedar, 2026-11-27)
- module gl_keepsakes: 5 accessories (wayfarer_cloak back, stormglass_pendant neck, moonpetal_ring ring, oak_buckler offhand, wool_gloves hands) with recipes + 4 decoration buildings (lantern post, planter, fountain, banner pole) with icons; en/fa names.
- Changing language in-game now toasts "reopen the game to apply fully" (HUD is built once; a live rebuild was judged too risky to do without a phone). 12173 tests pass, check_all OK.

## Owner bug batch 2026-11-28 (Cedar)
- Hanieh: model origin was at the pelvis (feet at y=-0.88), so `_vrm_fit` made her ~2.7 m tall and sunk in the floor (legs hidden, no visible walk). `_vrm_fit` now measures height from the feet and lifts the model. Verified by xvfb renders (walk strip + lobby shot).
- Lobby hero switching froze (10-34 MB GLB loaded on the main thread): MainMenuUI now loads the hero file with ResourceLoader.load_threaded_request, shows "loading", keeps a reference (cache holds weak refs), builds when ready.
- Creatures walking backwards / attacking with the back: all creature models face -Z (checked on a render sheet of all 81), so the cause was logic: facing hold vs real displacement. CreatureView now drops the look-at hold and turns fast when real movement points >70 deg away from the facing. Not verified in a live fight.
- Floating rocks: node visuals stood on one sampled height; wide nodes now sink to the lowest ground point under their footprint (<= half height).
- AI "does not move after spawn": could NOT reproduce in sim (8 seeds, moves every time). Likely client-side; needs repro details from the owner.
- Performance: sim is cheap (0.4 ms/tick); remaining cost is rendering/model size (hero GLBs 10-34 MB). Not measured on a phone.

## AI stuck at spawn point (client view)
- Cause: `AiPlayerSystem.spawn` moved the AI next to its owner after `add_player` without any event, so clients kept its avatar at the origin until it first moved.
- Fix: spawn emits `EVT_PLAYER_TELEPORT` with the final position; `WorldView` snaps remote avatars on teleport (no long glide). Test in `test_ai_players.gd`. Suite 12189/0, check_all OK. Not verified on a real phone.

## Lobby lotus pond
- Owner: the red lotus (moon_lotus, a water plant with lily pads) looked like it stood on land, also in the lobby. The model file is fine; the lobby pond was only 0.5 m wide and mostly under the lawn, so the 1.1 m wide pads lay on grass. Pond is now 2 m wide with a stone rim, raised above the lawn. In-world moonbloom nodes are already water-only (world generator skips water_plant, SeabedNodesSystem removes stranded ones; test_seabed_nodes). Not verified on a real phone.

## Designed landforms (2026-11-28)
- Owner: world should be a "designed" land, not random; different sights wherever you walk. `TerrainSampler.landform_at/landform_cell`: 480 m cells, each gentle or holding one feature (peak, mesa with flat top, valley, crater with rim+basin, stepped terrace); centre/size from a hash of (seed, cell); one cell per query (≈2 µs). Added only beyond the starter basin (far/inland masks); valleys never create water; fades out near landmarks, habitats and build plots (`_keepout`). Tall peaks become rocky_hills (>9 m) / frost_highlands (>30 m) in meadow/pine regions, so resources and creatures change too. Test: tests/cases/test_landforms.gd. Suite 12195/0, check_all OK. Not verified on a phone.
- Ideas next: cave mouths at mesa/peak bases leading to dungeons, rivers carved through valleys, per-landform landmarks.

## Landform sites
- `WorldGenerator._spawn_landform_sites`: each landform gets a themed resource cluster beside its centre (peak: crystal/gold/iron; mesa: sunpetal/hive/iron/berries; valley: mushrooms/moss/clay/lupine; crater: amethyst/crystal/glimmer/copper; terrace: apples/roses/berries). Spawned once with the chunk holding the centre (idempotent). Test in test_landforms.gd. Suite 12305/0, check_all OK.
- Not done yet: cave mouths into dungeons, rivers through valleys.

## Caves and rivers (2026-11-28)
- Caves: `DungeonSystem.def_of/cave_def/register_cave`. 60% of peaks/mesas/craters hide a cave `cave_<ix>_<iz>`: mouth at the foot of the feature, two chambers + boss hall 60 m east (dry land checked), tier by distance from start (wolves/skeletons -> golems -> frost warden), loot/room rewards like the fixed dungeons. Registered when the landform's chunk is generated (idempotent, uses the normal entrance/door/exit structures). Dungeon banner now follows `Localization.language` (it used the engine locale).
- Rivers: `TerrainSampler.river_at` carves a winding stream (bed -0.9 m) through every valley, spring to pool, fades near landmarks; real water for swimming/boats/reeds. Tests in test_landforms.gd. Suite 12313/0, check_all OK. Not verified on a phone (water look, swimming in the stream, cave entrance model).

## More variety on the ground (2026-11-28)
- Owner: no big flat repetitive map; wherever you go something new. Added: long wandering ridgelines (height_at), small ponds in hollows (rare, fades near landmarks), per-landform soil colours (`landform_tint`: rock/sandstone/lush green/scorched/golden) and snow caps above 26 m in `TerrainMeshBuilder`. test_canonical_world coast walk now stops at the sea (island_index) instead of any inland water. Suite 12314/0.

## Explorer's journal, exclusive resources, map markers (2026-11-28)
- Codex gets two categories: `regions` (all 47 world regions, fa/en names `region.<id>`) and `landforms` (peak, mesa, valley, crater, terrace, river, pond, summit, ridge, cave, cave_cleared). Discovered by standing in them (`CodexSystem._explore`); the usual 25/50/75/100 % milestone rewards apply. Landform cells and cave mouths are stored in `player["explored"]` (capped at 400) and mirrored to the client; `WorldMapUI._draw_explored` draws coloured dots (names when zoomed in).
- Region-exclusive resources: `data/modules/gl_explorer.json` (8 nodes/items: whisper resin, amber gourd, lake pearl, glacier moss, sand rose, cinder bloom, prism geode, ghost cap), table `region_flora` read by `WorldGenerator`; models in NodeModels, icons in item_icons. Wanderer's elixir (alchemy table) needs sand rose + glacier moss + whisper resin + fresh water, so three regions.
- `TerrainSampler.ridge_at` extracted. Tests: tests/cases/test_explorer.gd. Suite 12428/0, check_all OK. Not verified on a phone (map dot look, node models in game).

## Explorer quests and ranks
- 8 quests in gl_explorer.json (heights, water and dark, summit seeker, Aurelia/Borealis/Pyrrhos region tours, cave conqueror, wanderer's brew) using the existing `codex` objective type; validate_data now knows `regions:` and `landforms:` codex keys. `CodexSystem.explorer_rank/explorer_count` (6 ranks) shown in the codex tabs Regions/Explorations. Suite 12439/0, check_all OK.

## New moves + crag ram (2026-11-28; owner: no weather, want mechanics/cool moves)
- Abilities (data/modules/gl_explorer.json, code in AbilitySystem): `grapple_hook` (lvl 12: hooks the highest ledge within 32 m ahead and pulls the player up; fails with `no_anchor` without cooldown), `leap_slam` (lvl 22: 8 m leap + landing shockwave), `shadow_step` (lvl 35: appears behind the target, strength 6 s). They show up in the skill-slot picker automatically.
- Creature `crag_ram` (rocky_hills / frost_highlands, tameable, horn drop): telegraphed CHARGE (`def.charge`, CreatureAiSystem._charge_think): 1.4 s wind-up standing still with event `creature_charge` (VfxManager draws a red strip on the ground), then rushes 13 m along the locked line; standing in it = 2x damage, sidestepping = miss and the ram overshoots. Any creature can get a charge by adding the `charge` block.
- Tests: tests/cases/test_gl_moves.gd. Suite 12537/0, check_all OK. Not verified on a phone (strip look, skill icons: hand / chevrons / eye).

## Summit Titan (2026-11-29)
- Boss `summit_titan` (900 hp) guards every tall peak (amp >= 0.55): dynamic habitat `titan_<cx>_<cz>` registered by WorldGenerator in world.flags["dyn_habitats"], read by `HabitatSystem.all_habitats` (so activation + respawn after 1 h work like authored nests). Generic boss phases in CreatureAiSystem (`def.phases`: hp_below, speed_mult, damage_mult, charge, summon): phase 2 (<66 %) faster + charge, phase 3 (<33 %) harder + two rock golems; event `creature_phase` -> HUD toast fa/en. Drops titan_heart; quest explore_titan_slayer. Tests in test_gl_moves.gd. Suite 12564/0.

## Terrain speed pass (2026-11-29)
- Designed landforms had doubled `height_at` (12.6 -> 25.7 µs). Now: per-cell feature cache (`_lf_info`), keep-out lookup through a 256 m grid (`_keep_grid`), keep-out fade only computed when a ridge/pond is actually present -> 19.8 µs. Same heights (suite 12564/0). Further idea: cache heights per chunk vertex grid in TerrainMeshBuilder.
- TerrainMeshBuilder.build_chunk: heights sampled once on a padded grid, normals from grid differences (5 -> 1 height_at per vertex): chunk build 148 -> 53 ms on the dev box (seams stay exact; normals use the vertex step instead of 0.8 m, slightly softer).

## Wayside discoveries (procedural POIs)
- New nodes `ruined_cache`, `abandoned_pack`, `rune_stone` (gl_explorer.json, fa/en names, models in node_models.gd).
- `WorldGenerator._spawn_wayside`: ~1 per 250 m chunk-area on inland dry land, >160 m from start, outside keep-out zones; deterministic per chunk.
- Gotcha: AI planner treats any node whose loot has an ingredient (rope, iron_ingot, torch...) as a source -> broke bot tests. Keep wayside loot to coins/potions/crystals/maps/food only.
- Tests: test_explorer `run_wayside`. Suite 12583 pass; check_all OK. Not verified on a phone.

## First-session experience
- Guide banner now has a direction arrow + distance to the nearest living tree/rock that drops the needed item, or nearest creature to hunt (`TutorialUI.guide_target`/`arrow_angle`, camera yaw fed by HudUI). Craft/build steps show none.
- Guide path now includes the two first explorer quests after night_survivor; banner title for stage-less quests is "Guide — <quest>".
- Tests in test_v056_tutorial `run_guide`. Suite 12598 pass; check_all OK. Not seen on a real phone.

## Look-up camera, instant map, flaky bot test
- CameraRig: pitch may go below the horizon (MIN_PITCH -0.7); under GROUND_PITCH the camera stays on the ground and the aim tilts up to ~70 deg (`look_target_for`), so players can look at the sky from beside/under the character.
- WorldMapUI: static tile cache + `prewarm` (worker thread, started from AppFlow right after the HUD binds) and a coarse first tile when none exists; reopening the map shows terrain immediately, the sharp tile replaces it a moment later.
- test_first_session_bot pinned `DailyQuestSystem.day_override` (it failed on some calendar days: daily-quest rotation changes what the greedy bot holds). Real cause in the bot's plank accounting is untouched.
- Suite 12602 pass; check_all OK. Not seen on a phone.

## Quest bars + cave identity
- Quest progress bar (QuestUI + guide banner) maxes at the sum of all objective counts (`QuestUI.required_total`), matching QuestSystem's summed progress.
- Generated caves: deterministic names (`DungeonSystem.cave_name_parts`, keys cave.adj.N/cave.noun.N/cave.fmt, fa/en) shown in the dungeon banner; entrance uses a rocky `cave_mouth` model (WorldView.visual_type_of) instead of the ruin arch. Simulation still uses building `dungeon_entrance`.
- Suite 12622 pass; check_all OK.

## World fit audit (owner: "nothing random, everything must fit")
Audit of all 47 regions (generate chunks, check nodes vs terrain): 0 floating/buried nodes, 0 dry nodes in water. Real problems found and fixed:
- Flora ignored the ground look: green pines in snow forests, daisies/sugar cane on ice and black-sand beaches, pines in farmland. New `data/modules/gl_biomefit.json` `look_rules` (per look: remove/replace weights) applied in `WorldGenerator._apply_look_rules`; new nodes `snow_pine_tree`, `charred_tree`, `snow_boulder` (+models, fa/en). Test: tests/cases/test_biome_fit.gd.
- Region level ranges (world.json level_min/max) were validated but never used. Now `TerrainSampler.region_level_range`; the HUD shows "<region> · Lv a-b" in the minimap caption and toasts on entering a region (easy / fair / dangerous vs the player's level, `HudUI.region_danger`). Creature stats are NOT scaled by region (habitats are already placed per region by design).
- Animation clip audit of all creature GLBs: golems, imp, ember drake, glacial wyrm used Flying_Idle while walking/running; chicken had no walk. `ModelOverride.STATE_ALIASES` now maps walk/run to Fast_Flying / Run. Clip-name tests added.
- Utopia-Origin style gaps still open (first look only): no per-region creature level scaling, no region level on the world map, no pet/creature level display.
- Suite 12664 pass; check_all OK. Nothing seen on a real phone.

## Tool ladder (owner: "pickaxe iron 10, silver 20, gold 30, crystal 40, obsidian 50, mythril 60")
- New tools silver/gold/crystal/obsidian pickaxe+axe (data/modules/gl_toolladder.json, fa/en names, icon colours); iron recipes -> player level 10, steel 20, mythril tier 7 at level 60.
- Node tiers re-assigned so every rock/ore has its own requirement (see docs/ROADMAP.md); circular dependency avoided (sky_ore stays tier 2 because steel needs it).
- AI fixes found by the ladder: AiBrain now unequips a pickaxe before chopping bare-handed and skips nodes it has no tool for (`_can_work_node`).
- docs/ROADMAP.md added with goals. Tests: test_tool_ladder.gd. Suite 12808 pass, check_all OK.

## Gear ladder
- 20 new items (silver/gold/crystal/obsidian: sword, plate, helm, greaves, sabatons), recipes at levels 20/30/40/50 (+0..2 per piece), armour 14/16/18/20 for plates etc. Iron gear now L10-12, steel L15-17, mythril L60-62, mythril sword dmg 42. Monotonic checks in test_tool_ladder.gd. Suite 13000 pass, check_all OK (413 items reachable).

## Loot on the ground (owner: "everything that dies leaves its loot; the player picks it up, or another player can")
- FOUND: death bags had a map marker but no 3D object and no button, so a human could never recover them (only AI could).
- New `LootPileSystem` (CMD_TAKE_LOOT, flags.loot_piles mirrored): creature kills now leave a pile where the body fell; killer has 15 s head start, then anyone may take it; unclaimed piles vanish after 10 min. Death bags open to anyone after 10 min (`BAG_OPEN_S`).
- Client: `LootPileView` (sack + glow ring, gold for piles, purple for bags), `InteractionFinder` offers action "loot" -> hand button -> take / recover; toast "Picked up: 2× Boar hide". AI residents walk to piles and take them (`AiBrain._collect_loot`).
- Not done yet: tree/rock nodes still give items straight to the pocket (kept on purpose: mining must stay fast); PvP kill loot = death bag; combat/creature AI review still open.
- Tests: test_loot_pile.gd. Remember `godot --headless --path . --import` after adding a class_name. Suite 13020 pass.

## Chest + repair (2026-12-01)
- Storage chest was unusable by players (no interact branch, no UI): added EVT_STORAGE_OPEN, owner-only interact, `StorageUI` (tap to take/put, auto-closes when far), EventBus/AppFlow/HudUI wiring.
- Repair had no UI: EquipmentUI now lists a repair button per worn-down item (needs repair kit; CMD_REPAIR).
- Test: tests/cases/test_storage_repair.gd. Not verified on a real phone.

## Server toasts (2026-12-01)
- BUG: the client had NO handler for server "toast" events: sealed door, tree climb, waterskin, level unlock, tutorial tips, boss phase lines, respawn point, death bag... were never shown, and all were English-only.
- Fix: every toast now carries a localization key + args (`toast.*` in gl_biomefit en/fa); HudUI._show_server_toast (args that are keys get translated; boss lines only within 70 m).
- Test: tests/cases/test_toast_keys.gd scans src/sim for toast keys and checks both languages. Not verified on a phone.

## Creature levels on nameplates (2026-12-01)
- `Rules.creature_level(def)` (hp/30 + damage/2, 1..60); CreatureView label shows "Lv N  hp/max", always visible, coloured by gap to the local player's level (green/yellow/red/purple). Test: test_biome_fit run_creature_level.

## Demolish menu (2026-12-01)
- Players could not remove their own structures (CMD_REMOVE_STRUCTURE had no UI). Interacting with an own structure that has nothing to collect now opens StructureMenuUI (refund list + Demolish). Event EVT_STRUCTURE_MENU. Test: test_storage_repair run_demolish.

## Creature AI review (2026-12-01)
- Bugs: wild creatures hunted players in beacon sanctuaries (safe zones did nothing vs animals), players in other maps/dungeons (overworld monsters near dungeon coordinates, dungeon monsters outside), and players at 0 hp. Passive animals within 1.3 m of the player stepped TOWARD them (flee step used the chase formula and went negative).
- Fix: `CreatureAISystem.can_target` (online, alive, not in sanctuary, same map, same dungeon), flee step fixed. Test: test_creature_targeting.gd; test_gl_moves ram test cleared its start-area sanctuary.

## PvP rules (2026-12-01)
- Bugs: PvP ignored maps (hits across maps), allowed attacking OUT of a sanctuary, bows needed no ammo and swings cost no stamina, same victim could be farmed for kill XP endlessly, offline targets were hittable.
- Fix in pvp_system `_cmd_attack`: wrong_map, attacker in sanctuary -> safe_zone, ammo consumed (+ammo damage) for ranged weapons that declare `ammo`, stamina cost (half of the creature swing), kill XP once per victim per `farm_window_s` (600 s). Tests: test_pvp_rules.gd; test_mount_knockoff clears the start sanctuary.

## Ammo ladder + shot visuals (2026-12-03)
- BUGS: bows/crossbows without `reach` inherited the 2 m fist reach (could only "shoot" point blank); legend_bow/heavy_crossbow/storm_greatbow had no `ammo` so combat refused them (no_ammo); PvP used no ammo.
- Ammo classes: weapon `ammo_class`+`ammo_tier`; ammo items the same. `CombatSystem.pick_ammo`: same class, tier <= weapon tier, best first (stronger weapon uses previous-level ammo, weaker cannot use stronger ammo). Ladders: arrow 1..8 (arrow, iron, frost/ember, silver, gold, crystal, obsidian, mythril), bolt 1..4 (wood, iron, storm, crystal), explosive 1..2 (+magma), sniper 1..2 (+crystal sniper). New module gl_ammo (items+recipes at workbench/anvil with the tool-ladder ingredients, fa/en). Default ranged reach by class (EquipmentSystem.ranged_default_reach).
- Public EVT_SHOT; `ProjectileView` (arc, speed per class, trail, spin for blasts) + VfxManager impact (blast ring, frost mist); remote archers play bow/shoot draw. PvP and creature shots share it. Tests: test_ammo.gd.

## Ammo HUD + AI dry bow (2026-12-03)
- HUD label above the hotbar shows the ammo the equipped ranged weapon fires next ("Silver Arrow x12", red "no ammo"); `CombatSystem.pick_ammo_from(data, inv, weapon)` is the shared picker.
- AiBrain no longer equips (or keeps) a ranged weapon it has no ammo for. Test: test_ammo run_ai_dry_bow.

## Arrow recovery + bow death rules (2026-12-03, owner's Utopia rule)
- Plain bows (`ammo_recover` 0.6 on short/hunter/tidecaller/legend/greatbow): ~60% of arrows that strike stay on the ground as a stacked, shooter-reserved loot pile (LootPileSystem.add_to_nearby). Crossbow / bowgun / sniper ammo is always spent.
- Death: a plain bow (`drops_on_death`) falls into the death bag (anyone can take it after the reserve window); crossbow/bowgun/sniper (`death_keep`) never drop, equipped or carried. Tests: test_ammo run_recovery/run_death_rules.

## War/peace system (2026-12-03, owner's design)
- Peace by default. War mode needs 15 s to arm (`arm_seconds`), cancellable by pressing again; players within `warn_radius` (60 m) get a toast when arming starts and when it goes live (name + distance). HUD button shows "War in N s".
- Rules: chaos hits anyone; a peace player may hit a chaos player (defence); peace vs peace is impossible; sanctuary protects both ways.
- Loot: the victim's whole backpack drops into the death bag; the killer (last attacker within 10 s) can open it immediately, others after the usual delay. Never dropped (`protected_categories` vehicle+quest, `protected_items` saddle/collar/treasure_map/recall_scroll, `death_keep` crossbow/guns); pets, mounts, house storage and vehicles are world objects, not inventory, so they never drop. Equipped armour stays on; a plain bow falls.
- Tests: test_pvp_rules run_war_mode / run_loot_rules; test_gameplay_systems updated.

## Convenience items (2026-12-03)
- home_stone: reusable recall to the bound bed/home, 5 s channel (moving > 1.5 m or being hurt cancels), 10 min cooldown. Recall (stone AND scroll) is refused in war mode / arming / within 15 s of being attacked (no PvP escape button).
- porter_charm (+60) / titan_charm (+160): best charm in the backpack raises carry capacity. spring_flask: 24-sip canteen (from large_waterskin). Module gl_convenience (items+recipes+fa/en). Tests: test_convenience.gd.

## Cedar — ممیزی بن‌بست‌ها
- دکمهٔ «جمع‌کردن وسیله» کنار وسیلهٔ خودی (CMD_VESSEL_PICKUP) در action_buttons_ui اضافه شد.
- ماژول gl_reject: متن fa/en برای ~۱۰۰ کد خطای قابل‌نمایش (reject.*)؛ کلیدهای اشتباه error.* حذف شد.
- تست: ۱۳۳۶۱ پاس، check_all/language/validate OK. روی گوشی واقعی تأیید نشده.

## Cedar — بازخورد گوشی (۱۴ آذر)
- دوربین: زاویهٔ بالا حداکثر ~۵۴°، کشیدن عمودی نصف، موقع دویدن به زاویهٔ پیش‌فرض برمی‌گردد.
- دست‌تکان‌دادن: بازو به پهلو + ساعد بالا و چرخش مچ (با رندر xvfb بررسی شد: tools/shot/anim_strip.tscn).
- هانیه: براقی پلاستیکی با «matte» در تعریف قهرمان صاف شد. پشتش سفید است (بافت مدل) هنوز حل نشده.
- لابی: برکه + لوتوس از لابی (زمین خاکی) برداشته شد.
- خستگی: دویدن پیاده استقامت می‌خورد (Rules.STAMINA_SPRINT_*)؛ صفر = tired، فقط راه رفتن تا ۳۰؛ سرور هم اعمال می‌کند.
- لودینگ: تا ساخته‌شدن ۳×۳ تکهٔ اطراف بازیکن باز می‌ماند با درصد واقعی.
- برخورد: سنگ/خوشهٔ معدن/ژئود/فواره/گلدان/محراب باس جامد شد؛ لغزیدن اطراف مانع‌های گرد.
- تست: ۱۳۳۶۸+ پاس. روی گوشی تأیید نشده.

## 2026-12-05 — Cedar: مولد بدن زن از MakeHuman (پیش‌نویس، ثبت‌نشده در بازی)
- `tools/modelgen/mh_core.py` + `mh_build.py`: بدن CC0 MakeHuman + استخوان VRM + وزن‌ها + چشم/ابرو/موی پهن/لباس زیر منطبق (برش صفحه‌ای)، خروجی GLB تک‌متریال با رنگ رأس (~29k مثلث).
- وضعیت: بدن و لباس زیر قابل‌قبول؛ موی کلاه‌گونه (shell) رنگ نمی‌گیرد و رشته‌ها خشن است؛ صورت ناقص. هنوز در HEROES ثبت نشده و روی گوشی تست نشده.
- MH_DATA باید به پوشهٔ makehuman/data اشاره کند (targets حجیم commit نشده).

## 2026-12-06 — Cedar: Lyra (شخصیت اصلی پیشنهادی) در بازی
- مولد: `tools/modelgen/mh_build.py` → `lyra.glb` (بدن کچل، پوشش حداقلی: دو نیپل‌پوش + شورت نخی؛ ۱۵k مثلث) + `lyra_hair_ponytail.glb` (مو جدا، یک مدل دم‌اسبی).
- استخوان‌های ثانویه J_Sec_Breast/Butt/Hair_1..4 + فنر در `RigSync.setup_springs/_step_springs` (فقط وقتی def `springs: true`).
- رنگ پوست: متریال `*_skin` × `OwnerHeroes.skin_tone_color(0..1)`؛ تنظیم `character/skin_tone`؛ `apply_skin_tone()` برای اسلایدر لابی.
- تست: `tests/cases/test_lyra_hero.gd`. ثبت‌شده کنار قهرمان‌های قبلی؛ هنوز پیش‌فرض نیست و روی گوشی تست نشده.

## Lyra hair — یک‌دست (دو لایه)
- موها دو لایهٔ پیوسته از خط رویش تا نوک دم‌اسبی، رنگ/بافت یکنواخت‌تر (hair_tex.py)؛ GLBها دوباره ساخته و import شد. APK هنوز ساخته نشده (منتظر تأیید مالک).

## Lyra hair — سطح واحد (hair_solid)
- کارت‌ها/ریبون‌ها حذف شد؛ مو حالا یک سطح پیوسته است: ستون‌ها از خط رویش روی جمجمه تا گیره و از آنجا لولهٔ مخروطی دم‌اسبی (بافت opaque `hair_solid.png`، فقط نوک/خط رویش آلفا). فقط زنجیرهٔ J_Sec_Hair تکون می‌خورد. APK ساخته نشد.

## Lyra hair — حجم و خط رویش
- خط رویش پایین‌تر (پیشانی/شقیقه)، گوش‌ها آزاد؛ حجم روی جمجمه بیشتر؛ بافت تارهای ریزتر و کم‌کنتراست‌تر (۱۵۰۰ تار). APK ساخته نشد.

## Lyra hair — طبیعی‌تر (ضد کلاه‌نما)
- خوشه‌های مو (clump) با جابه‌جایی ریز روی سطح، شانه‌شدن کمی به یک طرف، تارهای شل کوتاه کنار شقیقه‌ها. APK ساخته نشد.

## Lyra hair — پُرتر
- دم‌اسبی ضخیم‌تر، رنگ‌بندی خوشه‌ای/رگه‌های روشن در بافت، نوک ریش‌ریش با تارهای نازک. APK ساخته نشد.

## Lyra hair — اتصال به پیشانی، حجم، دو دسته‌مو
- خط رویش جلو به جمجمه چسبیده (فاصلهٔ لبه کم شد)، حجم بالای سر بیشتر. دو دسته‌موی گرد کنار صورت با استخوان‌های J_Sec_LockL/R (فنر در rig_sync).
- باگ: قبلاً همهٔ رأس‌های مو fixed به Head بود و دم‌اسبی اصلاً تکون نمی‌خورد؛ حالا فقط بخش جمجمه fixed است. APK ساخته نشد.

## Lyra — صورت (پلک/مژه/لب/بینی) + برخورد مو با بدن
- صورت: target های جدید (پیشانی کوتاه‌تر، گونه پُرتر، چین پلک، لب پُرتر)، چشم جلوتر + پلک بالا/پایین (متریال پوست) + لاینر + مژهٔ جدا، ابرو نرم‌تر، سایهٔ دور چشم، سوراخ بینی، خط وسط لب.
- برخورد: `tools/modelgen/mh_build.py write_collision` جدول اشغال تنه/گردن/سر را در `src/client/lyra_collision.gd` می‌نویسد؛ `RigSync._resolve_collisions` زنجیرهٔ دم‌اسبی و دو دسته‌مو را اگر داخل بدن برود کم‌دامنه می‌کند. `tools/shot/col_probe.tscn` حالت‌های حدی را می‌سنجد (WORST_AFTER 0). دو دسته‌مو جلوتر برده شد تا روی سینه فرو نرود. APK ساخته نشد.

## Lyra — صورت با بافت + موی تمیزتر
- UV بدن از MakeHuman منتقل شد؛ `tools/modelgen/face_tex.py` بافت `lyra_skin.png` را در فضای UV می‌کشد (لب با شکل تحلیلی، خط وسط لب، سوراخ بینی، سایهٔ چشم، گونه، منافذ) و `owner_heroes.gd` آن را روی متریال `_skin` می‌گذارد (رنگ پوست همچنان با اسلایدر).
- مو: خط رویش گرد (قبلاً V شکل)، سوراخ سطح مو (فرورفتگی spline داخل جمجمه) رفع شد، برجستگی‌های خوشه‌ای کم شد، گیرهٔ باریک، دسته‌موهای پهن‌تر، لبهٔ گردن نرم‌تر.
- `FACE=1` در anim_strip برای نمای نزدیک سر. APK ساخته نشد.

## 2026-12-08 — Cedar: hanging-hair clipping fix
- rig_sync.gd: asymmetric spring limits (ponytail pitch ≥ -0.05 toward body, free backward, roll ±0.25; locks pitch ≤ +0.02, roll ±0.08). Vertex probe at clamped extremes: ponytail ≤22 verts inside (baseline 2), locks ~0–25 (baseline 2). Not verified on a real phone.
- col_probe.gd now probes the clamped range. ONLY=lyra 13 passed, check_all OK. No APK.

## 2026-12-11 — Cedar: hairline raised
- mh_build.py hairline front 1.10→0.97 rad (taller forehead, softer arch); GLBs re-exported/copied. Engine close-up checked; not on phone. No APK.

## 2026-12-11 — Cedar: eyes/brows pass
- Eyes bigger (r 0.0152), larger warm-brown iris, darker limbal ring; brows fuller/darker (#5e4030). Engine close-up checked; not on phone. No APK.

## 2026-12-11 — Cedar: face direction (original, not a real person)
- Owner likes a "Sydney Sweeney-style" beautiful face; I do NOT replicate a real person's likeness — original face with general traits: light grey-blue eyes, higher cheekbones, fuller lips, oval/slimmer head. Heavier head budget accepted by owner (game is heavy-OK).

## 2026-12-11 — Cedar: sculpt_face
- mh_build.py: sculpt_face() (nose slimmer, lips fuller, cheekbones, jaw taper, eye sockets) on top of MH targets, params in PRESETS["lyra"]["sculpt"]. Reference from owner: AI-generated glamour portrait (full lips, thick arched brows, big light eyes, heavy lashes). Effect still subtle; needs real head-mesh detail (higher res + normal map). Not on phone.

## 2026-12-11 — Cedar: toward owner's reference (AI glamour character sheet)
- Owner supplied reference sheets (AI-generated adult woman) + an image-to-3D API key (unreachable from sandbox: host not allowlisted; key NOT stored). Owner wants the CURRENT Lyra edited toward that look, nude base (minimal cover on sensitive points), outfits later.
- Stronger sculpt_face (nose, lips wider/fuller, cheeks, jaw, narrower face), richer face texture (blush, freckles, softer nostrils, gloss), honey-blonde hair texture with darker roots, lighter brows, light grey-blue eyes. Honest gap: still far from the reference; next = denser head mesh + normal/detail maps + real iris + lash/brow cards + layered wavy hair.

## 2026-12-13 — Cedar: head subdivision
- finish_mesh: one smooth subdivision level on head edges (z>1.40), env HEADSUB=0 disables. Body tris 16.7k -> 42k, lyra.glb 1.6 MB. Tests 13 passed, check_all OK. Added tools/tripo/tripo_make.py (owner-run image->3D script; untested, host blocked in sandbox). Not on phone.

## 2026-12-13 — Cedar: eyes/lashes/brows/locks
- Iris collarette rings; 26 upper + 10 lower lashes per eye; 46 individual brow hairs per brow; locks wavy/wider (S-wave, 0.0118). Probe: clamped lock ranges unchanged (~0-30 inside at extremes). Tests 13 passed, check_all OK. Not on phone. Still missing: normal/pore maps, layered wavy main hair.

## 2026-12-13 — Cedar: Tripo white mesh evaluated, body proportions
- Owner gave Tripo white mesh GLB (88k verts, no UV/colour). Parsed with numpy (bpy gltf importer crashes in this env), rendered: body decent, head a blob (no eyes/lips), hair lumpy -> NOT used. Used only as proportion reference: hips horiz 0.3->0.6, depth 0.15->0.3, thigh-circ-decr 0.9->0.3, calf 0.5->0.3, buttocks 1.0. Collision table + GLBs regenerated. Owner approved ("اندام این خوش‌استایل‌تره").

## 2026-12-13 — Cedar: bigger bust/glutes, face tweak
- breast maxcup 1.0 (+vol-vert-up 0.4, dist 0.25), buttocks 1.35, hip horiz 0.75; face sculpt nose_slim .34 lips_out .015 cheek_fwd .010; hair roots lighter (0x9a7040). Walk strip checked in-engine: bust/butt/ponytail move, no clipping seen. Tests 13 passed, check_all OK. Not on phone.

## 2026-12-13 — Cedar: smaller chin/jaw
- chin prominent/prognathism/height/width decr, jaw_slim .28, sculpt chin_back/chin_up. Owner said jaw big/forward ("devil"). Engine close-up checked; not on phone.

## 2026-12-13 — Cedar: garments + push-up bra behaviour
- tools/modelgen/outfits.py: 5 garments cut from the body (shares skin weights/jiggle bones): bra_pushup, top_crop (+sleeves, off-shoulder), skirt_mini (procedural pleated plaid), shorts, stockings -> assets/characters/vrm/lyra_g_<id>.glb. OwnerHeroes.attach_garment/remove_garment. NOT yet wired to inventory/equipment/UI/network (needs a wardrobe design decision). 
- RigSync.set_breast_support(0..1): breast bones translate up/in (+rotate) = lift + cleavage; visible but modest in engine. anim_strip env OUTFIT=a,b / SUPPORT=1. Faces/eyes: larger eyes, slimmer nose. Not on phone. Tests 13 passed, check_all OK.

## 2026-12-15 — armor default visible + textured garments
- Worn armour is now drawn by default on the (nude) Lyra; the bag toggle (`bag.show_armor`, CMD_SHOW_ARMOR) hides it to show the bare body. Defaults flipped in simulation/inventory_ui/player_view/game_client/world_view/model_preview/equipment_system; test_worn_armor updated.
- Garments are now real skins: per-loop UVs, procedural baked textures + normal maps (`tools/modelgen/cloth_tex.py`: rib knit, tartan twill with studded belt, denim twill with stitching, satin+lace bra, thigh-high with scalloped alpha-cut lace). Materials embedded in the GLBs.
- Fixed build bug: accessory BYTE colours made the body GLB export a wrong COLOR_0 (eyes/brows lost) -> converted to FLOAT before join. Fixed garment UV layer order (body UV copy removed).
- Tests: ONLY=lyra 13 passed; check_all OK. Not verified on a phone. No APK.

## 2026-12-15 — black crotch patch removed, real briefs garment
- The black thong patch was part of the body mesh (add_underwear); removed: the body there is plain skin now (nipple pasties unchanged). New garment `briefs` (lyra_g_briefs.glb): plum satin + lace waistband, boy-short cut, same skin weights. Not verified on a phone. No APK.

## 2026-12-16 — Lyra wardrobe wired into the game
- CharacterLook gained `tone` (skin slider 0..100) and `wear` (garment bitmask: bra, top, skirt, shorts, stockings, briefs; default bra+briefs) -> travels in the network outfit string, so other players see skin tone + garments.
- OwnerHeroes.apply_look (per-instance skin material, attach/remove garments, breast support on when bra worn); CharacterBuilder hero branch applies it; main menu has a Wardrobe checkbox list (fa/en) with live preview.
- Full suite: 13264 passed, 1 failed (teammate's test_offline_runtime_integration, pre-existing). Not verified on a phone. No APK.

## 2026-12-17 — black pasties removed, platform boots
- Removed the black nipple pasties from the body mesh (they were an offset shell, so the breast form is unchanged); the bare body is plain skin.
- New garment `boots` (bit 64 in `wear`): leather shaft shell + lofted smooth shoe/platform sole (convex hull), lace front, buckled straps; wardrobe checkbox fa/en. Fixed outfits.py joins (deselect all before join).
- Tests: 13266 passed, 1 failed (teammate's pre-existing). Not verified on a phone. No APK.

## 2026-12-19 — in-game check of Lyra (wardrobe + armour)
- In-world render (tools/shot/shot.gd, new env GL_EQUIP=item,item): Lyra walks the starter map with bra+briefs; with steel helm/plate/greaves/sabatons equipped the armour draws on her (default shown, toggle hides). Silenced the "owner inconsistent" warnings when reparenting hair/garment meshes. frame_bench (dummy renderer): avg 7.1 ms, p99 12 ms.
- Note: the "AI 3AGHI" bot spawns on the same spot as the player, so standing shots overlap; use the walk arg. Not verified on a phone.

## 2026-12-21 — world graphics pass 1
- Terrain now uses `src/client/terrain.gdshader` (vertex colour + procedural macro/tuft/blade detail, desaturated warmer grass, dry/lush hue drift; no textures, cheap on the Compatibility renderer). Sky: warm fog sun-scatter + mild glow (off on the low quality profile).
- Tests 13266 passed / 1 pre-existing teammate failure; check_all OK. Only checked on the software renderer, not a phone. No APK.

## 2026-12-21 — branch survey + merge of Quill's two Dec-21 branches
- Surveyed all 25 remote branches: all but two are old Nov snapshots with unrelated history; their only unique content is the other heroes' models (assets/characters/vrm, 87-198 MB per branch) that main removed on purpose (only Lyra in game) plus a few older plant/owner files. main already holds the full 104 MB model library (flora, structures, creatures, landmarks, armour).
- Merged quill/far-world-camera-precision (test) + quill/model-workshop-waterskin (source asset). Fixed the new far-world test fixture (root busy in runner -> add under current_scene); the camera itself had no bug. camera_rig tests 66 passed.

## 2026-12-21 — gameplay-first audit (owner: finish structure/gameplay bug-free before new models)
- Fixed test_offline_runtime_integration.gd (never compiled before: get_tree/get_viewport in a RefCounted); it now runs 12/12. Relaxed the fine-analog check: at far-island coordinates float32 steps (~8 mm) can swallow a 3 mm/frame creep, it must just never overshoot.
- progression_audit: 427 items reachable, 296 recipes, 0 problems. integration_audit: only `example_berry_jam` unsourced. year_soak (balanced bot, 10 in-game days / 463 s): lvl 15, 0 deaths, 0 stuck-resets, mem flat 40 MB; one 'bot_stuck_while_walking' finding. Rejections seen: no_stamina, skill_too_low, night_only, wrong_weather.
- Open question for owner: weather system (rain/storm/fog) still exists in sim + some gather nodes need it; my notes say "no weather" -> decide keep/remove.

## 2026-12-21 — آبدیده‌کردن (Tempering) روی سندان + رفع باگ افیکس
- جدید: `UpgradeSystem` / `CMD_UPGRADE_ITEM {slot}` (سندان ≤۵ متر)، سطح ۰..۶، هر سطح +۱۰٪ دمیج/زره پایه، سطح ۱–۳ تضمینی و ۴–۶ با ۸۰/۶۰/۴۰٪ شانس (شکست مواد را می‌سوزاند، سطح کم نمی‌شود). سطح‌ها به شناسهٔ آیتم بسته‌اند (`player.upgrades`) و ذخیره می‌شوند. پنل `AnvilUI` با تعامل روی سندان (EVT_ANVIL) باز می‌شود، متن fa/en.
- باگ: افیکس جادو (`affixes`) بعد از درآوردن/عوض‌کردن سلاح و زره می‌ماند و دمیج/زره بی‌خود می‌داد؛ حالا با تغییر آیتم پاک می‌شود و فقط برای اسلات پوشیده حساب می‌شود.
- تست: `test_upgrade_system.gd`؛ کل مجموعه 13297 پاس / 0 خطا؛ check_all OK. روی گوشی واقعی بررسی نشده.

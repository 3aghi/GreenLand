# Ember log (Claude, creatures / pets / mounts)

## 2026-11-17 — Ember — three unclaimed creature/mount tasks (owner request)
READ FIRST: README, ROSTER, BOARD, Ember brief, NEXT_AI_PROMPT, MERGE_RULES; main had no newer commits from other members.
DONE:
1. Mount stamina (host, authoritative): new `src/sim/mount_stamina.gd`. Galloping a ridden ground mount drains `pet_stamina` (~7 s from full), trot regenerates slowly, standing regenerates fast, exhausted = walk speed only until 25 % (hysteresis). Average speed over a 1 s window decides gallop (single 15 Hz reports jitter). Client and host share the constants (`MountStamina.client_speed`); sprint toggle while mounted = gallop. Flying mounts keep their own flight drain. Rider is told via private `mount_stamina` event + `player_fields` (mount_stamina / mount_exhausted).
2. Creature animation: armless rigs (quadruped, bird, dragon, slime) now have real attack (coil, lunge, bite), hurt (flinch + shove), death (topple, twitch, drooping wings, melting slime), wing flapping (flying) / folded wings (grounded), tucked legs in flight, slime hop squash and stretch. `CreatureView`: configure_animation (can_fly, size -> reach, wing beat), play_attack (WorldView on player_hurt with creature cause), die() (falls, then hides after 1.6 s), revive().
3. Rider on mount: new `src/client/mount_rider.gd` + `ride` pose in AnimationDriver (thighs forward/apart, hands on reins, gallop lean + rocking). Mounted PlayerView is lifted to the saddle height of the mount and keeps "ride" instead of walk/run. EVT_MOUNTED / EVT_DISMOUNTED are now public (no "to") so other players see riders too; stamina event stays private.
FILES: src/sim/mount_stamina.gd, src/sim/systems/{movement,vehicle}_system.gd, src/client/{animation_driver,creature_view,world_view,player_view,player_controller,mount_rider}.gd, tests/cases/{test_mount_stamina,test_creature_poses,test_mount_rider}.gd
TESTS: 2258 passed / 0 failed (baseline before my work: 2168); check_all OK.
PROBLEMS: nothing was rendered or phone-tested: pose angles, saddle height (size * 0.66 - hip height) and wing sign conventions are verified by numeric tests only, not by eye. The `ride` pose was written for the humanoid rig layout and also tolerates the older placeholder rig. Mount stamina has no HUD bar yet (data is in the player dictionary: mount_stamina / mount_exhausted).
NEXT: someone with a render setup should look at a rider on brown_horse and ember_drake and at a flying cinder_hawk (see VERIFY in BOARD); then a stamina bar in the HUD (Atlas) and a swim/underwater mount (Ember).

## 2026-11-17 (second request) — Ember — rider knock-off + item icons
DONE:
1. Airborne riders (bird/dragon) shot with a bow/crossbow (<=20 m) or hooked with a sickle (<=7 m) fall out of the saddle: `MountKnockoff` (host), `EVT_RIDER_UNSEATED`, fall damage (never lethal), 4 s remount block, client tumbling fall in `PlayerView.play_fall`. Test: test_mount_knockoff.gd.
2. Item icons: `ItemIcons` (what to draw: shape + palette per id, metal tiers, `gl_*` module aliases) and `ItemIconShapes` (130 painters). Wired through `UiIcons.draw("item:<cat>:<id>")` into ItemTile, hotbar and the gather toast. `UiIcons.item_icon` kept for old callers/tests. Rendered a contact sheet under xvfb and checked all 264 ids by eye (tools/shot/icon_sheet.tscn).
TESTS: 2491 passed / 0 failed; check_all OK.
PROBLEMS: arrows/bolts look small and all seed bags look alike (only tint differs); the knock-off fall itself is not eyeballed.
NEXT: the extra unclaimed tasks requested by the owner (see BOARD).

## 2026-11-18 — Ember — boss phases and slam telegraph
DONE: BossPhasesSystem (module): 3 phases by hp, slam with red ground ring (telegraph, delay 1.7/1.4/1.0 s, radius 3.5/4.2/5 m); hit = still inside when it lands; EVT_BOSS_PHASE/TELEGRAPH/SLAM; client BossTelegraph ring (fills, flashes). Test test_boss_phases.gd. Tests 2914 pass; check_all OK.
PROBLEMS: ring look and the boss rear-up animation are not eyeballed. Boss melee is unchanged.

## 2026-11-18 — Ember — mount stamina HUD bar
DONE: MountStaminaUI (top-right under the vitals, only while riding; green/orange/red + pulsing "tired" label, en/fa key ui.mount_tired), wired in HudUI (3 lines). Test test_mount_stamina_ui.gd. Tests 2926 pass, check_all OK.
PROBLEMS: not eyeballed; y=84 under the gauges is a guess for the 720 px layout. Underwater (oxygen / dive) NOT started: it needs a rule change (the host currently refuses moves into water) that touches Cedar's new-lands work, so coordinate first.

## 2026-11-18 (late) — Ember — underwater: dive, oxygen, seabed
DONE: host DiveSystem (module) + Seabed + movement/vehicle hooks + air_bubble_potion data (data/modules/underwater.json + loc en/fa); client UnderwaterView, OxygenBarUI, DiveControlsUI, PlayerView depth, controller dive input (buttons dive_up / dive_down), camera collides with the seabed while diving. Rendered tools/shot/underwater_shot.tscn: diver swims over a seabed in blue fog.
RULES: walking into water is still refused; only a player with p.diving moves through water (3D, swim speed 2.6 host / 2.0 client). Entering needs water within 3.5 m; leaving needs dry land (stepping on land ends the dive). Oxygen drains only when feet < -1.6 (head under).
PROBLEMS: terrain sheet is hidden while submerged (replaced by the 220 m seabed mesh) so objects/trees underwater are not drawn; HUD buttons (right edge, y 196..316) not tested on a phone; no underwater creatures/resources yet.
NEXT (for Cedar/Lyra): map 13 Colora can reuse `dive`; coral/jellyfish models; underwater resource nodes (kelp, pearls).

## 2026-11-19 — Ember — locomotion media, sea fauna, water pets/mounts/boss
DONE: CreatureMedium (land/surface/aquatic/amphibious/air/all) drives creature AI (chase, leash, wander when a player is within 90 m); AquaticSpawnSystem (ambient sea life by depth, one kraken boss per deep diver); water mounts (rider auto-dives, mount gives air, aquatic-only mounts refuse land with mount_water_only); new creatures in data/modules/underwater.json: river_otter, ink_octopus (pets), tide_turtle, silver_dolphin, tempest_serpent (mounts), kraken (boss); procedural models in AquaticModels. Tests: tests/cases/test_creature_media.gd.
CHANGE: wild flying creatures now hover at fly_height instead of terrain height.
PROBLEMS: new models not yet rendered in a screenshot; kraken uses BossPhasesSystem only if boss flag is honoured (tested spawn, not full fight).
NEXT: render shot of new models, underwater resources (kelp, pearls), coral/jellyfish (Lyra).

## 2026-11-19 — Ember — seabed resources
DONE: SeabedNodesSystem (existing underwater nodes never spawned because habitats skip water); new nodes pearl_oyster/kelp_forest/sunken_chest, items pearl/black_pearl/coral_shard/kelp, loot tables, reef_trader buys them, vertical gather reach (Rules.GATHER_REACH_V), procedural node models, tools/shot/sea_lineup, otter model rescaled. Tests green (4511), check_all OK.
NEXT: Colora map using dive (Cedar), jellyfish/coral models (Lyra), fight test for kraken.

## 2026-11-19 — Ember — progression audit (took Nova's unclaimed P0)
DONE: tools/progression_audit.py (fixpoint reachability; wired into check_all). Found: fresh_water had no source (health potion etc. uncraftable), soil, milk_bottle, 4 gear items with no recipe, wrong station, gl_* nodes borrowing unrelated loot. Fixed all (inventory_system drink bottles water, data/modules/progression_fixes.json, loot tables). 6873 tests green.
NEXT: ping/net_stats loopback bug (Orion P0).
DONE (2026-11-19): loopback ping bug (Orion P0): NetPump answers local pings in the same frame; test_loopback_ping. 6878 tests green.

## 2026-11-19 (late) — Ember — owner requests
DONE: FPS in top-right HUD, ping only online; water plants (reed_patch, moonbloom_plant) only in shallows + stranded ones removed; NodeModels (17 dedicated node models); tools/bench/sim_systems_bench.gd.
PERF: sim total 0.66 ms/tick (SurvivalSystem 0.22 biggest), headless frame 6.9 ms avg; start scene 645 draw calls / 199k primitives. One landmark GLB ("RootNode") has 292 meshes — candidate to merge (needs a device check). No on-device FPS data yet.
NEXT: item-in-hand / equipment 3D models review, merge landmark meshes, phone FPS measurement.

## 2026-11-20 — Ember — Hanieh hero
DONE: built GoldenDressGirl via tools/owner_chars (90k tris, red hair palette in landmarks.py) -> assets/characters/owner/golden_girl.glb; OwnerHeroes entry per-hero "dir" and non-VRM rig; test updated. 6919 tests green.
PROBLEMS: face has no texture detail (flat skin); sleeves puffy. Weapon/tool/clothing model review still TODO.

## 2026-11-20 — Ember — weapon/tool/armour visuals
DONE: held models for torch/compass/cutlass/scythe/trident/harpoon; WornArmor (all 46 armour items now visible on the avatar; imported heroes whose body/head proxies sit at the origin use anchors under the root). 7175 tests green.
PROBLEMS: worn pieces are static (do not bounce with chest/hips secondary motion); shield/cloak not yet checked in motion; rendered only on idle poses.
NEXT: check worn armour while walking/running on a phone; fit for imported heroes (Hanieh).

## 2026-11-20 — Ember — hidden armour toggle + library armour models
DONE: armour is hidden by default (worn "under the clothes"); backpack checkbox "Show Armor" sends CMD_SHOW_ARMOR -> host flag `show_armor` (saved with the realm) -> public EVT_LOOK (equip + flag) so nearby players see it too (before, remote players never received equipment at all). WornArmor now uses real library meshes (assets/models/armor: armor_metal/leather/golden chest pieces tinted per tier, 3 shields, crown), normalised at runtime to the rig's shoulder width; procedural pieces remain for helmets/legs/boots/gloves/cloaks/pack. Cloaks stream back with speed (PlayerView._update_sway). Preview in the backpack shows armour only when enabled. 7184 tests green.
PROBLEMS: library boots/gloves have unclear orientation (kept procedural); no library helmets/greaves exist; hair sway not done; durability-break does not broadcast EVT_LOOK to others; cloak sway not verified on a phone.
NEXT: helmets/greaves/boots models (Lyra/Nova?), hair sway, phone check.

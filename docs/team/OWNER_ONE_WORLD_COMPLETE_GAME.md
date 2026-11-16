# OWNER DIRECTIVE — ONE COHERENT WORLD, COMPLETE GAME, OFFLINE-FIRST / ONLINE-READY

**Date:** 2026-11-16  
**Priority:** P0 / product architecture / release-blocking  
**Applies to:** EVERY AI agent and every future handoff working on GreenLand.

## 0. Owner's exact product decision

The owner has clarified the central architectural mistake:

GreenLand must NOT be ten unrelated maps or ten separately invented world layouts. The target is **one coherent, carefully designed overworld** containing its islands, landmasses, regions, biomes, seas, rivers, mountains, caves, settlements, resource areas, dungeons, landmarks and buildable places.

The owner's comparison to Utopia: Origin describes a shared canonical world layout that can be selected/entered through multiple equivalent world/server instances (the owner refers to ten). Treat these as **ten realms/shards/instances of the SAME WORLD**, not ten different maps with unrelated terrain, biome layouts or content placement. The exact production count/configuration must be data-driven; do not hard-code ten copies of the map.

A player should recognize the same world geography whichever realm they enter. Realm-specific player activity and persistence may differ, but the underlying designed world map, island identities, landmarks, biome geography and authored spawn/resource rules must remain coherent and equivalent. Do not make ten different maps merely because there are ten realm/server choices.

**Confirmed current-source finding (main at 2026-11-16):** this is not merely a suspicion. data/maps.json defines ten named map entries with different seed_offset values. src/sim/systems/map_system.gd explicitly declares "Ten parallel maps (1–10)", seeds one portal per destination, runs WorldGenerator.generate_initial separately for each map_id, charges portal_cost, changes the player's map_id on travel, and generates resources per map. This is the exact architecture the owner is correcting. The current code must be audited and deliberately migrated from ten parallel map identities/layouts to one canonical world plus realm/shard instances. Do not preserve the current portal-ring map travel as the main realm-selection model unless it is repurposed to a meaningful in-world transport between regions/islands. Preserve save compatibility and inventory/progression.

If the current data/maps.json, MapSystem, portals, lobby selection or save schema models the ten entries as ten independent map layouts, audit and migrate that architecture. Preserve existing player saves and content where possible; do not delete systems or data blindly.

## 1. World architecture — the most important requirement

Design and implement a canonical world definition, for example world_id = greenland_world, with:
- One coordinate system and one authored world topology.
- A coherent map boundary/streaming model and connected navigation between regions.
- Islands and landmasses placed within the same world geography; ocean/shore/river/underwater transitions must make sense.
- Authored region/biome boundaries, climate, elevation, vegetation palettes, resource ecology and creature habitats.
- Named landmarks, villages/ruins, caves, dungeons, boss arenas, rare-resource sites, ports/boats/bridges/portals where appropriate.
- Buildable plots/territories and placement rules that respect terrain, collision, protected areas and other players' structures.
- A world content registry that binds every model/resource/creature/structure to a semantic role, valid biome/region, scale, orientation, ground offset, collision profile, spawn density, respawn policy and (where applicable) time/weather conditions.
- One canonical authored map layout consumed by all realm instances. Realm configuration may define population, persistence namespace, events and ownership, but must not silently generate a different unrelated geography.

Do not confuse:
1. **World map / geography** — the one designed GreenLand world.
2. **Realm/server instance** — one copy of that same world for a population of players.
3. **Region/biome/island** — a location inside the one world.
4. **Dungeon/interior/encounter** — a contained gameplay space, which may be instanced if needed.
5. **Lobby/map selector** — a realm selector, not a selector between ten unrelated world designs.

A map screen may show the whole world and allow zoom/pan, island/region labels and player markers. Selecting a realm should enter the same geography in that realm, not load an unrelated map.

### 1.1 Placement and ecology are P0, not optional polish

The owner specifically identified the Dragon Grass / dragon spawn example: a rare plant must not appear at an arbitrary place merely because its biome tag overlaps the dragon's biome. A plant, creature, resource, dungeon, treasure and boss must be placed according to authored ecology and gameplay purpose.

Implement a **Habitat / Spawn Zone / Landmark / Resource Site** layer:
- Dragon Grass belongs to defined dragon habitat / feeding / nesting regions, not directly on top of the dragon spawn point.
- Dragon spawn locations need a clear arena/nest/roaming radius, safe spacing from gatherable nodes and player build plots, and valid ground/nav/collision.
- Rare plants need their own authored patches, density, respawn timer and collection radius.
- Creatures need habitat bounds, patrol/roaming areas, spawn caps, time/weather rules and respawn rules.
- Resources need valid terrain slope/height, clearance, spacing, gather node type and respawn policy.
- Dungeons/bosses need authored entrances, approach routes, encounter space, exits and reward locations.
- Decoration scatter must never override gameplay-critical placement.
- Use deterministic seeds for decorative variation, but authored anchors/zones for important content.
- Add visual/debug overlays or reports to inspect all placements and detect overlaps, invalid terrain heights, out-of-bounds objects and blocked routes.

The world must look intentionally designed by a level designer, not like independent random systems dropped on top of one another.

## 2. Complete game — integrate, do not merely launch

The requested deliverable is a complete, coherent game experience using the code, scenes, models, animation, audio and gameplay systems already in this repository. A booting APK, a large source tree, a green static check, or disconnected feature demos are NOT completion.

Audit every existing feature and connect it to the same player/world/inventory/save/quest/UI rules. Reuse and improve working systems. Do not rewrite everything from zero, remove existing gameplay, or add isolated duplicate systems without a documented technical reason.

The final playable loop must include at minimum:
- launch, lobby, hero selection and realm selection;
- enter the canonical world and understand where the player is;
- movement, camera, collision, interaction prompts and map navigation;
- gather, inventory, item use, equipment, crafting and progression;
- food/water/health/stamina/survival as designed;
- combat, enemies, boss/dungeon, loot and healing;
- taming, pets, mounts and their real in-world behaviors;
- building, placement validation, storage and persistence;
- farming/production/fishing/cooking and other existing life systems connected to the world;
- tutorial/onboarding, objectives, clear feedback and useful UI;
- save, exit, relaunch and load with no lost/duplicated progress.

Every visible button must perform a real action. Every important item/model must have a valid use and a coherent place in the world. A system is not "done" just because its script or JSON exists.

## 3. Online is the final product; current development phase is offline-first

The owner's final game is intended to be ONLINE. However, **the current development phase must focus on making the complete game work offline first**. Do not block core gameplay on an online server and do not prematurely build an expensive always-on MMO backend.

Architecture must be online-ready and low-cost:
- Keep the deterministic/core gameplay simulation and the majority of moment-to-moment play local/offline where safe.
- Offline mode must support the complete single-player gameplay loop, local save/load, world exploration, gathering, crafting, combat, building and NPC/creature behavior.
- Define clean service boundaries for identity, realm selection, account sync, shared-world state, housing ownership, trading/economy, clans/chat, PvP/co-op, leaderboards and live events.
- When online is added, use authoritative server validation for shared state, player identity, inventory/currency transfers, housing ownership, trades, PvP outcomes and anti-cheat-sensitive actions. Never trust a client to mint currency/items or overwrite another player's state.
- Do not run a dedicated high-cost real-time server for every cosmetic, AI tick or offline action. Prefer lightweight services, event-driven sync, batching and low-frequency persistence where the game design permits.
- Keep a local save plus a sync/outbox/conflict-resolution boundary so offline progress can be reconciled safely when the player reconnects. Define which actions can be replayed and which require server validation.
- Do not claim that a client-authoritative offline save is secure for competitive online play. Online competitive/shared state must be validated by the server.
- Realm/shard count and capacity must be configuration-driven; ten is the owner's reference target, not a reason to run ten costly servers during offline development.
- Preserve LAN functionality if already present, but do not confuse LAN with the final online service architecture.

Current phase acceptance: all core play is genuinely usable offline; online service interfaces and data ownership are documented and do not require rewriting the gameplay core later. Full public online services are a later phase after the offline game is coherent and stable.

## 4. Mandatory audit before more feature work

First build a source-of-truth matrix:
- all world/map/realm/portal systems and their current meaning;
- all world-generation, terrain, chunk-streaming and map-screen systems;
- all resource/plant/creature/boss/dungeon spawn systems;
- all runtime models and asset catalogs and where each is actually used;
- all player, pet, mount, building, inventory, crafting, quest, save and UI systems;
- all online/LAN/server modules and which state is local vs shared;
- all automated tests, CI workflows and Android export paths.

For every feature label it:
- CONNECTED_AND_PLAYABLE
- IMPLEMENTED_BUT_NOT_INTEGRATED
- PARTIAL_OR_PLACEHOLDER
- MISSING
- BROKEN_OR_REGRESSION

Cite concrete files, data IDs, scenes, tests and screenshots. Do not mark something playable based on the existence of a script.

Then create a dependency-aware integration plan. Resolve architecture contradictions before expanding content. In particular, inspect whether the ten current map IDs are separate layouts, server realms, or something else; document the actual current behavior and migrate deliberately to the canonical-world model.

## 5. Team assignments and collaboration

All seven members must read docs/team/README.md, ROSTER.md, BOARD.md, NEXT_AI_PROMPT.md, this directive, their own brief and all seven latest logs before work. Start from the latest main. Respect ownership and register cross-team dependencies in BOARD.

- **Atlas:** product integration lead; realm selection vs world-map navigation UX; one coherent lobby → realm → world flow; HUD, onboarding, map UI, integration and acceptance checklist.
- **Cedar:** canonical world geography/topology, island/region/biome layout, terrain, landmarks, habitat/spawn zones, resource ecology, dungeon/boss placement, collision/grounding and world validation tools.
- **Ember:** creature habitats/AI/roaming, taming/pets/mounts, locomotion and animation integrated into the same canonical world and its zones.
- **Nova:** item/resource/recipe/economy/progression data consistency, gathering and production loops, save-compatible player inventory and balance.
- **Orion:** online-ready architecture and low-cost service boundaries; identity/realm/session/shared-state ownership, offline sync contract, LAN preservation. During this phase document and prepare interfaces; do not divert effort into expensive always-on online infrastructure.
- **Lyra:** select and integrate existing licensed art into the actual world; semantic model catalog, correct scale/orientation/materials/collision and region-specific art palettes. No bulk asset dumps.
- **Quill:** runtime integration, player/camera/touch controls, performance, test automation, CI and Android APK pipeline; help prove the full offline loop.

Atlas coordinates integration and must prevent parallel agents from creating competing world/map systems. Cedar owns world geography and placement rules. Any shared-file change requires BOARD coordination.

## 6. Required tests and evidence

- Unit/integration tests for canonical world identity, realm equivalence, region traversal, spawn-zone constraints, resource/creature separation, build-plot validation, persistence and offline save/load.
- Add a deterministic test proving two realm configurations load the same canonical world topology and authored landmark/region IDs while retaining separate realm state where intended.
- Add world validation that fails on invalid placements: objects below/above ground tolerance, critical overlap, spawn inside solid props, resources on invalid slopes, blocked entrances and overlapping build plots.
- Test offline mode with networking unavailable; no gameplay feature may hang waiting for a server.
- Test save migration and existing save compatibility.
- CI/headless tests and resource imports must pass. Report exact commands and counts.
- Capture representative world-map and in-game screenshots; screenshots are visual evidence, not device verification.
- Export a fresh Android APK from successful CI.
- REAL DEVICE VERIFIED is separate: record device model, Android version, duration, FPS/frame pacing, crashes, touch behavior and save/reload result. Do not claim it without a real test.
- Final acceptance requires a coherent end-to-end offline game session of at least 30 minutes, not just a boot test.

## 7. Delivery and reporting rules

- The output APK must represent a coherent game, not a launcher plus disconnected systems.
- Report CI VERIFIED, AUTOMATED TEST VERIFIED, VISUAL REVIEWED, and REAL DEVICE VERIFIED separately.
- Each agent updates only its own log and its BOARD work item with files, commit, tests, evidence, blockers and next dependency.
- Small reviewable commits; no force push; preserve teammates' work and existing saves.
- Do not promise completion dates without evidence.
- Do not ask the owner to make programming decisions or inspect source code. Explain decisions in plain Persian and present concrete progress.
- The owner explicitly says he is not a programmer and expects the team to deliver the finished playable application. Do not shift implementation, integration or technical acceptance onto him.

## Owner's final instruction

**Deliver one complete GreenLand game built around one coherent canonical world, not ten unrelated maps. Make it work offline first, architect it for a future low-cost online game, and only call it finished when the APK is genuinely playable end-to-end.**

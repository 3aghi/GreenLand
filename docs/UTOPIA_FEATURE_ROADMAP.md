# Utopia: Origin feature roadmap (researched from public store pages and guides)

Goal: our own game with a similar feel. Original content only (no copied names, art or text).
Legend: DONE = implemented in code; PARTIAL = some gameplay/UI/visual work remains; TODO = not started. Test execution and runtime verification are recorded separately in HANDOFF_LOG.txt.

| Utopia: Origin feature | Our status | Where |
|---|---|---|
| Peace / Chaos (PvP) realms, shield for new players, switch later | DONE (server+HUD badge) | PvpSystem, HudUI peace badge; `progression.json` pvp |
| Survival needs: food, water, health, buffs from food | DONE | SurvivalSystem, food `effects` |
| Beacon towers = fast travel, discovered by walking | DONE (server+panel) | BeaconSystem, BeaconUI, buildings `beacon` |
| Hearth cornerstone for housing, respawn there | DONE (respawn); housing modules exist | SurvivalSystem._respawn_point, building `hearth_cornerstone` |
| Encumbrance: heavy inventory slows you | DONE (host + client speed; weight/capacity shown in bag) | Encumbrance, MovementSystem, InventoryUI, `progression.json` carry |
| Taming horses/mounts and pets that fight | DONE (stun -> favourite food -> role-specific capture tool; companion combat/level; rideable mounts; Ember Drake, Frost Lynx, Mossback Turtle and Cinder Hawk feed chains) | PetSystem, TamingSystem, VehicleSystem, `creatures.json` |
| Pet evolve / merge / star / expedition | PARTIAL (star fusion, feeding, rename, pounce/mend skills, role-specific capture tools added; forms and expeditions remain) | PetManagementSystem, PetSystem; TODO evolution forms, expeditions |
| Backpack with item grid, weight, equipment and 3D avatar preview | PARTIAL (reference-inspired screen and equipment slots; no final art/armor rigging) | InventoryUI, ModelPreview, Encumbrance |
| Pet stable with companion/mount tabs, stats, skills and merge | PARTIAL (functional management panel; final art and in-world animation remain) | PetsUI, ModelPreview, PetManagementSystem |
| Mount increases carried load | DONE (profile-driven cargo bonus feeds Encumbrance capacity) | PetManagementSystem, Encumbrance, data/modules/petui_profiles.json |
| Farming: crops, cooking with buffs, cooking cauldron | DONE (crop fields, 15 crops, cooking buffs, expanded regional ingredients and recipes; animal production UI still partial) | FarmingSystem, data/crops.json, `items.json`, `recipes.json` |
| Combat with dodge and skills | DONE (6 abilities on HUD buttons A/B) | AbilitySystem, SkillsUI |
| Elixirs: temporary buffs, plus permanent "internal" elixirs | PARTIAL (temporary potions) | items consumable; TODO permanent attribute elixirs |
| Weapon/armor sets, transformation (upgrade), enchant rune stones | PARTIAL (tiers, enchant exists) | EnchantSystem; TODO weapon upgrade/transform |
| Bosses and dungeons (Sand Temple, Moon Palace style) | PARTIAL (one starter ruin) | DungeonSystem; TODO more dungeons, boss mechanics, treasure chests |
| Treasure maps and clue hunting | TODO | idea: map item -> hidden chest coordinates |
| Fishing, ornamental fish for decoration | PARTIAL (biome catches include rare Thunderfin; ornamental collection still TODO) | FishingSystem |
| City-state / tribe system, elections | TODO (needs online server) | |
| Vehicles / spaceship | TODO late | |
| Instruments (piano, bells) | TODO late | |
| Weekly events ("commission") | TODO | idea: world flags + QuestSystem |

## Research notes (official Utopia: Origin pages, used as mechanic references only)
- The official mount guide describes a three-step capture loop: weaken/stun, feed preferred food until hearts appear, then use a capture item. It also describes mounts increasing carry load: https://utopia.herogame.com/detail/715.html
- The official capture tool guide distinguishes saddles for mounts, snares for combat pets, and collars for farm animals: https://utopia.herogame.com/m/info/2018/1112/674.html
- The official animal-production guide describes farm pets producing resources over time using a production frame and feed: https://utopia.herogame.com/gl/724.html
- The official app-store description now also mentions partner expeditions, carry-load relief and fishing/ornamental fish: https://apps.apple.com/xk/app/utopia-origin/id1433399529

## Supplied screenshot design notes
- Backpack reference: dense 5-column item grid, stack counts, weight/capacity at the top, separate clothes/armor tabs, equipment slots and a full-body 3D character preview. GreenLand now has a 4-column grid, weight/capacity including mount bonus, equipment slot tiles and a procedural character preview; final armor attachment/texture art remains a later graphics task.
- Pet reference: separate companion/mount collections, pet merge tab, central 3D creature preview, level/EXP/max-level, HP/attack/defense/magic factors, star rank, skills, call and release actions. GreenLand now has the first functional version of these controls and server-authoritative pet growth/merge/skills.

## Suggested next build order
1. Install/use Godot 4.3+ and run import + all tests; inspect the new bag and pet panels at phone landscape resolution, fix parser/layout/runtime issues first.
2. Finish pet gameplay: hunger/happiness decay, pet storage/kennel, farm-pet production UI, gather/carry companion roles, and expedition rewards.
3. Finish mount gameplay: stamina, jump, swimming/flying profiles, mounted attacks and speed/cargo balancing.
4. Add treasure maps/chests, more dungeons and boss phases.
5. Add weapon transformation, permanent elixirs and NPC story chains.
6. Only after gameplay is stable, replace primitive placeholders with optimized original models, animations, materials and audio.


## GreenLand 020 implementation notes
- Contextual world gathering now has a dedicated hand button. The combat button remains a sword; gather targets highlight the hand button and play a short reach animation.
- ItemTile uses original vector 2D pictograms with semantic silhouettes for plant, mushroom, fish, ore, stone, wood, crystal, shell, feather, egg, bottle, grain and dragon item families. 3D world node visuals remain independent.
- Remaining high-value researched gaps to implement in future phases: weathered treasure maps/clue chests, ornamental fish tanks, farm-animal production frames, pet expeditions, additional multi-phase dungeons/bosses, permanent elixirs, weapon transformation and tribe/city-state social systems.

## Handoff 021 status update
- Treasure maps/compass and host-validated dig: implemented as a compact first pass.
- Ornamental fish/bait/aquarium: implemented, including owner-only tank stocking/collection and simple 3D fish display.
- Companion expeditions: implemented with a short 3-minute timer and reward claim.
- Farm animal outputs: existing chicken eggs/cow milk/wool remain; pig truffles and rabbit fur now join the same stored-product flow.
- Remaining Utopia-inspired depth: longer expedition routes/risks, treasure clue triangulation, more aquarium species, stable/coop/feed trough, mount stamina/flight and boss/dungeon variety. These still need playtesting before more breadth.

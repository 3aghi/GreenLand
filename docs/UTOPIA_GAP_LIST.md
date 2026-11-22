# Utopia Origin vs GreenLand — Gap List (updated)

## Implemented in recent passes
- Stamina + HUD gauge
- Tree climb escape
- Magic draw (lightning / heal / wall / fly) + MagicDrawUI
- Modular house pieces (floor, wall, door, roof, stairs)
- Tame loop: stun → feed → collar/snare capture
- Livestock production (cow/sheep/chicken) + collect produce
- Raft vehicle on water
- Clothing warmth (fur coat)
- Treasure map dig
- World boss altars + boss creatures
- Soft tutorial tips + first-30-minutes guide banner
- Finger-drawn magic canvas (zigzag/circle/triangle/V recognised, tilt tolerant) — `gesture_recognizer.gd`, `magic_draw_ui.gd`
- Original Mega-Drive style soundtrack: 10 area themes + flight theme (`tools/music`, `music_director.gd`)
- 10 maps, portals, safe zones, Wi-Fi lobby, sleeping bag, etc.

## Still thinner than Utopia (future polish)
- Superior farm / water pump tribe bonuses
- Full boat physics / sail
- Boss loot tables depth
- Adventure guild content


## Owner-requested gameplay pillars — expanded research (2026-11-22)

These five pillars are the requested player-facing scope for comparison with Utopia: Origin. This is a research/backlog clarification only: it does not authorize new implementation while the owner's 2026-11-20 release-freeze directive is active. Existing GreenLand systems must be audited and connected before any new feature work.

1. **Housing and property**
   - Core loop: gather region-specific materials → craft building parts/facilities → claim a home plot → construct, decorate, store resources and use the home as a persistent base.
   - Research details: modular pieces and building recipes; facility placement; home/respawn relationship; saved/reusable house designs and blueprint exchange; tribe/community building.
   - GreenLand comparison: modular house pieces and home systems exist in source; verify placement, persistence, storage, decoration and blueprint workflow as one playable loop.

2. **Creatures, taming and pets**
   - Core loop: locate a species in its habitat → prepare its preferred feed and capture tool → weaken/stun where required → feed until tame-ready → capture with the role-specific tool → manage, ride, fight with, breed/produce from, merge/evolve or dispatch the companion.
   - Distinguish roles: mounts, combat companions and farm animals; do not collapse them into one generic pet type.
   - Research details: multi-ingredient feed recipes, mount cargo/flight/water traversal, pet merge/evolution, pet stars and companion expeditions.
   - GreenLand comparison: taming, pets, mounts and animal production exist in source; verify species-specific behavior, UI, animations, stable/production and progression integration.

3. **Ships, vehicles and exploration**
   - Core loop: prepare a vehicle and supplies → travel across water or difficult terrain → discover islands/biomes/ruins → collect region-exclusive resources → return, trade or continue exploring.
   - Research details: boats/warships, passenger mounts, flying mounts, floating islands, underwater areas, air/spacecraft, vehicle-mounted weapons and contested loot expeditions.
   - GreenLand comparison: raft, vessels and other vehicle systems are present in source; verify sailing physics, water traversal, docking, passenger/crew interaction, cargo, combat and persistent world navigation.

4. **Dungeons, mini-bosses and world bosses**
   - Core loop: discover an entrance or event → form a party / prepare gear → pass hazards, mechanisms and staged encounters → defeat elites and bosses → earn unique materials, gear or progression items → unlock harder content.
   - Research details: multi-room ruins, level/team requirements, automatic party matching, hidden merchants, rune rewards, boss raids and region-specific world bosses.
   - GreenLand comparison: dungeon and boss foundations exist; verify multi-stage encounter flow, readable attack patterns, reward tables, exit/re-entry behavior and meaningful unique drops.

5. **Living activities and home life**
   - Core loop: farm, fish, cook, collect animal products and decorate the home; turn those activities into food buffs, trade goods, collections and social play.
   - Research details: fishing bots and special bait, ornamental fish/aquariums, shared cooking cauldrons, instruments/music sharing, crop and animal production, display/collection systems.
   - GreenLand comparison: fishing, cooking, farming, animal products and aquarium/activities code exist; verify their UI, production timers, collection, persistence and multiplayer interactions.

### Player-level mechanics confirmed in deeper video/guide research

- **Rare mount taming is a preparation quest, not a one-click unlock.** Himawari Origins' Rune Dragon video (2021-06-17) identifies Dragon Tree Island as its habitat and lists a specific feed chain: Setting Sunflower + Rune Essence Feed + 90 Ray Fish. The guide also records separate land speed, carry load and flight-speed stats. This is a strong model for GreenLand's rare-creature loop: habitat knowledge + rare ingredients + a dedicated capture attempt + useful mount stats. [Player video](https://www.youtube.com/watch?v=DdqX6n3s4NM)
- **Creature knowledge can be an in-world player reference.** MrGuider's player guide describes inspecting an animal to reveal its preferred food, feeding it until the "ready to capture" state, then using the correct capture item (mount saddle vs pet collar). It also describes item repair, long-distance supply preparation, death-bag recovery and the level-gated PvP/Peace distinction. [Player guide](https://www.mrguider.org/cheats/utopia-origin-guide-tips-cheats-strategy/)
- **Rune progression has several linked gates:** mine rune ore for Rune XP → reach the required rune level → combine category/quantity/level-compatible runes at the Rune Magic Table → unlock the spell in the handbook → equip up to two spells → authenticate and equip Rune Stones to improve damage/effect. This is more substantial than simply collecting a spell scroll. [Apptopia version-history detail](https://apptopia.com/ios/app/1433399529/about)
- **Rare species are deliberately habitat-bound.** The 2021 Noons Island roster distinguishes Cloud Eagle and its evolved Blade Cloud Eagle, Magic Dragon and evolved Arcane Dragon, Sky Ray, Mountain Goat and rare Rune Dragon. That creates a useful pattern for region ecology and evolution tiers. [Player walkthrough: Rune Dragon](https://www.youtube.com/watch?v=rpFYcNDQ67A)
- **Do not overstate treasure drop sources.** The accessible player-video search did not yet establish a reliable exact table for which mobs drop weathered maps or whether fragments come from mini-bosses. The only verified acquisition rule remains "find a weathered map"; the authentication and tracking chain is explicit in the 2022 game listing. Keep GreenLand's rare-creature/elite/boss fragment drops as an intentional design choice, not a claimed Utopia fact.

### More systems found in the older update trail

- **2021 — Noons / Dragon Tree floating islands:** five elemental sky islands; runes are gathered while exploring/mining, leveled and fused at a craftable Runic Magic Bench (level gate); rune combinations depend on element, quantity and level. Rune Ghost guardians protect island treasures, while Rune Dragon is a world boss that can also be tamed as a mount or battle pet. Player walkthroughs describe a separate four-player underground ruin with stage hazards, unknown creatures, bosses, automatic matchmaking and a merchant who exchanges gathered items for supplies / rune rewards.
- **2021 — underwater world:** Sea World / Sleeping Sea opens through an Ancient Sleeping Altar (Beacon). The creature roster includes tameable defensive turtles and marine dragons with control/healing roles. Undersea bosses can drop a Dreaming Egg that hatches into a special mount or combat pet.
- **2022 — Silent Sea expansion:** underwater traversal and diving, unique deep-sea fish and creatures, hidden chests, deep-sea bosses and new weapon transformations. Combat pets can fight both above and below water; underwater materials are used in weapon/armor transformation recipes.
- **2022 — Moon Palace and Kun Peng spacecraft:** a world landmark tree transports players to the Moon Palace. A tribe dock launches a spacecraft into Xianjia Cave; players can install turrets, fight other ships and steal loot brought back from the cave. This is a repeatable group expedition / vehicle-combat loop, not just a travel animation.
- **2023 — Sand Temple and assembly progression:** a desert plant clue is required to reveal the secret entrance; traps and enemies guard the trial. Elaine VII is a boss that can become an ally after its trial; Anubis Avatar requires collecting separate part plans and materials before assembly/awakening. A weekend rotating commission adds a time-windowed world activity.
- **2024–2025 — longer-term content structure:** Valhalla / Sanctum of Brave Soul, Hearth Boss Freya, named high-tier weapon/armor series, pet-star progression, then Huaxu Galaxy, Shenlong Rift, Adventurer's Guild stages and a Starter's Camp. These point to a visible endgame ladder and a stronger onboarding path, not just isolated map drops.

### Treasure-map hunting — special mechanic requested by the owner

Keep this as a distinct exploration/reward loop, not merely a generic chest:
- **Utopia-confirmed flow:** obtain a weathered map → take it to the library NPC for authentication → receive a sealed scroll / usable map → use a tracking device to locate the hidden treasure → travel to the site and claim the reward.
- **GreenLand design direction requested by the owner:** make map fragments a reason to hunt dangerous wildlife. Candidate sources include mini-bosses, rare creatures, elite enemies and powerful regional monsters. Fragments can be assembled into a readable clue/map; the player then decodes it, tracks the location, faces the site's hazards/guardians and digs or opens the cache.
- **Evidence boundary:** the public Utopia 3.1 store changelog confirms weathered maps, library authentication, sealed scrolls and tracking with a mysterious walkie-talkie. It does **not** establish that every map or fragment drops specifically from mini-bosses/rare creatures. Treat that drop-source loop as the owner's GreenLand design proposal until player footage or a detailed guide confirms the original game's exact acquisition rules.
- **GreenLand comparison:** treasure decode/search and short companion expeditions are already present in source; compare the existing implementation before proposing more code. The longer-term gap is richer clue progression, multiple clue sources, dangerous site guardians, region-specific treasure tables and meaningful return rewards.

### Player-created research sources (discovery first; changelogs only cross-check)

The following player videos/guides were located. Their metadata/descriptions provide useful leads; this is not a claim that every video has been watched end-to-end.

- Fomix — [Utopia: Origin - An Incredible Survival Game with Crafting](https://www.youtube.com/watch?v=DBcqqdqmkuA) (2019-01): early survival, house/fire protection, pony feed and taming, exploration, dangerous ruins and treasure guarded by monsters.
- ZeL Gaming — [Utopia:Origin - Pet Merge Recipes](https://www.youtube.com/watch?v=jaZ0IEZSUS8) (2019-03): concrete merge-stone quantities and Sky Arena currency source for dragon/giant pet merge tiers.
- JhamFrost — [Northrend Hornbill Mount | Ice Bird | How to Tame](https://www.youtube.com/watch?v=tWUnWB5E3f0) (2019-08): difficult/expensive flying-mount capture, feed preparation and taming sequence.
- Nande Kun — [Garden Blueprints | Hearth Design](https://www.youtube.com/watch?v=NVb-iaZh94w) (2020-08) and [Starry Blueprints | Hearth Design](https://www.youtube.com/watch?v=SJwrSstq384) (2020-09): player-shared home designs, blueprint locations, bonus items and repair timing.
- BCloud GamErz — [New Update!! New Pet, Mount and Pet merge!!](https://www.youtube.com/watch?v=uA82PI7WDlA) (2020-07): player coverage of a new boss, pet, mount, pet merge and items.
- Himawari Origins — [Rune Magic Level 6 (Combination & Review)](https://www.youtube.com/watch?v=CaPj4MiT_6U) (2022-03): player demonstration of rune-magic progression and seven level-6 spells.
- JGuideMaster / Beia Master — [More About the New Dungeon! New Rune Magics](https://beiamaster.blogspot.com/2021/04/more-about-new-dungeon-new-rune-magics.html) (2021-04): four-player level-20+ dungeon, automatic team matching, staged hazards/creatures/bosses, a merchant and rune-stone rewards.

- Tunder Wolf Gaming — [Sand Temple guide (six sealed chests)](https://www.youtube.com/watch?v=LAB6zpA_GC0) (2023-09): player walkthrough of the Sand Temple reward route; [tame Ammit and Maahes](https://www.youtube.com/watch?v=MTjFS9WXpus) (2024-01): creature locations and feed preparation. The channel also has player guides for the Temple of Heroes and Anubis Avatar.
- Ali.cAlisthenics — [player channel](https://www.youtube.com/@alinazaramir05): indexed uploads include solo Sand Temple completion, Elaine VII battle-pet material farming, Bone Dragon taming, Old Days Shelter / Mecha Core farming and Time Realm floors. These are promising later-era gameplay leads; individual videos should be inspected before extracting exact mechanics.

### Cross-check references
- App Store version history: [Utopia: Origin](https://apps.apple.com/us/app/utopia-origin/id1433399529) — use to verify version/date and named systems, not as the sole source for how players actually use them.
- Player-created video and guide links above are the primary discovery leads. Official pages and patch notes are secondary validation.

## Code audit — 2026-11-15 (source review; runtime status is separate)

This section supersedes any older TODO wording above where a feature is now present in source. “Implemented in code” does not mean Godot/mobile playtest verified.

### Confirmed in GreenLand source
- Survival: health, hunger, thirst, stamina, body temperature, wetness, weather exposure, campfire warmth, regeneration and respawn — `src/sim/systems/survival_system.gd`.
- World and exploration: procedural terrain, chunk streaming, multiple maps, portals, map travel, minimap/world map, safe zones and resource-node growth — `src/sim/world_generator.gd`, `src/client/chunk_streamer.gd`, `src/sim/systems/map_system.gd`, `src/sim/systems/world_growth_system.gd`.
- Gathering, inventory, equipment, encumbrance, crafting, cooking and modular building — `src/sim/systems/gather_system.gd`, `inventory_system.gd`, `crafting_system.gd`, `cooking_system.gd`, `building_system.gd`.
- Farming and animal products, plus stable/storage/breeding/mount stamina work recorded in the 024 handoff — check current `data/crops.json`, `data/creatures.json`, `src/sim/systems/farming_system.gd` and the latest stable/animal reports before extending.
- Taming, pets, companion combat, mount and vehicle systems — `src/sim/systems/taming_system.gd`, `pet_system.gd`, `vehicle_system.gd`, `creature_ai_system.gd`.
- Combat, abilities, skills, progression, bosses, dungeons and quests — corresponding systems under `src/sim/systems/`.
- Fishing exists as a simulation system. Treasure-map decode/search, short companion expeditions and owner aquarium stocking/collection exist in `src/sim/modules/greenland_world_activities.gd`.
- Social/network foundations: chat, clans, PvP, trade, ENet/LAN/loopback transport and dedicated-server code exist; the board still tracks gaps in role-authoritative clan storage, reliable Wi-Fi join UX and network diagnostics.
- Runtime animation: player/creature walk and run, distance-driven gait, idle, attack, gather, mine, chop, cast, hurt, wave and death pose support exist in `src/client/animation_driver.gd`; not every species has a finished unique clip/rig mapping.

### Utopia-inspired systems that remain thinner, partial or need explicit verification
- Water gameplay: true player swimming, oxygen/depth pressure, underwater traversal/biome interactions; raft is not equivalent to full sailboat physics.
- Mount depth: species-specific mount jump, swimming/flying controls, mounted combat, mount animations and full stamina/cargo balance.
- Creature depth: distinct attack/turn/idle/death animations for each rig family; wildlife schedules, territory, pack behavior, flee/forage, juvenile/adult growth and persistent breeding outcomes.
- Home depth: complete production-frame/automatic trough loops, water pump/farm upgrades, richer storage and decoration interactions.
- Exploration depth: multi-room dungeons with locks/keys/puzzles/encounters/reward/exits; multi-phase bosses with telegraphed attacks and distinct loot; treasure clues/triangulation and longer risky expeditions.
- Progression depth: permanent attribute elixirs, weapon transformation paths, richer equipment sets, NPC story chains and adventure-guild commissions.
- World/social depth: tribe/city-state territory and election loop, seasonal/weekly events, persistent cooperative projects and later shared-world services.
- Presentation depth: unique character/creature animation clips, mounted/swim/fly animation, hit/death reactions (new runtime integration now added), better SFX, underwater/biome ambience, and mobile-safe LOD/instancing.

### Work ownership (avoid duplicate edits)
- Atlas: HUD/menu/loading layout, tutorial and quest presentation/integration.
- Cedar: terrain/biomes/resources/maps/dungeons/boss/world activity generation.
- Ember: creature rigs, species AI, taming, pet and mount simulation/animation contracts.
- Nova: item/recipe/economy/progression balance.
- Orion: multiplayer/clan/PvP/server/network.
- Lyra: art assets/models/character/weapon/plant/VFX/audio.
- Quill: camera/touch/runtime animation integration, mobile runtime quality/performance and regression/CI support.

### Reference boundary
Official Utopia store descriptions mention shelter and night threats, gathering/building, taming mounts, combat/ruins/treasure, partner expeditions, ornamental fishing, city-state/underground areas and instruments. Use these only as mechanic references; GreenLand must retain original code, names, models, art and balance. See:
- https://play.google.com/store/apps/details?id=com.herogame.gplay.magicminecraft.mmorpg
- https://apps.apple.com/us/app/utopia-origin/id1433399529
- https://apps.apple.com/pg/app/utopia-origin/id1433399529

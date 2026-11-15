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

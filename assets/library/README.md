# GreenLand — Free Game Asset Library

This folder is the curated acquisition catalogue for GreenLand. It prioritizes assets that can be legally shipped in a commercial game, are practical to import into Godot, and can be optimized for mobile.

**Important status:** this catalogue is a sourcing/rights register, not a claim that the listed packs have already been downloaded, imported, or integrated. Every pack must be downloaded from its original publisher, its licence file preserved, and its mobile footprint reviewed before use.

## First-wave sources and packs

| Category | Source / pack | Contents | Licence / conditions | Source |
|---|---|---|---|---|
| Characters | Quaternius — Universal Base Characters | 6 humanoid base bodies, rigged; 20 hairstyles; FBX/glTF | CC0 on pack page; commercial use | https://quaternius.com/packs/universalbasecharacters.html |
| Characters + creatures | Quaternius — Ultimate / Animated packs | Rigged low-poly characters, monsters and animation-ready models | Check each pack page; many packs CC0 | https://quaternius.com/ |
| Animals | Gobkit — free animated animals | 10 rigged animated animals within its free catalogue | CC0 1.0; commercial use; no attribution | https://gobkit.com/freebies |
| Characters + animals + monsters | Gobkit — free GLB catalogue | 79 GLBs total: 38 rigged/animated characters and 41 nature props; animal set included | CC0 1.0 | https://gobkit.com/freebies |
| Fantasy world | Fantasy Forge — 144 Animated Fantasy Assets | 144 models, 479 named animation clips; creatures, characters, vegetation, buildings, props, weapons and mechanisms; two LOD tiers | CC0 1.0; commercial use and redistribution | https://isatern.itch.io/fantasy-forge-animated-fantasy-assets |
| Mixed props / characters | Vuena Free Mega Starter | 76 assets across 11 sample packs; rigged characters, animals, monsters, vehicles, winter and simulator props | CC0; commercial use | https://vuena.itch.io/vuena-free-mega-starter |
| Nature | Kenney Nature Kit | Trees, rocks, plants and terrain pieces; modular environment props | CC0; commercial use | https://kenney.nl/assets |
| Buildings / interiors | Kenney City Kit + Furniture Kit | Modular city structures, furniture and interior props | CC0; commercial use | https://kenney.nl/assets |
| Dungeons / fantasy props | KayKit Dungeon Remastered + Adventurers | Modular dungeon pieces, props, character assets | CC0 base versions; check individual pack page | https://kaylousberg.com/game-assets |
| PBR materials | ambientCG | Ground, stone, wood, metal, fabric and other PBR materials | CC0 1.0 | https://ambientcg.com/ |
| HDRI / models / materials | Poly Haven | Environment lighting, PBR textures and 3D models | CC0 | https://polyhaven.com/ |
| Additional textures | cgbookcase | Seamless PBR texture sets and decals | CC0 | https://cgbookcase.com/ |
| 2D/UI/audio | Kenney | UI elements, icons, sprites, input prompts, sound and music | CC0 | https://kenney.nl/assets |
| Sound | Sonniss GDC bundles | Large sound-effect collections | Bundle-specific licence; retain original licence/readme | https://sonniss.com/gameaudiogdc |

## Download and integration rules

1. Download from the publisher's original page; do not scrape or mirror third-party archives without redistribution permission.
2. Keep each original ZIP/GLB/FBX and its licence/readme in a clearly named source folder.
3. Record publisher, source URL, licence identifier, download date, file hashes, formats, and any attribution text.
4. Prefer GLB/glTF for Godot ingestion where available; retain Blender/FBX sources only when useful.
5. Generate mobile LODs, collision proxies, texture atlases and compressed textures as separate derived assets. Never overwrite the original.
6. Check rig orientation, forward axis, scale, skeleton compatibility and animation naming before assigning a model to a live character or creature.
7. Do not ship photoreal 4K/8K source textures on mobile by default. Derive 1K/2K variants and test memory/performance.
8. Preserve a per-asset manifest and update `CREDITS` for any licence requiring attribution.
9. Do not replace existing character/world assets until the owner has approved the in-game result and the owning team has verified it.

## GreenLand asset targets

- **Characters:** independent male/female player bodies, Hanieh as a distinct adult red-haired character, NPCs, merchants, villagers, bandits, bosses.
- **Animals:** forest mammals, birds, farm animals, fish, jellyfish, reptiles, insects and rideable creatures.
- **World:** forests, grass, flowers, rocks, cliffs, caves, ruins, towns, houses, docks, ships, airships, dungeon kits and biome-specific props.
- **Items:** tools, weapons, armor, backpacks, food, potions, ores, plants, crafting stations, furniture and loot.
- **Animation:** locomotion, swim, climb, mount, gather, mine, chop, combat, hit reactions, death, emotes and creature idles.
- **Presentation:** app icon, splash/loading art, HUD icons, inventory icons, map markers, VFX, ambient audio and UI sounds.

## Mobile quality gate

An asset is not "integrated" merely because it exists in this folder. It is accepted only after the owning team verifies import, materials, scale, orientation, rig/animation compatibility, collision, LODs, memory use and appearance in the actual Android build.


## Character acquisition shortlist — 2026-11-22

These are **verified source candidates, not downloaded or installed assets**. The source archive currently contains a different pack, Ultimate Modular Women; do not confuse it with these two animation-focused packs.

| Pack | Contents | Formats | Licence | Source |
|---|---|---|---|---|
| Quaternius Animated Women Pack | 4 textured human models; low-poly and smooth variants; Idle, Walk, Run, punch, sword attack, death, jump, sit, roll and more | FBX, OBJ, Blend | CC0-1.0; free for personal and commercial projects | https://quaternius.com/packs/animatedwomen.html ; creator post: https://www.patreon.com/quaternius/posts/free-animated-25029311 |
| Quaternius Animated Men Pack | 4 textured human models; low-poly and smooth variants; same broad locomotion and general action set | FBX, OBJ, Blend | CC0-1.0; free for personal and commercial projects | https://quaternius.com/packs/animatedmen.html ; creator post: https://www.patreon.com/quaternius/posts/free-animated-24703403 |

Acquisition gate: compare model names and file hashes against the current source archive, retain the original source files and licence evidence, then add only a small curated set of clearly adult, non-sexualized fantasy/adventure designs. These packs are FBX/OBJ/Blend rather than GLB, so they remain source candidates until an authorized conversion/import workflow is available. Do not copy them into runtime paths or select Hanieh before rig/skin/locomotion compatibility is verified.

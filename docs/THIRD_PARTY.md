# Third-party code and assets

Every external code or asset source used in the game must be listed here. Art/audio/models also go in `assets/CREDITS.md`.
Allowed licenses: CC0, MIT, Apache-2.0, BSD, CC-BY (with credit). Not allowed without explicit owner approval: GPL/AGPL, NC, ND, unlicensed.

| Name | Type | Source link | License | Files in this repo | Changes / notes | Added by |
|------|------|-------------|---------|--------------------|-----------------|----------|
| Ultimate Monsters Bundle | 3D models | https://quaternius.com (as supplied by owner as zip) | believed CC0, **unverified** (no licence file in zip) | `source_assets/model_library/ultimate_monsters/`, some copied to `assets/models/creatures/` | none (renamed to snake_case) | Atlas, 2026-11-14 |
| Cube World Kit | 3D models | https://quaternius.com (as supplied by owner as zip) | believed CC0, **unverified** | `source_assets/model_library/cube_world_kit/`, some copied to `assets/models/` | none; "Steve" omitted (brand-like name) | Atlas, 2026-11-14 |
| Ultimate Fantasy RTS | 3D models | https://quaternius.com (as supplied by owner as zip) | believed CC0, **unverified** | `source_assets/model_library/ultimate_fantasy_rts/`, some copied to `assets/models/` | none | Atlas, 2026-11-14 |
| 100 Avatars R1 | 3D models | unknown author (supplied by owner as zip) | **unknown — do NOT ship until confirmed** | `source_assets/model_library/avatars_100_r1/` only (not used in game) | 2 offensive names renamed; "Mickey Mousn't" and "Toad Ripoff" omitted (look-alikes of trademarked characters) | Atlas, 2026-11-14 |
| Animated Animal Pack | 3D models (rigged, animated) | https://quaternius.com (as supplied by owner as zip) | believed CC0, **unverified** (no licence file) | `source_assets/model_library/animated_animals/`, 11 copied to `assets/models/creatures/` | none | Atlas, 2026-11-15 |
| Animated Fish Bundle | 3D models | https://quaternius.com (as supplied) | believed CC0, **unverified** | `source_assets/model_library/animated_fish/` (library only) | none | Atlas, 2026-11-15 |
| Ultimate Food Pack | 3D models | https://quaternius.com (as supplied) | believed CC0, **unverified** | `source_assets/model_library/ultimate_food/`, `Carrot` used for `carrot_patch` | none | Atlas, 2026-11-15 |
| Ultimate RPG Items Bundle | 3D models | https://quaternius.com (as supplied) | believed CC0, **unverified** | `source_assets/model_library/rpg_items/` (library only) | none | Atlas, 2026-11-15 |
| Ultimate Modular Women Pack | 3D models (rigged) | https://quaternius.com (as supplied) | believed CC0, **unverified** | `source_assets/model_library/modular_women/` (library only; candidate for the realistic female character) | none | Atlas, 2026-11-15 |
| Lobby backdrop artwork | 2D image | owner-supplied animated GIF (owner says AI-made / own use) | owner's own artwork, private use | `assets/ui/lobby_bg.jpg` (first frame, upscaled 1920x1080) | upscaled with Lanczos + unsharp mask; motion (zoom/drift) is done in code | Atlas, 2026-11-15 |
| Lobby heroes (9) | 3D models (rigged) | Quaternius Ultimate Modular Women (via model_library) | believed CC0, **unverified** | `assets/models/heroes/*.glb` (adventurer, witch, medieval, punk, sci_fi_character, soldier, suit, worker, animated_woman) | none | Atlas, 2026-11-15 |
| Lobby scenery | 3D models | Quaternius cube_world_kit (crystal, crystal_big), pirate_kit (ship, dock), homely_house_set (cottage, tree), ultimate_fantasy_rts (castle), animated_animals (fox, deer) | believed CC0, **unverified** | `assets/models/lobby/*.glb` | renamed | Atlas, 2026-11-15 |
| Pirate Kit | 3D models | https://quaternius.com (as supplied) | believed CC0, **unverified** | `source_assets/model_library/pirate_kit/` (library only) | none | Atlas, 2026-11-15 |
| Homely House Set | 3D models | author not identified (as supplied) | **unknown — do NOT ship until confirmed** | `source_assets/model_library/homely_house_set/` (library only) | none | Atlas, 2026-11-15 |
| Wizard Tower | 3D model | by "Nick Slough" (Sketchfab-style file name; as supplied) | **unknown (Sketchfab models are often CC-BY / NC) — do NOT ship until confirmed** | `source_assets/model_library/wizard_tower/wizard_tower.glb` (library only) | none | Atlas, 2026-11-15 |
| Owner characters (Boy2, Girl2, GoldenDressGirl, WhiteWeddingDressGirl) | 3D models (static FBX, 0.97 M tris each, textures not included) | supplied by owner (file paths show author "Syerulizzat 3D"; original pack names AnimeGirlV1_4kPBR / GoldenDressGirl_Free / WhiteWeddingDressGirl) | **unknown — owner approved use in GreenLand; confirm before any public release** | `source_assets/model_library/owner_characters/` (originals), optimised rigged versions in `assets/characters/owner/` | decimated + auto-rigged (tools/owner_chars) | Atlas, 2026-11-16 |
| Cooking Assets (130 GLB) | 3D models | supplied by owner as zip (Sketchfab-style names) | **unknown — owner supplied** | `source_assets/model_library/cooking_assets/` (library only) | renamed to snake_case | Atlas, 2026-11-16 |

## Installed in the game (game id → pack / source file)

| Game file | Pack / source model |
|---|---|
| `assets/models/creatures/pig.glb` | cube_world_kit / pig |
| `assets/models/creatures/sheep.glb` | cube_world_kit / sheep |
| `assets/models/creatures/chicken.glb` | cube_world_kit / chicken |
| `assets/models/creatures/horse.glb` | animated_animals / horse |
| `assets/models/creatures/brown_horse.glb` | animated_animals / horse |
| `assets/models/creatures/white_horse.glb` | animated_animals / white_horse |
| `assets/models/creatures/wolf.glb` | animated_animals / wolf |
| `assets/models/creatures/grey_wolf.glb` | animated_animals / wolf |
| `assets/models/creatures/shadow_wolf.glb` | animated_animals / wolf |
| `assets/models/creatures/skeleton.glb` | cube_world_kit / skeleton |
| `assets/models/creatures/frost_lynx.glb` | animated_animals / fox |
| `assets/models/creatures/imp.glb` | ultimate_monsters / demon |
| `assets/models/creatures/woolpuff.glb` | animated_animals / alpaca |
| `assets/models/creatures/ember_drake.glb` | ultimate_monsters / dragon |
| `assets/models/creatures/glacial_wyrm.glb` | ultimate_monsters / dragon_evolved |
| `assets/models/creatures/rock_golem.glb` | ultimate_monsters / goleling |
| `assets/models/creatures/ancient_golem.glb` | ultimate_monsters / goleling_evolved |
| `assets/models/creatures/night_slime.glb` | ultimate_monsters / green_blob |
| `assets/models/creatures/rabbit.glb` | ultimate_monsters / bunny |
| `assets/models/creatures/cinder_hawk.glb` | ultimate_monsters / birb |
| `assets/models/creatures/reef_ray.glb` | ultimate_monsters / fish |
| `assets/models/plants/oak_tree.glb` | cube_world_kit / tree |
| `assets/models/plants/pine_tree.glb` | cube_world_kit / tree_ahbew2rrgq |
| `assets/models/plants/apple_tree.glb` | cube_world_kit / tree_s8xdt4fozz |
| `assets/models/plants/boulder.glb` | cube_world_kit / rock |
| `assets/models/plants/iron_vein.glb` | cube_world_kit / metal_block |
| `assets/models/plants/gold_vein.glb` | ultimate_fantasy_rts / gold_rocks |
| `assets/models/plants/crystal_node.glb` | cube_world_kit / big_crystal |
| `assets/models/plants/berry_bush.glb` | cube_world_kit / bush |
| `assets/models/plants/mushroom_patch.glb` | cube_world_kit / mushroom |
| `assets/models/plants/sunpetal_patch.glb` | cube_world_kit / flowers |
| `assets/models/plants/moonbloom_plant.glb` | cube_world_kit / flowers_0mxlgkye9p |
| `assets/models/plants/reed_patch.glb` | cube_world_kit / bamboo |
| `assets/models/plants/sugar_cane_patch.glb` | cube_world_kit / bamboo_xbpj13w3jq |
| `assets/models/plants/dragon_grass_patch.glb` | cube_world_kit / grass |
| `assets/models/plants/moss_patch.glb` | cube_world_kit / grass_small |
| `assets/models/plants/frost_lotus_patch.glb` | cube_world_kit / plant |
| `assets/models/structures/hut.glb` | ultimate_fantasy_rts / hut |
| `assets/models/structures/storage_chest.glb` | cube_world_kit / wood_chest |
| `assets/models/structures/mill.glb` | ultimate_fantasy_rts / windmill |
| `assets/models/structures/dock.glb` | ultimate_fantasy_rts / dock |
| `assets/models/structures/boat_dock.glb` | ultimate_fantasy_rts / dock |

| `assets/models/creatures/cow.glb` | animated_animals / cow |
| `assets/models/creatures/bull.glb` | animated_animals / bull |
| `assets/models/creatures/sky_stag.glb` | animated_animals / stag |
| `assets/models/plants/carrot_patch.glb` | ultimate_food / carrot |

Notes: the packs face +Z, the game expects -Z, so every creature has a `<id>.rot` sidecar with `180`. This is **unverified in a render**. Horse ids, wolf ids share one source model each. Style is mixed (blocky Cube World animals vs smoother Monsters); a Lyra decision for consistency.

## Flora library (CC BY 4.0, 2026-11-15, Atlas)
Eight owner-supplied Sketchfab models (authors and links: `assets/CREDITS.md`), kept whole in `source_assets/model_library/flora_cc_by/` and split with `tools/flora/export_flora.gd` into `assets/models/flora/*.glb` (catalogue: `data/flora.json`, loader: `src/client/flora_kit.gd`).
Resource-node overrides in `assets/models/plants/`: `dragon_grass_patch` = ember_bloom, `frost_lotus_patch` = frost_bloom, `moonbloom_plant` = moon_lotus, `sunpetal_patch` = amber_sunflower, `mushroom_patch` = brown_mushrooms, `glimmer_mushroom_patch` = pink_mushrooms, `moss_patch` = teal_succulent.
Obligation: keep the credit lines in `assets/CREDITS.md` if the game is ever shared. Not used in game yet: `free_forest_bits` (library only), fantasy collection mushrooms/fairy flower (too many triangles).

| Kenney CC0 curated GLB library (7 packs: Cube Pets, Nature Kit, Graveyard Kit, Castle Kit, Pirate Kit, Mini Characters, Food Kit) | 3D models (160 GLBs) | https://kenney.nl/ ; converted GLB mirror pinned at https://github.com/Hidencod/tge-assets/tree/3ddcc695adbba9fb918cf31b7c139b3f95b76910 | CC0 1.0 Universal (verified from Kenney support/pack pages and mirror LICENSE) | source_assets/model_library/kenney_cc0_2026/ (library-only; not imported into runtime) | Self-contained GLB files with embedded textures; curated subset; exact source commit and per-file SHA-256 in folder README/manifest. Runtime adoption requires Lyra review. | Quill, 2026-11-16 |
| Kenney 3D model library (19 packs / 1,883 GLBs) | 3D models: nature, pets, characters, buildings, dungeon pieces, vehicles, food, furniture and props | Kenney official asset library: https://kenney.nl/assets ; pinned GLB conversion: https://github.com/Hidencod/tge-assets/tree/3ddcc695adbba9fb918cf31b7c139b3f95b76910 | CC0 1.0 Universal (see imported `LICENSE.txt`) | `source_assets/model_library/kenney_cc0/` (library only; no runtime integration) | Self-contained GLB copies with embedded textures; no project-side mesh edits; optional thumbnails omitted | Quill, 2026-11-16 |

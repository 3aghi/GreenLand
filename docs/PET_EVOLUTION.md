# Pet XP sharing and evolution (v0.6.2, Atlas)

## Research summary (original game, community sources)
- Companion pets fuse through a fixed chain of species and minimum levels; each fusion consumes the partner and a "fusion stone" currency.
  Wolf chain: Wolf Lv25 + Wolf Lv30 -> Wolf Apprentice, then + Lone Wolf King Lv40 -> Servant, + Desert Wolf Lv45 -> Sorcerer, + King Desert Wolf -> Witch (final). Skills accumulate per stage.
- Exact XP and stat numbers are not public; values below are our own balance (`data/pet_evolution.json`).

## What we implemented
- **XP sharing** (`PetEvolutionSystem._share_xp`): any XP the owner gains (farming, gathering, mining, chopping, cooking, kills) is credited 1:1 to each companion within 48 m. Tunable: `xp_share`.
- **Evolution**: command `pet_evolve {target_id, partner_id}`; partner is consumed. 5 stages per family; each step lists allowed partner species and minimum levels for both pets.
  - Wolf: wolf+wolf -> werewolf 2; + black alpha -> 3; + brown wolf -> 4; + brown alpha -> 5; + grey/alpha wolf (Lv25) -> **Wolf Maiden** (final, humanoid, animated model).
  - Cow: cow, bull, cow, bull, cow/bull -> **Cow Maiden**.
- Each stage adds skills (`pet_form_skills`), +25% damage, +20% HP. From stage 3 the pet heals its owner with an aura (stage-2 x 1.5 HP per 6 s within 14 m).
- Event `pet_evolved`; UI: Pets > Merge tab > "Evolve" button (first pet evolves, second is consumed; the server validates species and levels).
- New creature ids: `black_wolf`, `black_alpha_wolf`, `brown_wolf`, `brown_alpha_wolf`, `wolf_maiden`, `cow_maiden`. Models are drop-ins (maidens use the library woman/witch; wolves reuse wolf models until dedicated art exists).

## TODO for the team
- Spawn the new wolf variants in biomes (SpawnSystem), tame foods, and show stage/skills in the pet card (Lyra/Cedar).
- Skill effects for `howl`, `rend`, `moon_leap`, `pack_call`, `moon_blessing`, cow skills (currently only names; aura is live).
- Dedicated black/brown wolf and maiden art; real animations (attack/idle) for the maiden.

## Update: all tameable pets evolve
Every tameable species (companion, mount, farm/livestock, modded `gl_*`) has a 5-stage family. Custom chains: wolf, cow; shared families: horse, boar; all others (and unknown species) use `generic` in `data/pet_evolution.json` (same-species partner, levels 5/10/15/20/25). The final stage turns the pet into a humanoid maiden (`<family>_maiden`, or `pet_maiden`), always role `companion`, using the animated library characters via `ModelOverride.CREATURE_ALIAS`.

## Placeholder audit (Atlas, 2026-11-16)
Added library models (private-use, licences per docs/THIRD_PARTY.md) as drop-ins:
- structures: stone_wall, fence, crop_field, beacon, hearth_cornerstone, portal_shop, map_portal, production_basket, boss_altar, dungeon_entrance, home_sign, workbench, animal_pen, floor_wood
- plants: clay_bank, copper_vein, wheat/corn/soybean/potato patch, coral_cluster, seaweed_patch
Still procedural (no fitting library model): campfire, furnace, well, anvil, bed, alchemy_table, aquarium, sleeping_bag, walls/roofs/stairs/windows, beehive, hawk_nest, mossback_shell; creatures tusk_boar, boar, brown_bear, mossback_turtle; item icons (rpg_items/ultimate_food could become 3D icons); player weapons/armor in hand.

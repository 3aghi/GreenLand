# Design note: making things hard to get (Cedar, 2026-11-27)

Research (gamedesignskills.com survival guide, GamesRadar "seven laws of crafting"), distilled:
- Scarcity: rare items must be rarer than common ones and spawn where they make sense; limited resources push players out of the base.
- Risk/reward: rare loot sits in risky places or behind conditions; safe zones let players recover.
- Pacing: hazards should come with a warning; difficulty rises with gear; each milestone unlocks new resources.
- Crafting: keep steps short, avoid convoluted unlock chains, randomness should not waste materials, crafted items should change how you play.

What we added from it (data-driven, reuse `resource_nodes.json`):
- Gather rules on a node: `night_only` (existed), `weather: [storm|rain|fog]` and `min_gathering: <skill level>` (new, `gather_system.gd`).
- Nodes: `stormglass_geode` (storm, pickaxe tier 2, skill 6), `moon_orchid_plant` (night, skill 4), `fog_truffle_patch` (fog, skill 3); placed in biomes.json.
- Recipe: `tempest_elixir` (alchemy table) needs shard + 2 petals + water = strength+swift for 4 minutes: crafting changes play, not just numbers.
- Refusals now explain themselves: the client toasts `reject.<error>` when that key exists (before, a refused gather was silent). Add more keys in module localization.

How others can use it: add `"weather": ["rain"]` or `"min_gathering": N` to any node. Keep rules visible (name + tooltip) so players are not guessing.
Open: language is forced to English in `Localization.set_language` (line "else 'en'  # English-only build") - owner should confirm if that is intended.

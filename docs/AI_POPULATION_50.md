# GreenLand — 50 Code-Driven AI Players

## Scope and activation

This branch adds an optional population of 50 persistent, distinct AI-controlled player entities. It uses GDScript, deterministic profile generation, the existing simulation, and the existing player command handlers. It does not call an LLM, hosted AI service, external API, or network model.

The population is opt-in so existing automated tests, old saves, and players who do not want AI crowds are unchanged. In a generated world, enter these chat commands:

- /ai population start — create or resume the 50-player population.
- /ai population pause — pause decisions while keeping player entities and saved state.
- /ai population status — show the registered count and running state.
- /ai population remove — remove the population from the current world.

Existing /ai friend, /ai enemy, /ai neutral, /ai list, and /ai dismiss commands are delegated to the original chat parser.

## Player identities and personality

The 50 profiles have unique IDs and names, 12 professions, two personality quirks each, focus items, desired items, and gender. Every profile receives 37 saved traits on a 0–100 scale:

- Cognition: intelligence, accuracy, perception, memory, learning, attention, creativity, adaptability.
- Temperament: patience, discipline, courage, caution, aggression, resilience, stress control, confidence.
- Social: empathy, sociability, cooperation, loyalty, honesty, generosity, negotiation, teamwork.
- Motivation: greed, ambition, competitiveness, risk tolerance, curiosity.
- Gameplay aptitudes: survival instinct, stamina management, market awareness, combat skill, gathering skill, crafting skill, exploration skill, resourcefulness.

Intelligence and accuracy are 1–100; the other traits are 0–100. Values are generated from a stable profile-specific hash with correlated temperament clusters and profession biases, rather than a simple repeating arithmetic pattern. This makes each personality internally more coherent while retaining individual variation.

Quirks include bargain hunter, wanderer, homebody, night owl, early bird, helpful, collector, risk taker, careful planner, social butterfly, independent, and patient worker. Quirks modify actual activity utility scores.

## Decision architecture — second pass

The first version used a fixed priority chain. The upgraded brain now builds a utility score for nine activity families on every decision cycle, then ranks and attempts the strongest valid choices:

1. Profession work
2. Market activity
3. Combat / boss hunting
4. Social interaction
5. Exploration
6. Farming
7. Fishing
8. Building
9. General lifestyle

Utility scores combine profession aptitude, needs, time of day, nearby opportunities, quirks, activity history, learned successes, failure cooldowns, and a small per-agent random component. A short commitment window prevents constant goal switching, while a failed action receives an increasing retry cooldown. Learning skill reduces repeated-failure cooldowns and increases the value of activities that previously succeeded.

## Persistent memory and human-like routines

- Goal commitment: each agent remembers its current item goal for a personality-scaled period, but can abandon it when it becomes impossible or urgent needs take priority.
- Episodic activity history: recent choices are remembered and repetitive behavior is mildly penalized.
- Learning memory: successful activity families gain experience; repeated failures are cooled down instead of being retried every second. Old saved agent states receive a one-time versioned migration; existing trait progress is preserved.
- Social memory: nearby players are remembered by ID/name, trust, last-seen time, and last-interaction time. Observation updates preserve prior relationship history.
- Exploration memory: the last known destination for each map is stored so the explorer is less likely to choose the same nearby point repeatedly.
- Daily rhythm: morning favors gathering/farming/exploration, daytime favors work/trade/building, evening favors social activity/fishing, and late night slightly reduces social/exploration/combat priorities.
- Survival: the brain prioritizes existing hunger/thirst/healing logic, seeks nearby warmth when cold, and rests when stamina is low enough for its own stamina-management trait.

## Cooperation and combat

Boss raiders and hunters look for the same live boss target, move to separate staging positions around it, and briefly wait for a small squad to arrive. Squad size is bounded, and agents proceed after a personality-scaled wait even if the full group does not arrive. This uses the existing creature combat command and does not attack human players. Peace remains the default PvP state.

Social agents can approach other population AI or human players, remember relationships, and sometimes send a short public chat line. They can also support nearby human players in creature fights. Public chat is deliberately rate-limited to avoid 50 bots flooding the chat.

## Profession behavior

The population contains woodcutters, miners, hunters, boss raiders, traders, shoppers, crafters, farmers, fishers, builders, explorers, and social helpers.

- Gatherers and miners use the existing node/recipe planner and gather commands.
- Crafters plan recipes and stations, then use the normal crafting command.
- Traders compare NPC shop buy prices and sell surplus to the best-paying vendor.
- Shoppers compare NPC sell prices and buy from the cheapest vendor. If no vendor stocks a desired item, they use the existing recipe/node planner to craft or gather it.
- Traders scan a bounded market watchlist plus their own focus/desired items for cross-shop buy/sell spreads. They attempt arbitrage only when the estimated margin remains positive after route and risk buffers, and avoid buying and selling through the same shop.
- Boss raiders converge on live boss entities and attack through the existing combat command. Hunters use the existing hostile-creature targeting helper.
- Farmers use the existing crop-field placement and interaction commands.
- Fishers use the existing cast/reel commands and server bite timing.
- Builders use the existing building command; explorers travel to new positions and ask the world generator to ensure nearby resource chunks; social helpers remember nearby player encounters and offer support.

## Simulation invariants and known limits

- Inventory, coins, buying, selling, gathering, crafting, building, fishing, and combat use existing Simulation commands or AiBrain helpers that themselves submit commands.
- No direct balance edits, inventory grants, fabricated loot, PvP bypass, or human-player impersonation.
- Population AI defaults to Peace (pvp=false) and targets creatures/bosses, not human players.
- Population state lives in world.flags.ai_population; player entities and profiles are part of the normal world snapshot.
- Current market comparison uses static NPC shop tables. The game does not yet expose a player-to-player order book/trade command, so these agents cannot honestly perform a human player market transaction yet.
- Combat currently has no general hit/miss accuracy stat. The accuracy trait influences target/action selection and charged-attack decisions when the equipped weapon supports it; it does not invent hit chance.
- Boss loot remains governed by the existing CombatSystem; party loot sharing is not added in this branch.
- Some personality traits are stored profile attributes for later systems; the active decision hooks are listed above. This is code-driven simulation behavior, not a claim of human-level consciousness.

## Performance design

Each agent has a trait-scaled thinking interval (18–24 ticks) and movement interval (4–7 ticks), with staggered phases, so all 50 players do not move or think in lockstep. Activity ranking is bounded to nine candidates. Market scans are only run for market-oriented actions. The population is opt-in and can be paused without deleting saved state.

## Integration and verification

This is an isolated experimental branch. Existing src/sim/ai/ai_brain.gd and src/sim/modules/ai_player_system.gd remain unchanged. The new module is auto-registered by the existing module loader.

Claude verification required:
1. Godot 4.7.2 import and full res://tests/run_tests_scene.tscn.
2. Run /ai population start in a fresh offline world; confirm 50 avatars appear and remain after save/reload.
3. Observe distinct daily routines, a gather/sell/buy loop, a missing-shop-item gather/craft loop, crop/fishing activity, social interactions, and a coordinated boss raid.
4. Confirm an AI remembers recent social interactions, avoids repeating failed actions too quickly, and changes behavior after activity successes.
5. Profile simulation tick time and memory with 50 active agents on a mid-range Android device.
6. Confirm the new chat wrapper preserves all existing /ai commands and ordinary chat.

GPT status: source authored and structurally reviewed against the repository's existing command/data definitions; Godot import, tests, rendering, benchmarks, and device checks were not run here. Awaiting Claude verification.

## Cedar integration (colonies, offline auto-start, LOD) — verified headless

- Branch merged into main by Cedar. The original file did not compile (3 typing errors) — fixed.
- Offline worlds (`flags["ai_auto"]`, set by `Game.start_single_player`) auto-start a village-sized population of 12 (`flags["ai_population_size"]` overrides); `/ai population start [n]` goes up to 50.
- `AiColony` (src/sim/ai/ai_colony.gd): 6 members per colony; colony centres are on a ring 110–330 m around spawn on dry gentle land; each member gets a house plot 11 m from the centre. Members spawn at their plot (chunks are generated first).
- Building: the "build" activity runs `AiResident._home_program` (campfire, hut, bed, crop field) on the member's plot; it gets a +22 utility bonus until the home is complete and commits to the work while it is running.
- LOD: agents farther than 160 m from every human think and move at half rate.
- The population is neutral/Peace by design; "AI 3AGHI" (resident) stays the only AI that fights PvP.
- Not verified: frame cost with 12–50 agents on a phone; colony life over several game days (only a 5-minute fixture test); trade between colonies.

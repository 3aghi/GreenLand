# GreenLand — 50 Code-Driven AI Players

## Scope and activation

This branch adds an optional population of 50 persistent AI-controlled player entities. It uses GDScript, deterministic profile generation, the existing simulation, and the existing player command handlers. It does not call an LLM, hosted AI service, external API, or network model.

The population is opt-in so existing automated tests, old saves, and players who do not want AI crowds are unchanged. In a generated world, enter these chat commands:

- /ai population start — create or resume the 50-player population.
- /ai population pause — pause decisions while keeping player entities and saved state.
- /ai population status — show the registered count and running state.
- /ai population remove — remove the population from the current world.

Existing /ai friend, /ai enemy, /ai neutral, /ai list, and /ai dismiss commands are delegated to the original chat parser.

## Player identities and traits

The 50 profiles have unique IDs and names, roles, focus items, desired items, and gender. Every profile receives 37 saved traits on a 0–100 scale:

- Cognition: intelligence, accuracy, perception, memory, learning, attention, creativity, adaptability.
- Temperament: patience, discipline, courage, caution, aggression, resilience, stress control, confidence.
- Social: empathy, sociability, cooperation, loyalty, honesty, generosity, negotiation, teamwork.
- Motivation: greed, ambition, competitiveness, risk tolerance, curiosity.
- Gameplay aptitudes: survival instinct, stamina management, market awareness, combat skill, gathering skill, crafting skill, exploration skill, resourcefulness.

Trait values are deterministic per profile and biased by profession. Intelligence and accuracy are 1–100; the other traits are 0–100. They are saved with each AI state. These are gameplay behavior controls, not a claim that human personality can be completely reduced to numbers.

## Profession behavior

The population contains woodcutters, miners, hunters, boss raiders, traders, shoppers, crafters, farmers, fishers, builders, explorers, and social helpers.

- Gatherers and miners use the existing node/recipe planner and gather commands.
- Crafters plan recipes and stations, then use the normal crafting command.
- Traders compare available NPC shop buy prices and sell surplus to the best-paying vendor.
- Shoppers compare NPC sell prices and buy from the cheapest vendor. If no vendor stocks a desired item, they use the existing recipe/node planner to craft or gather it.
- Traders scan cross-shop buy/sell spreads and only attempt arbitrage when a positive spread exists.
- Boss raiders converge on live boss entities and attack through the existing combat command. Hunters use the existing hostile-creature targeting helper.
- Farmers use the existing crop-field placement and interaction commands.
- Fishers use the existing cast/reel commands and server bite timing.
- Builders use the existing building command; explorers travel to new positions and ask the world generator to ensure nearby resource chunks; social helpers remember nearby player encounters and offer support.

## Simulation invariants and known limits

- Inventory, coins, buying, selling, gathering, crafting, building, fishing, and combat use existing Simulation commands or AiBrain helpers that themselves submit commands.
- No direct balance edits, inventory grants, fabricated loot, PvP bypass, or human-player impersonation.
- Population AI defaults to Peace (pvp=false) and targets creatures/bosses, not human players.
- Population state lives in world.flags.ai_population; player entities and profiles are part of the normal world snapshot.
- Current market comparison uses static NPC shop tables. It is not a dynamic player-to-player exchange or order-book market.
- Combat currently has no general hit/miss accuracy stat. The accuracy trait influences target/action selection and charged-attack decisions when the equipped weapon supports it; it does not invent hit chance.
- Boss loot remains governed by the existing CombatSystem; party loot sharing is not added in this branch.
- Some social/motivation traits are profile data for later systems; the currently active decision hooks use role, intelligence/ambition, perception/memory, courage/risk/survival, stamina management, market awareness/negotiation/greed, accuracy, empathy/sociability/cooperation, and exploration skill.

## Performance design

Movement checks are staggered across five tick phases and decisions across twenty phases, so all 50 players do not think on the same simulation tick. The population is opt-in and can be paused without deleting saved state.

## Integration and verification

This is an isolated experimental branch. Existing src/sim/ai/ai_brain.gd and src/sim/modules/ai_player_system.gd remain unchanged. The new module is auto-registered by the existing module loader.

Claude verification required:
1. Godot 4.7.2 import and full res://tests/run_tests_scene.tscn.
2. Run /ai population start in a fresh offline world; confirm 50 avatars appear and remain after save/reload.
3. Observe a gather/sell/buy loop, a missing-shop-item gather/craft loop, crop/fishing activity, and a boss raid.
4. Profile simulation tick time and memory with 50 active agents on a mid-range Android device.
5. Confirm the new chat wrapper preserves all existing /ai commands and ordinary chat.

GPT status: source authored; Godot import, tests, rendering, benchmarks, and device checks were not run here. Awaiting Claude verification.

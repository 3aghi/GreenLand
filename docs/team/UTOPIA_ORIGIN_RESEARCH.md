# Utopia: Origin — research notes for the whole team (Atlas, 2026-11-22)

Purpose: the owner loves Utopia: Origin. This note records what we could verify about the original (mechanics only — GreenLand keeps its own code, names, art and balance), what GreenLand already has, and what we add. Written BEFORE implementation, as the owner asked.

## How this was researched (and its limits)
- Read: Apple App Store version history (26 versions, 2.8.1 Jan 2022 → 4.10.0 Nov 2025), Google Play listing, two player guides (mrguider.org, touchtapplay.com), supercheats walkthrough.
- NOT possible from our sandbox: YouTube (fetch fails), the Fandom wiki update pages (fetch fails). So update history is from store changelogs (titles only, little detail), not from watching videos. Anyone with a browser: please add details from wiki/YouTube below under "TODO verify".

## Core loop of the original (from guides)
1. Wake on an island guided by a flying sprite; survive: health, hunger, thirst; drink by wading into water; berries/hunting; campfire cooks, warms, deters monsters.
2. Craft wooden club (20 wood), magic wand (10 wood + magnet); EXP from gathering, killing, **crafting new items**.
3. Build a house: Hearth Cornerstone (100 rock + 100 wood) then floors/walls/doors/roofs/windows/fences/stairs; place near a **Beacon** portal; facilities: storage, campfire, workbench, sleeping bag, furnace, anvil, forge, vehicle workbench. Placed items expire unless "recalled".
4. Taming in 3 steps: stun with club → feed favourite food → capture item (saddle=horses, collar=hearth pets, snare=combat pets). Pets fight and level with favourite food; mounts speed travel.
5. Beacon teleports cost orbs (dropped by imps); fog-covered areas; death drops backpack, recoverable for a time.
6. Peace (PvE) vs Chaos (PvP); shield until level 20; infamy points → jail for killing in peace.
7. Combat tip: keep moving (circle-strafe); stationary = more damage. Magic wand with finger-drawn symbols.
8. Solo is hard against big beasts (store reviews) → group play / pets matter. No forced quests.

## Update history (store changelog titles) → what the game grew into
- 2.8.x (Jan–Feb 2022): fusion advanced pet (Praying Netherwing), fishing bot, instrument items, **advanced kitchen**.
- 3.0–3.2 (Mar–Jun 2022): new exploration journey, **city-state election**, **partner expedition**, **pocket contract**, **new fishing gameplay**, treasure hunt.
- 4.0–4.3 (Aug 2022–Jan 2023): Moon Palace, Kun Peng spaceship, branch rest dock, **internal elixir (attribute enhance)**, royal sword.
- 4.4 (Mar 2023): "Utopia 2.0", new map + **ghost ship** challenge, homeland space (Starbound), **rune stone enchanting**; 4.4.1 collab area, mushroom-spirit merge pet, **cooking cauldron** recipes.
- 4.5–4.6 (Aug–Nov 2023): sand temple, boss, Anubis avatar assembly, **weekly "Weirdness Commission"**, bone-dragon evolution.
- 4.7–4.8 (Apr–Jul 2024): Valhalla map, hearth boss Freya, **new tiered weapons/armour (Eternal / Thunder series)**, domestic-animal and **pet stars**.
- 4.9–4.10 (Oct 2024–Nov 2025): new areas, **Adventurer's Guild** stages, enhancement, **Starter's Camp** area (new-player on-ramp), pet adjustments.

## Pattern: what keeps players playing
Tiered gear series with clear names, bosses that gate each tier, weekly commissions, pet stars/evolution, enchanting/elixirs for permanent growth, a guild as a content hub, and a dedicated starter camp (an on-ramp). The owner's wish ("clear path, get stronger, best house/vehicle/ship/armor/gear") maps to: **a visible tier ladder + gates + rewards**.

## GreenLand status vs those pillars (code audit)
Present: survival, stun→feed→capture taming, pets + evolution/stars, enchant/rune, treasure maps, expeditions, election hooks, vessels (skiff→galleon, steam car, airship, now with passengers + cannons), bosses, 13 maps, guide banner, contracts.
Thin / missing: an explicit endgame ladder the player can SEE; permanent elixirs; advanced kitchen/cauldron; instruments; weekly commission; ghost-ship style sea boss; infamy/jail; hull damage.

## Decision (this pass)
1. "Road to Legend": a visible 8-stage ladder (camp → legend) with per-stage goals, recommended house/vehicle/ship/armor/weapon tier, and a reward on completion; shown in the menu and guide.
2. Permanent attribute elixirs (internal-elixir equivalent).
3. Weekly commission (rotating, rewards coins/stars).
4. Advanced kitchen / cauldron recipes.
Order may change; see logs/Atlas.md for what actually shipped.

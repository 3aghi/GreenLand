# Three new lands — design (Atlas, 2026-11-15)

Owner request: a sky land of floating zones, an underground fire boss land ("Tarnus"), an underwater boss land ("Colona-like").
**Research honesty:** the public pages I could read (Bahamut game page, store texts) only confirm, for the real game: a floating sky island (空島),
the "Sleeping Sea" tropical chain with an undersea zone + diving + deep-sea building sets + a hidden undersea boss, a deep-sea octopus boss,
a Skeleton King boss, a volcano flying-dragon boss, a Lalu volcano resource area, and an "ancient battlefield" mode. I could NOT confirm the names
Tarnus/Colona or the magic-stone land details (wiki pages were blocked). So these designs are **original GreenLand lands** inspired by that structure.
Names below are our own; change freely. No original assets/code are used.

Tone (owner): the game is gentle and dreamy. Sky and shallows = calm wonder. Underground and deep sea = eerie, slow dread (not action).

## Land A — Sky Isles "Lumera" (calm, wonder)  — map id 11
- Reach: only by flying mount (bird/dragon/unicorn with `can_fly`) or by a craftable glider-kite after level N; a cloud-ladder beacon returns you.
- 5–7 floating islets (small terrain chunks with cliffs underneath, drifting slowly, 10–30 m apart). Falling = respawn on the last islet, no death penalty.
- Resource: **glow-stone** (magic stone) veins — used for light, flight-mount upgrades, wands. Also cloud-cotton, star-fruit, sky-honey.
- Creatures: sky_stag (exists), cloud sheep (new, passive/tameable), wind sprite (shy, kite-able), one rare tameable "stone dragon" hatchling.
- Hazard: wind gusts push the player; stamina drains faster in flight. No hostile mobs by day; at night faint wisps.
- Landmark: a ring of 7 standing glow-stones; lighting all 7 unlocks the stone-dragon egg quest.
- Music: slow, bright, harp/bell FM, no drums; ~70 bpm.

## Land B — Ember Deep "Tarnus" (underground fire boss land, eerie) — map id 12
- Reach: a cave mouth on the volcano of map 4/7; portal item "ember key" (boss-gated).
- Rooms (use `dungeon_system.gd`): 1 ash halls → 2 magma bridge (walk narrow stone paths over lava, lava = heavy burn) → 3 forge ruins (crafting station of the land) → 4 boss chamber.
- Creatures: imp (exists), cinder_hawk (exists), ember_drake (exists), magma slime (new), obsidian golem (exists as rock_golem recolor).
- Boss "Tarnus the Cinder Warden": 3 phases — (1) ground slams with 1.2 s telegraph circles, (2) lava-pillar volley, (3) enrages when rooms' braziers are not extinguished. Braziers can be put out with water (rewards using the world's water system).
- Rewards: obsidian ore, fire-resist potion recipe, a fire-egg for a tameable dragon.
- Needs: fire-resistance stat/buff (cold-resist exists; mirror it), lava tile damage.
- Music: low drone + sparse dissonant FM, no melody; ~55 bpm; heartbeat kick.

## Land C — Sunken Reach "Colora" (underwater boss land) — map id 13
- Reach: dive from a dock/raft at the "sleeping sea" coast; diving uses an oxygen bar (+ air-bubble potion / dive helm crafted from coral+glass).
- Underwater rules: slow movement in 3D, buoyancy, light fades with depth, fog colour deep blue, reuse swim state.
- Zones: shallows (coral gardens, safe, calm) → kelp forest (mild fear) → sunken ship wreck (pirate_kit models) → abyss trench (boss).
- Resources: pearl, coral, sea-glass, deep-steel ore (ties to existing "deep sea" items), shells; chests in wrecks.
- Creatures: reef_ray (exists), glacial_wyrm→sea serpent (recolor), jellyfish (new, passive light source), angler (new, eerie).
- Boss "Abyssal Kraken": tentacle sweeps that telegraph on the floor, grabs a player (struggle by mashing), drops a pearl crown.
- Music: shallows = soft marimba/arpeggio, deep = long pad + sonar ping.

## Implementation slices (each is independently shippable)
1. Data only: `maps.json` entries 11–13, biomes, resources, loot tables, localization fa/en. (Cedar/Nova)
2. Floating-islet terrain generator + fall/respawn. (Cedar)
3. Fire: lava tile + burn status + fire-resist buff + braziers. (Cedar/Nova)
4. Underwater: oxygen bar, swim state in 3D, depth fog, buoyancy. (Ember/Quill)
5. Bosses: phases + telegraph generic (already a Cedar P0) then Tarnus and Kraken. (Cedar/Ember)
6. Models: glow-stone, cloud islet, lava rock, coral, jellyfish, kraken from CC0 packs. (Lyra)
7. Music + ambience per land (Atlas, tooling exists: `tools/music`).

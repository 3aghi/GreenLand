# Islands audit — planned vs done vs Utopia: Origin (Atlas, 2026-11-23)

## What the owner/plan fixed (docs/WORLD_ATLAS.md, BOARD)
One canonical world (`data/world.json`), 3 big islands (Aurelia, Borealis, Pyrrhos; 8.5 h coast-to-coast walk, tested), small purposeful islands, 10 realms = instances of the same world.

## Status (verified from data + tests, NOT on a phone)
| Planned | State |
|---|---|
| 3 primary islands, 42 regions, levels 1-60 | done, `WorldDef.validate` + test_canonical_world |
| Small islands | 7 existing (Pearl Atoll, Hawk Spire, Lantern Shoals, Sunken Observatory, Frostfang Reach, Stormcape, Origin Peak) + **3 added today** |
| Sea access (docks, boat, beacons) | done (SeaTravelSystem, docks on every island) |
| Habitats (drake/wyrm chains) | done (HabitatSystem) |
| Island story quests | every island has one (test_island_stories) |
| Terrain from world def | done; island colours come from region `look` |
| Old 13 "maps" (maps.json) | still present for save compatibility; migration to realm-only not finished (WORLD_ATLAS §5.3) |
| Still open (Cedar's list) | distinct island visual themes beyond colour, phone perf, dead wild creatures never removed |

## Utopia: Origin analogues (sources: store texts, beiamaster blog on the volcanic map, mrguider guide; Fandom was unreachable)
| Utopia: Origin | GreenLand |
|---|---|
| Sleeping Sea tropical chain, shallows, ghost ship | Pearl Atoll, Lantern Shoals, **Colora Sunken Reach (ghost-ship wreck)** |
| Sky island (Noons Sky Island), floating isles | Hawk Spire (sky cliffs), **Lumera Sky Isle** (sea-level atoll + 7 sheer sky pillars 65-110 m high; a heightfield cannot truly float, so pillars rise from the sea and need a flying mount/airship) |
| Lalu volcano / new volcanic map: fire abyss, lava hound, giant scorpion (both tameable mounts) | Pyrrhos ember range + **Tarnus Caldera**, **lava_hound** and **giant_scorpion** (tameable) |
| Chimera boss of the fire abyss | **Chimera** boss (3-phase slam + curse that halves armour) in Tarnus den, juvenile chimeras, chimera hide -> Chimera Mantle. Model: procedural lion+goat head+bat wings+snake tail |
| Dragon Tree Island, elemental mines | **Dragon Tree Isle** (grove, honey, nature-rune mine) |
| Beacon portals, fog until explored | beacons + dimmed unexplored map: done |
| Archipelagos = servers | realms |
| Valhalla map (hearth boss) | **Valhalla Heights** + Hearth Valkyrie boss, Valkyrie Helm. Valkyrie: procedural armoured winged warrior with spear |

## Next candidates
A truly floating Lumera, real models for Chimera/Valkyrie (Lyra), boss-specific VFX (needs terrain support), island-specific sky/ambience, phone perf measurement.

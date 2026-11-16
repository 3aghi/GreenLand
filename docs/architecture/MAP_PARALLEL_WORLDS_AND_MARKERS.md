# Map-driven parallel worlds, death recovery, respawn and decay contract

Owner clarification: 2026-11-16. This supersedes any interpretation that parallel-world selection is a lobby/server picker.

## 1. One map is the navigation authority

- There is one canonical world geography and one world map coordinate system.
- The existing world map remains the place where players inspect geography, portals, beacons, home, respawn anchors, dropped death bags and temporary placed objects.
- A dedicated **Parallel Worlds** button inside the world-map screen opens the parallel-world list. This is not a separate lobby screen and not a second geography map.
- Portal selection on the geographic map and parallel-world switching are separate operations:
  - geographic portal/beacon selection changes the destination location within the canonical world;
  - parallel-world selection changes the world instance/shard while preserving the same character/account and using the same canonical geography.
- The parallel-world list shows one row per configured world. Each row displays a combination of status icons derived from the player's persistent state in that world:
  - death-bag icon: recoverable bag exists there;
  - home icon: the player's one global home is located there;
  - respawn icon: at least one valid personal respawn anchor is located there;
  - combined indicators when several conditions are true.
- A world may show more than one icon. These are not mutually exclusive classes.
- Switching worlds must not erase or relocate markers in the world being left. Returning later shows that world's current persistent state.
- Preserve the player's account and portable character state. The world instance owns its own mutable resource, loot, dropped bag, placed-object, creature and home-location state. Character transfer must be idempotent and recoverable.
- Destination position policy: retain canonical X/Z when the destination has valid walkable terrain; otherwise resolve to a safe nearby arrival point and record the chosen arrival. Never spawn inside terrain, water or a structure.

## 2. Death bag / dropped inventory

- On death, apply the configured death-loss rules by moving the selected dropped inventory into a persistent death-bag entity at the exact death coordinates in the current parallel world. Do not silently delete dropped items.
- Keep protected/bound items and any configured exceptions in the player's inventory. The death-loss policy is data-driven; the initial default should preserve the current GreenLand coin-loss rule only if explicitly configured, rather than layering accidental duplicate loss.
- Create a map marker linked to the death-bag entity and show it in the parallel-world list for that world.
- The player can travel to another parallel world and return; the bag and marker remain in the original world until recovered or expired according to an explicit configurable lifetime.
- On pickup, validate owner/access policy, transfer the contents exactly once, remove the bag and map marker atomically, and make retries idempotent.
- Death/respawn, bag creation and save must be one recoverable operation so a crash cannot duplicate or destroy the inventory.

## 3. Respawn anchors: sleeping bag / bed / home

- The existing bed/sleeping_bag/home_sign/hearth behavior is a starting point, not proof that the full mechanic is complete.
- Allow multiple personal respawn anchors with stable IDs and a map marker for each. The user selects an anchor on the death/respawn flow; the currently selected anchor is remembered. If it expired or was destroyed, fall back to the next valid anchor, then the world spawn.
- A personal respawn anchor placed in the wilderness has a configurable 24-hour lifetime by default. It is removed at expiry and its map marker/list indicator disappears.
- A respawn anchor inside the protected home area does not use the wilderness 24-hour timer.
- Home ownership is account-global: only one home per account across every parallel world. The home icon appears only in its owning world.

## 4. World-placed objects and home protection

- Ordinary temporary facilities/containers/placed objects in the wilderness use a configurable 24-hour lifetime by default. Their map markers and contents are removed/handled by one explicit expiry policy; no silent orphaned contents.
- Objects placed inside a valid protected home are exempt from the wilderness timer and remain attached to that home aggregate.
- A home is not immortal: inactivity/maintenance/decay policy can eventually expire or reclaim it. The exact grace period and warning schedule must be configurable, not hardcoded from an old guide.
- Before a home is removed, notify the owner through the in-game mailbox/system message with a clear warning and deadline. On final expiry, send a final system message describing what was reclaimed/lost. The policy must be visible to the player and persisted.
- Home relocation uses the separate Home Relocation Stone contract: move the complete aggregate, validate destination first, consume stone only on successful commit, and recover safely after interruption.

## 5. Map UI requirements

- Add a clear Parallel Worlds button to the existing full-screen world map UI.
- The world list rows display world name/ID, current-world status, and all applicable icons (death bag, home, respawn anchor).
- Selecting a world shows a confirmation/transition state, then calls the realm-transfer command; it must not close or confuse geographic portal navigation.
- On the map itself, draw separate marker layers and filters for player position, portals/beacons, home, respawn anchors, death bags, temporary facilities and important landmarks.
- Selecting a marker opens a compact details panel with name/type, owner/access where appropriate, expiry countdown, and available action (travel, bind, recover, inspect).
- Marker positions and lifetime come from authoritative world state, never from client-only UI guesses.

## 6. Offline-first and online-ready

- Offline: same contracts run against local saves. Death bags, map markers, anchors, expiry, home protection and parallel-world transfer all work with no network.
- Online later: server is authoritative for cross-device/account identity, home ownership, world transfers, bag pickup/expiry, object expiry and notifications. Use durable operation IDs, idempotency keys, transactional writes and recovery.
- A player must never exist as an active duplicate in two worlds. A home/bag/object must never be duplicated by retry or lost on crash.
- Time-based expiry uses persisted server/world time; offline elapsed-time behavior is explicit and tested. Prevent clock rollback from extending timers indefinitely.

## 7. Acceptance tests

1. Map button opens the parallel-world list while already in gameplay; no lobby selection required.
2. Geographic portal destination and parallel-world switch are independent actions.
3. Every world uses the same canonical geography and coordinates.
4. Player dies with configured drop inventory: bag and marker appear at exact death location in the correct world.
5. Switching to another world and back preserves the bag and icon.
6. Recovering a bag transfers contents exactly once; duplicate pickup request cannot duplicate items.
7. Death recovery survives save/load and interrupted transaction.
8. Multiple respawn anchors appear in map/world list; selected anchor respawns correctly.
9. Wilderness sleeping bag/temporary object expires after configured 24h; home-contained object does not.
10. Expired anchor removes its marker and cannot be selected.
11. Home icon appears only in the home world; one-home-per-account holds across all worlds.
12. Home inactivity warning/system message is sent before expiry; final reclaim is recorded and notified.
13. Home relocation preserves all structures, storage, production and permissions; failed relocation consumes no stone.
14. Concurrent world-transfer requests and crash recovery cannot duplicate player, home or bag.
15. Old saves migrate without losing inventory, structures, positions or respawn binding.

## 8. Current source audit (not a claim of implementation)

- `src/sim/systems/map_system.gd` currently creates ten separately seeded maps, seeds ten portal structures and changes `player.map_id`. This conflicts with the one-canonical-geography requirement.
- `src/ui/map_travel_ui.gd` is currently a ten-map portal destination list; it is not the parallel-world list described above.
- `src/ui/world_map_ui.gd` now draws the owner's death-bag marker from authoritative snapshot flags and supports tap-to-recover on the active legacy map. It still lacks the Parallel Worlds button and home/respawn marker layers.
- `src/sim/systems/survival_system.gd` now applies configured inventory drop into a persistent death bag while retaining the configured coin loss; it still respawns automatically using the existing single-anchor priority and does not let the player select among multiple anchors.
- `src/sim/systems/building_system.gd` binds a single `respawn_id`; it has no 24-hour wilderness expiry or home-area exemption.
- These are gaps to implement, not merely missing UI polish.

## 9. Research references

- Official Utopia guide: Sleeping Bag / Bed, respawn at placed anchor, up to ten anchors, wilderness 24-hour disappearance, no timer while placed in home: https://utopia.herogame.com/m/raiders/974.html
- Community Respawn Points guide: Sleeping Bag/Bed and personal respawn behavior: https://utopiaorigin.fandom.com/wiki/Respawn_Points
- Utopia Beacon guide: map shows Hearth, Tribe, Beds and Sleeping Bags; beacon can switch Archipelagos: https://utopiaorigin.fandom.com/wiki/Beacon
- Utopia App Store version 4.10.0 (2025-11-24) notes Huaxu Galaxy, Shenlong Rift, Adventurer's Guild and pet adjustments; store notes are only a partial update summary: https://apps.apple.com/us/app/utopia-origin/id1433399529
- Official Utopia site exposes gameplay guide and official YouTube channel; current feature research must include recent gameplay/update videos, not rely on the old Play Store description: https://utopia.herogame.com/index_en.html

Do not copy Utopia names, assets, UI art or proprietary content. Implement original GreenLand systems with equivalent depth.


## 10. First implementation slice — death bag (branch phase/death-bag-recovery-20261116)

- Implemented in code: death moves the configured fraction of non-coin inventory into `world.flags.death_bags`, preserving configurable protected item IDs. Existing 10% coin loss remains separate; coins are not also placed in the bag.
- Implemented in code: bag records owner, exact death position, legacy map_id, inventory and world tick/day/hour. It is part of WorldState flags, so normal world snapshots serialize it.
- Implemented in code: `recover_death_bag` validates bag existence, owner, map and interaction distance; it transfers contents and removes the bag/marker in one simulation command. Duplicate pickup is rejected.
- Implemented in UI: WorldMapUI renders the owner's bag marker and a tap requests recovery; short tap is distinguished from pan/drag.
- Added `tests/cases/test_death_bag.gd` for creation, coin-loss compatibility, exact position, snapshot round-trip, owner access and duplicate recovery. Tests are **not run** in the GPT environment; Claude/CI must verify.
- Explicitly not done: realm-scoped bag persistence, configurable bag expiry, multiple respawn anchors, 24-hour wilderness object/anchor expiry, home exemption/decay notices, and Parallel Worlds list/button. Current marker is scoped to the legacy `map_id`, not yet to a parallel realm.

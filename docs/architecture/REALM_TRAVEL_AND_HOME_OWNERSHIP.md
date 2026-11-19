# Realm Travel, Persistent Loot and One-Home Ownership

**Status:** OWNER REQUIREMENT / ARCHITECTURE CONTRACT  
**Date:** 2026-11-16  
**Scope:** GreenLand's ten parallel realms over one canonical world.

## 1. Player-facing behavior
1. The player chooses one of ten realms from the lobby. This is a population/persistence shard choice, not a different map.
2. All realms use the same canonical world topology, world seed/version, island layout, region IDs, biome layout, landmarks, resource definitions and spawn rules.
3. Each realm has its own population and mutable world state: players currently there, harvested nodes, creature state, drops, events, PvP state and structures placed by players. Realm A's changes must not silently rewrite Realm B.
4. Players can travel between realms and return. A realm change transfers the same account/character, not a new character or a map portal to a different geography. Preserve inventory, level, XP, equipment, quests, pets and character identity. Define safe disconnect/reconnect and rollback so a failed transfer cannot duplicate or delete the player.
5. Players may gather loot in one realm and build or keep their home in another. Their account-wide inventory/progression travels with them; realm-local harvest/spawn/ownership state remains in the realm where it belongs.
6. Each player/account may own at most one active home across all ten realms, not one per realm. This is an account-wide invariant enforced by authoritative shared ownership, not a UI-only check.
7. The home remains in its chosen realm when its owner visits another realm. It does not duplicate or follow automatically.
8. A dedicated Home Relocation Stone lets the owner move the complete home to a new valid plot in the current realm. The operation transfers the home as one unit: all owned home structures, storage contents, stations, crops/production state, permissions and home identity. It must not leave a copy in the old realm or destroy contents. Validate destination and permissions before committing; then atomically remove old placement and create new placement. If any step fails, keep the original home unchanged.
9. The stone is consumed only after a successful relocation. Cooldown, cost, protected zones, terrain/plot checks and anti-abuse rules are data-configurable. The player must receive clear confirmation of the source and destination realm/coordinates.
10. If the player has no home, they may claim/build one in any realm that permits housing. If they already have one, another realm may still be visited and looted, but cannot claim a second home.

## 2. Data ownership boundaries
### Account-global profile (shared identity service later; local profile in offline mode)
- Stable account_id / character_id.
- Character progression and portable inventory/equipment (subject to server-authoritative transfer policy online).
- Exactly zero or one home_claim record: {home_id, realm_id, anchor_structure_id, revision}.
- Home relocation item/cooldown transaction state.
- Transfer idempotency keys and pending transfer state.

### Realm-scoped world snapshot
- realm_id, canonical world_id, world_version and deterministic world seed.
- Resource nodes, creature state, drops, realm events and realm-local structures.
- The one home object when home_claim.realm_id points to this realm.
- Visitors/presence and realm-specific permissions/caches.
- Never create an independent world topology or different island seed for each realm.

### Home aggregate
- Stable home_id and owner_account_id, current realm_id, anchor/plot, revision.
- All structures belonging to the home, storage inventories, production/crop state, access list and protection settings.
- One aggregate is moved; children retain stable IDs or a deterministic migration map. Never copy the aggregate during relocation.

## 3. Realm travel transaction
Online travel is an authoritative transfer, not a client-side map_id edit:
1. Request account_id, character_id, source_realm, target_realm and transfer_id.
2. Validate account/session, target realm availability, character state, no conflicting transfer, and source snapshot.
3. Lock or mark the character as transfer_pending; persist a source checkpoint and idempotency key.
4. Commit the character's portable state to the target realm and create target presence exactly once.
5. Remove source presence only after target commit is durable; acknowledge and release the transfer lock.
6. On retry, return the same result for the same transfer_id. On failure, restore source presence from checkpoint. Never permit simultaneous active copies in two realms.
7. The home remains in its recorded realm and can be visited by returning to that realm. Any cross-realm home relocation is a separate atomic home-aggregate operation.

Offline-first milestone: use local realm profiles/snapshots and the same transfer contract with no network requirement. Local travel must save the source realm before loading the target, preserve the character, and never clone the home. Online account-wide locking and multi-device consistency are future server responsibilities.

## 4. Home ownership and relocation invariants
- Unique constraint concept: one active home_claim per owner_account_id.
- A second claim attempt in any realm returns home_already_owned with the current home realm; it must not charge materials.
- A relocation requires ownership, a valid target realm, a valid plot, no protected-zone/collision violation, and the relocation stone in inventory.
- Relocation is revision-checked (expected_home_revision) and idempotent (transfer_id/operation_id).
- Validate and stage the full aggregate first; commit source removal + target insertion + claim update as one logical transaction. If persistence cannot provide a transaction across realm partitions, use a durable relocation journal with PREPARED -> COMMITTED states and startup recovery.
- A crash between phases must resolve to exactly one authoritative home, never two and never zero after a committed operation.
- Visitors/access permissions are attached to home_id, not the realm's transient player session. On moving, the access list travels with the home.
- Home relocation is not ordinary building demolition/refund; it preserves the complete home and all contents.

## 5. Required test matrix
1. All ten realm configs resolve to the same world_id, world_version, seed/topology and stable region/landmark IDs.
2. A player can travel A -> B -> A with unchanged character ID, inventory, level, XP, equipment and quest state.
3. Loot harvested in A remains changed in A; equivalent untouched nodes in B remain available; each realm persists independently.
4. A player can loot in A and claim a home in B.
5. A home in B remains in B while the owner travels to A; no home copy appears in A.
6. A second home claim in any other realm is rejected without consuming materials.
7. Relocation stone moves the entire home B -> C, including storage contents, production/crop state, permissions and stable home identity.
8. Failed/invalid relocation consumes no stone, leaves source home and contents intact, and creates no target copy.
9. Retrying the same operation ID cannot duplicate the home or consume a second stone.
10. Crash/recovery at each relocation journal phase resolves to exactly one home.
11. Two simultaneous requests on different devices cannot create two homes or double-transfer a character.
12. Existing offline save files migrate safely; older saves without realm/home fields receive documented defaults.

## 6. Explicit non-goals
- Ten separately generated maps.
- One independent home per realm.
- Automatically following the owner with the home.
- Duplicating loot or home contents between realms.
- Client-only home ownership validation.
- Ten expensive dedicated servers. Realms are logical population/persistence partitions; hosting topology can be shared and scaled later.
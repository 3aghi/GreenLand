# Networking

## Transports and sessions

| Class | Role |
|---|---|
| `Transport` | Common message/peer interface; game code never opens sockets directly |
| `LoopbackTransport` | Single-player host/client pair inside one process |
| `ENetTransport` | Reliable UDP transport for LAN, hotspot and dedicated-server sessions |
| `SessionManager` | Creates LAN/online sessions and manages UDP discovery |
| `LanDiscovery` | Best-effort UDP broadcast on port 47777; manual IP is the fallback |

Single-player is still a `GameHost` plus `GameClient` using loopback. LAN host is a real ENet server and a local ENet client; LAN clients join by discovered or manually entered address. Dedicated server uses the same `GameHost` and `Simulation`.

## Wire protocol (`src/net/protocol.gd`)

Every packet is a Dictionary with key `t`; `Protocol.VERSION` must match. A mismatch is kicked.

| Type | Direction | Fields | Meaning |
|---|---|---|---|
| `hello` | client → host | `v`, `name`, optional `token` | Start session; dedicated server validates token |
| `welcome` | host → client | `player_id`, `snapshot`, `tick` | Full authoritative snapshot |
| `cmd` | client → host | `seq`, `cmd` | One player action; host stamps `_seq` |
| `events` | host → client | `events` | Batched state updates |
| `reject` | host → client | `seq`, `error` | Command refused |
| `kick` | host → client | `reason` | Session ended by host |
| `ping` / `pong` | both | `ts` | RTT measurement |

ENet protocol messages use reliable delivery. `ClientPrediction` uses server-acknowledged movement sequence numbers. `SnapshotCodec` can encode/apply compressed versioned dictionary deltas, but periodic delta replication is not yet wired; the initial welcome still sends a full snapshot.

## Commands

All commands are declared in `src/core/ids.gd`, registered by simulation systems and validated on the host. Client UI must send commands and read `GameClient.mirror`; it must not apply gameplay rules.

| Constant | Args | Handler |
|---|---|---|
| `CMD_MOVE` | `pos: Vector3`, `yaw: float` | `MovementSystem` |
| `CMD_GATHER` | `node_id` | `GatherSystem` |
| `CMD_USE_ITEM` | `item_id` | `InventorySystem` |
| `CMD_DRINK_WATER` | none; host probes water ahead | `InventorySystem` |
| `CMD_DROP_ITEM` | `item_id`, `amount` | `InventorySystem` |
| `CMD_MOVE_ITEM` | `item_id`, `slot` | `InventorySystem` |
| `CMD_CRAFT` | `recipe_id`, `count` | `CraftingSystem` |
| `CMD_COOK` | `recipe_id`, `count` | `CookingSystem` |
| `CMD_PLACE_STRUCTURE` | `building_id`, `pos`, `yaw` | `BuildingSystem` |
| `CMD_REMOVE_STRUCTURE` | `structure_id` | `BuildingSystem` |
| `CMD_INTERACT` | `structure_id` | `BuildingSystem` |
| `CMD_STORAGE_PUT` / `CMD_STORAGE_TAKE` | `structure_id`, `item`, `count` | `StorageSystem` |
| `CMD_EQUIP` | `item_id`, `slot` | `EquipmentSystem` |
| `CMD_UNEQUIP` | `slot` | `EquipmentSystem` |
| `CMD_SHOW_ARMOR` | `value` (bool) | `EquipmentSystem` (armour is hidden under clothes by default) |
| `CMD_ATTACK` | `target_id` | `CombatSystem` |
| `CMD_TAME_FEED` | `creature_id`, `item_id` | `TamingSystem` (stun/favourite-food progress; full progress becomes capture-ready) |
| `CMD_PET_COMMAND` | `creature_id`, `command` (`follow` / `stay`) | `TamingSystem` |
| `CMD_SHOP_BUY` / `CMD_SHOP_SELL` | `shop_id`, `item_id`, `count` | `TradeSystem` |
| `CMD_FISH_CAST` / `CMD_FISH_REEL` | none | `FishingSystem` |
| `CMD_MOUNT` | `creature_id` | `VehicleSystem` |
| `petui_capture` | `creature_id` | `PetManagementSystem` (requires capture-ready state and role tool: reusable saddle for mounts, consumed snare/collar for companions/farm animals) |
| `petui_feed` | `creature_id`, `item_id` | `PetManagementSystem` (owned pet, food, inventory, heal/XP) |
| `petui_merge` | `target_id`, `sacrifice_id` | `PetManagementSystem` (same species/role/star; consumes sacrifice) |
| `petui_release` | `creature_id` | `PetManagementSystem` (owner only; rejects mounted pets) |
| `petui_rename` | `creature_id`, `name` | `PetManagementSystem` (2–18 characters) |
| `petui_skill` | `creature_id`, `skill_id`, optional `target_id` | `PetManagementSystem` (star unlock + cooldown) |
| `petui_collect_products` | `creature_id` | `PetManagementSystem` (owner-only farm pet; transfers valid stored outputs into inventory) |
| `CMD_DISMOUNT` | none | `VehicleSystem` |
| `CMD_ENCHANT` | `item_slot`, `stone_id` | `EnchantSystem` |
| `CMD_DUNGEON_ENTER` / `CMD_DUNGEON_EXIT` | none | `DungeonSystem` |
| `CMD_CHAT` | `text` (max 180 chars) | `ChatSystem` |

## Events

Events with a `to` field are private to that player. Other gameplay events are public but are spatially filtered by `InterestManager` to a 90m radius. Time, night, weather and chat bypass spatial filtering.

| Event | Visibility | Mirror behavior |
|---|---|---|
| `EVT_TIME`, `EVT_NIGHT_CHANGED`, `EVT_WEATHER` | global public | day/hour/weather updated |
| `EVT_PLAYER_JOINED`, `EVT_PLAYER_LEFT`, `EVT_PLAYER_MOVED` | spatial public | player state updated |
| `EVT_PLAYER_TELEPORT` | private | authoritative position correction |
| `EVT_PLAYER_DIED` | spatial public | UI-only event; vitals carry HP |
| `EVT_VITALS`, `EVT_INVENTORY`, `EVT_EQUIPMENT`, `EVT_STATUS_EFFECT` | private | player state updated |
| `EVT_LOOK` | public (position-filtered by `player`) | what other players see: `equip` + `show_armor` |
| `EVT_NODE_SPAWNED`, `EVT_NODE_DAMAGED`, `EVT_NODE_DEPLETED`, `EVT_NODE_RESPAWNED` | spatial public | resource node state updated |
| `EVT_STRUCTURE_PLACED`, `EVT_STRUCTURE_REMOVED` | spatial public | structure state updated |
| `EVT_STORAGE` | private | chest inventory updated |
| `EVT_CREATURE_SPAWNED`, `EVT_CREATURE_MOVED`, `EVT_CREATURE_DAMAGED`, `EVT_CREATURE_DIED`, `EVT_CREATURE_TAMED`, `EVT_CREATURE_STATE` | spatial public | creature state updated; tame progress 1.0 means capture-ready |
| `EVT_MOUNTED`, `EVT_DISMOUNTED` | private | player mount id updated |
| `petui_updated` | private | owner receives pet-action feedback; `player_fields` merges into the player mirror |
| Pet full-record upsert | spatial public | existing `EVT_CREATURE_SPAWNED` replaces a creature record with the updated pet snapshot, including care meters and stored farm products |
| Pet release/fusion despawn | spatial public | `EVT_CREATURE_DIED` hides the removed creature view; `petui_released` / `petui_consumed` mean no loot was awarded |
| `EVT_PLAYER_STATE` pet fields | private | `petui_mount_capacity_bonus` updates carry capacity; `petui_defense_bonus` updates companion guard |
| `EVT_CRAFTED`, `EVT_ATTACK` | spatial public | UI/visual feedback |
| `EVT_QUEST_UPDATED`, `EVT_DISCOVERED` | private | quest/discovery state updated |
| `EVT_CHAT` | global public | UI-only chat line |

## Server validation and security

- `MovementSystem` validates movement speed, world bounds and water.
- Gathering validates reach, required tool type/tier, underwater and night-only constraints.
- Building, storage, trade, taming, mounting and dungeon entry validate ownership/proximity/cost on the host.
- `AntiCheat` applies command shape/rate limits and escalating strikes on dedicated servers.
- `AccountStore` stores salted iterated password hashes, hashed five-minute one-time join tickets and account bans. Dedicated `GameHost` requires a valid ticket; successful validation consumes it. LAN host does not require accounts. ENet packets are not encrypted by this project; public deployments must put the game port behind a trusted VPN or encrypted network tunnel and must not treat ENet as TLS.
- `AuthClient` talks to a configurable external HTTPS auth endpoint. No public authentication web service is bundled. A private server admin can issue a token using `AdminConsole` and paste it into the online UI.
- `WorldPersistence` stores versioned snapshots atomically under `user://worlds/`.

### Namespaced exploration/activity module (handoff 021)

These module commands follow the `gl_` prefix convention and are host-authoritative:

| Command | Args | Handler / validation |
|---|---|---|
| `gl_treasure_decode` | none | Consumes one `weathered_map`, requires a reusable `treasure_compass` (crafted from iron ingots, aquarium glass and fiber), creates a private `treasure_marker` target in player state |
| `gl_treasure_search` | none | Requires compass and player within 4.5m of the stored marker; grants loot once and clears marker |
| `gl_expedition_start` | `creature_id` | Owner-only tamed companion; rejects farm pets, active mount and concurrent expedition; duration 3600 ticks |
| `gl_expedition_claim` | none | Owner-only and ready-only; host rolls rewards and returns the companion |
| `gl_aquarium_stock` | `structure_id`, `item_id` | Owner-only aquarium; consumes one item marked `ornamental_fish`; six-fish cap |
| `gl_aquarium_collect` | `structure_id`, `item_id` | Owner-only aquarium; removes one stored fish and returns it to inventory |

The module uses `EVT_PLAYER_STATE` for private `treasure_marker` / `gl_expedition` updates, `EVT_STRUCTURE_UPDATED` for public aquarium structure records, `EVT_INVENTORY` for private item changes, and namespaced `gl_*` feedback events. `GameClient` already merges these generic player/structure/creature records. Ornamental fish require `ornamental_bait`; fish choice remains host-selected. Animal products continue through the existing `petui_collect_products` command; pig truffles and rabbit fur use the same stored-product flow.

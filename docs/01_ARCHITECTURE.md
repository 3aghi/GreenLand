# Architecture

## Layers (strict, one-way dependencies)

```
client/ (views, input, UI)  --reads-->  net/game_client.gd (mirror)
        |                                      ^
        | commands (Ids.CMD_*)                 | events (Ids.EVT_*)
        v                                      |
net/ Transport  <---->  net/game_host.gd  -->  sim/simulation.gd  -->  sim/systems/*.gd
                                                      |
                                                      v
                                              sim/world_state.gd (pure data)
core/ (ids, game_data, save_system, game autoload) is used by everyone.
```

| Layer | May use | Must NOT use |
|---|---|---|
| `sim/` (authoritative rules) | `core/`, data tables, `Rules`, `Ids` | Nodes, scenes, UI, signals to UI, sockets, files outside `user://` |
| `net/` | `sim/`, `core/`, `Protocol` | UI, scenes |
| `client/`, `ui/` | `net/game_client.gd` mirror, `Rules`, `EventBus` | running gameplay rules, mutating the mirror, `sim/` internals |
| `server/` | everything in `sim/` and `net/` | client/ UI |

## The one flow that every feature follows

1. UI or view asks for an action (`client/player_controller.gd` or a button).
2. Client sends `GameClient.send_command({"type": Ids.CMD_X, ...})`.
3. `GameHost` receives it over the `Transport` and calls `Simulation.submit(player_id, cmd)`.
4. The matching `SimSystem` handler validates (reach, cost, ownership, cooldown) and changes `sim.world`.
5. The handler calls `sim.emit_event({...})`. Events with a `"to"` key go to one player only.
6. `GameHost` sends the events over the transport.
7. `GameClient._apply_event` updates `mirror` (its own `WorldState` copy). Views read the mirror and re-render.

Clients never decide outcomes. A rejected command returns `{"t": "reject", "error": ...}`, and the client shows a message.

## Three modes, one code path

- **Single player**: `Game.start_single_player` creates a `GameHost` and a `GameClient` joined by `LoopbackTransport`. Messages are deep-copied, like a real network.
- **LAN (phase 4)**: one phone runs `GameHost` over `ENetTransport`. Other phones run `GameClient`.
- **Online (phase 5)**: `DedicatedServer` runs the same `GameHost` headless. Clients connect over `ENetTransport`.

Moving from one mode to the next only changes which transport is used and where `GameHost` runs.

## Folder map

| Folder | Contents |
|---|---|
| `src/core/` | Autoloads (`game.gd`, `event_bus.gd`), `ids.gd` (all command/event names), `game_data.gd` (loads `data/`), `save_system.gd`, settings and logging |
| `src/sim/` | `simulation.gd`, `world_state.gd`, `rules.gd` (shared constants), `sim_system.gd` (base class), `systems/` (one file per gameplay system), helpers (`inventory_ops.gd`, `loot_roller.gd`, `terrain_sampler.gd`, `building_rules.gd`) |
| `src/net/` | `protocol.gd`, `transport.gd` (abstract), `loopback_transport.gd`, `game_host.gd`, `game_client.gd`, later `enet_transport.gd`, `lan_discovery.gd`, `session_manager.gd` |
| `src/client/` | 3D presentation: world view, terrain builder, player/creature/structure views, camera, controller, placeholder art |
| `src/ui/` | Every screen and HUD piece |
| `src/server/` | Dedicated server, persistence, anti-cheat, admin tools (phase 5) |
| `data/` | All balance and content tables in JSON, plus `localization/en.json` and `fa.json` |
| `tests/` | `run_tests.gd` runner and `cases/test_*.gd` |
| `tools/` | Checks and packaging (see below) |
| `docs/` | These documents, `PROGRESS.md` (generated) |

## Phases

| Phase | Goal |
|---|---|
| 0 | Foundation: data, simulation skeleton, loopback transport, mirror, save, smoke test (done, never executed in Godot yet) |
| 1 | Playable offline vertical slice: terrain, placeholder art, joystick, gathering, inventory, crafting, building, survival HUD, day/night |
| 2 | Depth: skills, equipment, creatures, taming, combat, cooking, farming, weather, quests, trade |
| 3 | Islands, boats, mounts, fishing, exploration, dungeons, enchanting, world map |
| 4 | Wi-Fi / hotspot multiplayer (LAN host and join, discovery, chat) |
| 5 | Online dedicated server, accounts, anti-cheat, admin |
| 6 | Real art, animation, sound, polish, performance tuning, store build |

## Current milestone status (handoff 004)

All 113 tracked GDScript files have implementation headers marked DONE and `python tools/check_all.py` passes. This is a static/file-completion milestone, not a claim that the game is production-ready: the authoring environment had no Godot executable, so the project has not been imported, compiled, played, or exported. The tracked project currently generates one starter island; a full archipelago and boat/watercraft gameplay are future work. Rideable creatures are implemented, not boats. The ENet transport is reliable but not encrypted; public online use requires a VPN/encrypted tunnel or a reviewed encryption layer. The account/auth client expects an external HTTPS service or a one-time local join ticket; no public auth web service is bundled. `SnapshotCodec` exists but full-snapshot welcome is still used and delta replication is not wired.

## Coding rules

- GDScript 4.3+, tab indentation, `class_name` on every script, typed variables where practical.
- Each `src/**/*.gd` starts with the header block: `STATUS`, `PHASE`, `DEPENDS`, `SPEC`, optional `API`. `tools/progress.py` reads it.
- Balance numbers and text live in `data/`. Code only holds rules and structure.
- Player-visible text uses localization keys, and every key exists in both `en.json` and `fa.json`.
- Command and event names come from `src/core/ids.gd`. Never type them as strings elsewhere.
- Anything that changes state is validated on the simulation side, even if the client already checked it.
- Original content only: no names, models, textures, sounds or code from Utopia: Origin or any other commercial game.
- Run `python tools/check_all.py` before handing over. It must pass.

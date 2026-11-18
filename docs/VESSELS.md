# Vessels — boats, ships, steam car, airship (Atlas, 2026-11-19)

Crafted `kit_*` items become structures `vessel_<kind>` (data/buildings.json, block `vessel`):
| kind | medium | speed | hold slots | deck pieces | fuel |
|---|---|---|---|---|---|
| skiff | sea | 7 | 12 | 0 | - |
| sloop | sea | 9.5 | 24 | 18 | - |
| galleon | sea | 8 | 48 | 48 | - |
| steam_car | land | 15 | 24 | 6 | fuel_canister |
| airship | air (ground+8 m) | 11 | 36 | 24 | fuel_canister |

- Deploy: use the kit item (or command `vessel_deploy {item}`); ships need open water, the car/airship land.
- Interact = take the helm / leave. Owner only. While driving, `MovementSystem` calls `VesselSystem.validate_move/after_move`.
- Hold: `storage_put/take` on the vessel (same as a chest). Fuel vessels burn a `fuel_canister` from the hold.
- Deck: normal build menu pieces (floor/wall/roof/door/window/bed/chest/workbench...) can be placed on the deck, also over open sea;
  they are attached (`vessel`, `vessel_local`) and move with the ship. Players standing on the deck ride along.
- Shared geometry: `src/sim/vessel_deck.gd`. Models: pirate_kit ships; car and airship are procedural (placeholder_factory).
- TODO: airship altitude control, passengers/seats, ship cannons and hull damage, rotating deck collision, wind/sail physics.

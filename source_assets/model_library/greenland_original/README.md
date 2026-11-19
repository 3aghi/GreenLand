# GreenLand original art assets

Authored for `3aghi/GreenLand` by Lyra (ChatGPT), 2026-11-19. These are original low-poly meshes with embedded PBR materials; no third-party mesh, texture, or sample was used. They are not library-pack assets and do not add a new external dependency.

## Runtime placement

- `assets/models/plants/`: eight signature resource-node overrides.
- `assets/models/creatures/harbor_trader.glb`: static traveling-merchant NPC visual.

The resource-node IDs are already defined by Cedar in `data/modules/world_supply.json`. The current client path is `AssetCatalog.make_visual("node", id) → PlaceholderFactory.make → ModelOverride.wrap`. The merchant is requested by `WorldView._add_npc()` as `creature/harbor_trader`.

All models use +Y up and face -Z where facing matters. Resource-node models are intentionally under 240 triangles each; the merchant is 586 triangles. `ModelOverride` fits the imported mesh to the existing procedural placeholder bounds and grounds it.

## Verification status

The GLB containers and mesh/accessor structure were generated and checked by the asset builder before upload. Godot 4.7.2 import, runtime ResourceLoader validation, and rendered scale/material review have **not** been run in this session. Claude should import the project and inspect all nine assets in the model viewer and the actual world before marking them verified.


# Drop-in 3D models (no code needed)

Put a `.glb` (or `.gltf`) file named after the game id into the matching folder and the game uses it instead of the
built-in procedural model. Open the project once in Godot (or run `godot --headless --import`) so it gets imported.

- `assets/models/creatures/<creature_id>.glb`   e.g. `grey_wolf.glb`, `ember_drake.glb` (ids are in `data/creatures.json`)
- `assets/models/plants/<node_id>.glb`          e.g. `dragon_grass_patch.glb` (ids in `data/resource_nodes.json`)
- `assets/models/structures/<building_id>.glb`  (ids in `data/buildings.json`)

Rules the loader applies automatically:
- The model is scaled to the same height as the built-in model, stood on the ground and centred.
- Front should face -Z (Blender: -Y forward when exporting with "+Y up"). If it faces the wrong way, name the file
  `<id>.glb` and add `<id>.rot` containing the degrees to turn (e.g. `180`).
- If the file contains animation clips named `idle`, `walk`, `run`, `attack` (case-insensitive, any prefix), they play
  by state. Models without clips still get a simple body sway/bounce.
- Keep each model under ~5 MB / 20k triangles for phones. Owner-supplied model-library assets are approved for GreenLand use (2026-11-14); retain known source/author details and do not infer a public licence when the supplied archive omits one. Record credits in `assets/CREDITS.md`.


## Island signature node and merchant overrides (2026-11-19)

The eight island-material node IDs in `data/modules/world_supply.json` now have dedicated drop-in GLBs in `assets/models/plants/`: `sky_ore_vein`, `frost_salt_deposit`, `glow_oyster`, `ember_crystal_node`, `star_shard_node`, `storm_glass_cluster`, `frostfang_ice_node` and `origin_core_node`. Their silhouettes/material palettes are intentionally distinct by regional resource; each stays below 240 triangles.

The traveling merchant NPC is `assets/models/creatures/harbor_trader.glb`, matching the existing `WorldView._add_npc()` request. It is a static 586-triangle model because the event NPC is placed at its camp and the current view code does not bind a locomotion driver. All files use +Y up / front -Z and are automatically fitted/grounded by `ModelOverride`.

These are original GreenLand meshes, not copied library models. Import and in-game visual verification remain pending; do not mark them runtime-verified until Godot import and a render are inspected.

## Aquatic model notes

- Reef fish copied from `source_assets/model_library/animated_fish/` retain all original clips and add non-destructive generic-state aliases in the runtime GLBs: `Fish_Armature|Idle` and `|Walk` reuse `Swimming_Normal`; `|Run` reuses `Swimming_Fast`. The original `Attack` and `Death` clips already match `ModelOverride`; `Swimming_Impulse` and `Out_Of_Water` remain intact for a future aquatic-specific driver. This makes the installed fish assets compatible with the existing generic `idle`/`walk`/`run` clip lookup without editing runtime code. It does not register fish species or habitats; those remain Ember/Cedar work.
- Owner-supplied library models are approved for GreenLand use by the project owner (2026-11-18); keep the source and attribution records in `assets/CREDITS.md` and `docs/THIRD_PARTY.md`.


## Dungeon door and exit overrides (2026-11-19)

- `dungeon_door.glb`: copied unchanged from the owner-supplied `source_assets/model_library/cube_world_kit/metal_door.glb` (72 triangles). It supplies a compact metal door visual for Cedar's existing `dungeon_door` building ID; `ModelOverride` fits it to the existing placeholder size.
- `dungeon_exit.glb`: reuses the owner-supplied Ultimate Fantasy RTS `castle_gate` mesh (2,064 triangles; the same GLB blob already used by `map_portal.glb`) as the gate-style exit visual for Cedar's existing `dungeon_exit` ID.
- No simulation, building data, scene, collision, or runtime code was changed. No rotation sidecars were added because facing has not been visually confirmed. Godot import and in-game appearance remain pending Claude verification.

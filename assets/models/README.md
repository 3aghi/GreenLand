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
- Keep each model under ~5 MB / 20k triangles for phones. Owner-supplied model-library assets are approved for GreenLand use (2026-11-18); retain known source/author details and do not infer a public licence when the supplied archive omits one. Record credits in `assets/CREDITS.md`.


## Aquatic model notes

- Reef fish copied from `source_assets/model_library/animated_fish/` use `Swimming_Normal`, `Swimming_Fast` and `Swimming_Impulse` animation clips. The current generic model override aliases idle/walk/run/gallop, so a swim-state/clip mapping must be added by the runtime owner before these clips are relied on in gameplay.
- Owner-supplied library models are approved for GreenLand use by the project owner (2026-11-18); keep the source and attribution records in `assets/CREDITS.md` and `docs/THIRD_PARTY.md`.

# Quill Model Workshop

An isolated authoring area for original GreenLand item meshes. These assets are not runtime-integrated and do not replace Lyra-owned files under `assets/models/`.

## Asset rules
- Deliver real self-contained glTF 2.0 binary files (`.glb`), not screenshots or placeholders.
- Prefer readable silhouettes, layered materials and small decorative details while keeping mobile budgets practical.
- Match an existing `data/items.json` ID; check both the runtime catalog and `source_assets/model_library/` before authoring duplicates.
- Record dimensions, triangle count, materials, intended item ID and integration notes in `catalog.json`.
- Runtime integration is a separate handoff to Lyra/Atlas. Claude must import and visually inspect the model in Godot before it is marked verified.

## Current asset
- `items/waterskin.glb`: original stylized pear-shaped leather waterskin for existing `waterskin` item ID. Includes layered leather, neck collar, brass mouth ring, stopper, embossed panel, straps, rivets and stitches.
- Approximate authored triangle count: 5,328.
- Self-contained PBR materials; no external textures.
- Suggested item-preview scale: about 1.2 m tall before the existing item preview fitting is applied.
- Orientation: front faces -Z, +Y up.
- Status: authored; Godot import/render verification pending.

# GreenLand — 011 development pass

## Work completed
- Read `MERGE_RULES.txt`, `HANDOFF_LOG.txt` (HANDOFF 010/010b), and `docs/UTOPIA_FEATURE_ROADMAP.md`.
- Added a data-driven expansion module with 36 items, 12 recipes, 8 crop seeds, 10 tameable creatures,
  8 resource nodes, and 5 buildables. All IDs use the `gl_` prefix.
- Added Persian and English localization for every new content key.
- Added primitive low-poly 3D stand-ins for the previously missing horse/bull/wolf and crop/beehive assets,
  plus custom models for the new resource nodes.
- Added `ItemModelFactory.make(item_id, definition)` as a reusable procedural 3D preview model API for
  all inventory item categories. Existing vector icon system remains the 2D fallback for every item.
- Persisted HUD skill-slot bindings through `SettingsStore`.
- Added a carry-weight readout to the inventory panel, using the existing authoritative encumbrance formulas.
- Added a data-integrity test for the expansion module.
- Preserved all existing systems and included the original work packets and merge rules in the project.

## Validation
- `python3 tools/validate_data.py`: PASS — 0 data/localization errors.
- Godot headless import and `tests/run_tests.gd`: NOT RUN in this environment because no Godot executable
  (`godot` or `godot4`) is installed here. The handoff 010 log records the previous verified baseline of
  253 passing tests; that is historical, not a claim that this modified build was tested.
- Android device performance, touch layout, and in-game model inspection remain unverified.

## Important boundaries
- This pass is gameplay/content-first, not a final graphics pass.
- The new item model factory is a reusable asset API; the existing inventory still uses vector 2D icons.
- Multiplayer economy/auction and large-scale world content remain later milestones.
- Do not overwrite a newer project with this archive; it is based on `GreenLand_handoff_010`.

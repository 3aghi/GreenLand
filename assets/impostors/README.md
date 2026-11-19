# Model-derived 2D impostor atlases

Runtime integration is in `src/client/world_lod.gd`.

## Bake the active GLB library

First import the GLBs, then use a renderer with a real 3D viewport (not the dummy headless renderer):

```bash
godot --headless --editor --path . --import
xvfb-run -a godot --path . res://tools/bake_impostors.tscn
```

Add `-- --force` to regenerate existing atlases:

```bash
xvfb-run -a godot --path . res://tools/bake_impostors.tscn -- --force
```

The baker loads the existing `ModelOverride` models through `PlaceholderFactory` and writes eight horizontal views per model:

- `assets/impostors/models/creatures/<id>.png`
- `assets/impostors/models/plants/<id>.png`
- `assets/impostors/models/structures/<id>.png`

Each frame is 192×256; the atlas is 1536×256. The baker uses the same orthographic span calculation as WorldLod and does not resize frames independently, so the model keeps a consistent size while the camera direction changes. Frame 0 faces the model front (-Z), and the remaining frames rotate around Y in the same order used by `WorldLod.direction_frame()`. Transparent background is retained. The model-specific sprite uses the same AABB center and orthographic span as the baker, so its visible size and pivot match the 3D model. Generic SVG fallbacks continue to use the per-type height supplied by the existing view.

The baker skips existing PNGs unless `--force` is passed. Review the resulting atlas visually before committing; some source models may have unusual pivots, excessive bounds, transparent materials or missing textures. Do not commit broken/empty atlases. If a model needs a special camera scale or height, adjust its source fitting or add an explicit per-model profile rather than changing the runtime LOD thresholds.

After baking:
1. Run `godot --headless --editor --path . --import`.
2. Run `python tools/check_all.py`.
3. Run `godot --headless --path . -s res://tests/run_tests.gd`.
4. Render the game using `tools/shot/shot.tscn` and inspect near/mid/far transitions.
5. Benchmark Android landscape at Low/Medium/High; do not claim FPS improvement from the dummy renderer.

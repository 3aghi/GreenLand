# Development notes — v024

## What changed
High-poly concept art was generated for the main player character, the central town scene, and the four flagship creatures (Ember Drake, Glacial Wyrm, Frost Lynx, Mossback Turtle). These are reference images only; the runtime still uses the existing procedural low-poly meshes for mobile performance.

creatures.json now carries a `visual_note` field pointing at the concept files and an `art_priority` flag so future art work can prioritise the right creatures.

## Why concepts instead of meshes
- Real high-poly or mid-poly .glb assets require Blender (or similar) + retopology + LODs + Godot import pipeline.
- This environment has no Godot and no 3D DCC tools.
- The project rule remains: gameplay first, placeholder art second. Concepts lock the target look so when meshes are made they match the approved direction.

## Next recommended steps (when Godot is available)
1. Place the six concept JPGs under `assets/concepts/` and re-import.
2. Run `godot --headless --path . --import` and `python3 tools/check_all.py`.
3. In the character / pet SubViewports, optionally show the concept image as a temporary preview while the procedural mesh is still used.
4. Continue pet hunger / happiness, farm troughs, mount stamina, and clearer gather feedback so the game feels closer to the Utopia Origin loop (resource → craft → tame → explore → build).

## Notes for the owner
The pictures you see are the target quality. The live game on the phone still uses the lighter procedural models so it stays smooth on mid-range Android devices. When we have real models we can swap them in without changing gameplay code.
